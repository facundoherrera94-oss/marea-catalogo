# encoding: UTF-8
require 'json'
require_relative 'project_review'
module Marea::Modulos
 def self.review_item?(q)
  q.is_a?(Sketchup::ComponentInstance) && %w[module shared_run countertop].any? { |key| q.get_attribute(DICT,key,false) }
 end
 def self.project_review_data(model,seeds)
  raise 'Volvé al modelo original y salí de la edición de componentes.' unless model==Sketchup.active_model && !model.active_path
  all=model.entities.grep(Sketchup::ComponentInstance).select { |q| review_item?(q) }
  items=seeds.select(&:valid?);raise 'Los elementos revisados ya no existen. Cerrá y abrí la revisión.' if items.empty?
  linked=all.select { |q| q.get_attribute(DICT,'shared_run',false)||q.get_attribute(DICT,'countertop',false) }
  loop do
   before=items.length
   linked.each do |q|
    ids=JSON.parse(q.get_attribute(DICT,'source_ids','[]'))
    if items.include?(q)||!(items.map(&:persistent_id)&ids).empty?
     items=(items+[q]+all.select { |x| ids.include?(x.persistent_id) }).uniq
    end
   end
   break if before==items.length
  end
  issues=[];records=[]
  if seeds.length!=seeds.count(&:valid?)
   issues<<{'level'=>'warning','code'=>'deleted','ids'=>[],'message'=>'Se eliminaron elementos desde la apertura de esta revisión.','fix'=>'Cerrá el informe y abrilo de nuevo con la selección actual.'}
  end
  add=lambda { |q,level,code,message,fix| issues<<{'level'=>level,'code'=>code,'ids'=>[q.persistent_id],'message'=>"#{q.name} [#{q.persistent_id}]: #{message}",'fix'=>fix} }
  items.each do |q|
   begin
    if q.get_attribute(DICT,'countertop',false)
     data=check_countertop(q,model)
     data.fetch('warnings',[]).each { |w| add.call(q,'warning','countertop',w,'Revisá la bacha, los apoyos y las opciones de mesada.') }
    elsif q.get_attribute(DICT,'shared_run',false)
     check_run(q,model)
    else
     r=placement_record(q);raise 'Módulo escalado, reflejado, inclinado o con datos inválidos.' unless r
     data=Planner.plan(r['parameters'])
     data.fetch('manufacturing',[]).each { |w| add.call(q,w['level'],w['code'],w['message'],'Abrí Editar módulo y corregí la configuración indicada.') }
     records<<r.merge('id'=>q.persistent_id,'label'=>"#{q.name} [#{q.persistent_id}]",'data'=>data)
     states=JSON.parse(q.get_attribute(DICT,'open_states','{}'))
     add.call(q,'warning','open','Tiene frentes abiertos. Los cruces se calculan con los frentes cerrados.','Cerrá los frentes antes de comprobar el modelo para taller.') if states.values.any? { |v| v.to_f.abs>0.001 }
     p=data['parameters']
     if p['gola_generate']==false || p['plinth_shared']
      runs=linked.select { |run| run.get_attribute(DICT,'shared_run',false) && JSON.parse(run.get_attribute(DICT,'source_ids','[]')).include?(q.persistent_id) }
      add.call(q,'warning','missing_run','Reserva piezas compartidas; no tiene una corrida vinculada.','Seleccioná los módulos y generá las golas o zócalos corridos que correspondan.') if runs.empty?
     end
    end
   rescue StandardError=>e
    add.call(q,'error','invalid',e.message,'Corregí o regenerá el elemento y pulsá Revisar nuevamente.')
   end
  end
  issues.concat(ProjectReview.collisions(records))
  issues.sort_by! { |x| x['level']=='error' ? 0 : 1 }
  {'items'=>items.map { |q| {'id'=>q.persistent_id,'name'=>q.name} },'issues'=>issues,'modules'=>records.length,'time'=>Time.now.strftime('%d/%m/%Y %H:%M:%S')}
 end
 def self.project_review_dialog
  cancel_placement;model=Sketchup.active_model
  raise 'Salí de la edición de componentes para revisar el proyecto.' if model.active_path
  chosen=model.selection.to_a
  seeds=chosen.empty? ? model.entities.grep(Sketchup::ComponentInstance).select { |q| review_item?(q)&&!q.hidden?&&q.layer.visible? } : chosen
  raise 'Seleccioná módulos, mesadas o piezas corridas de Marea. Sin selección se revisan los elementos Marea visibles.' if seeds.empty? || seeds.any? { |q| !review_item?(q) }
  @review_dialog.close if @review_dialog
  dialog=UI::HtmlDialog.new(dialog_title:'Marea · Revisión del proyecto',preferences_key:'marea.review.v030',width:850,height:730,resizable:true,scrollable:true)
  @review_dialog=dialog;dialog.set_file(File.join(__dir__,'project_review.html'));report=nil
  refresh=lambda do
   begin
    report=project_review_data(model,seeds);dialog.execute_script("showReview(#{JSON.generate(report)})")
   rescue StandardError=>e
    report=nil;dialog.execute_script("reviewError(#{JSON.generate(e.message)})")
   end
  end
  dialog.add_action_callback('ready') { |_c| refresh.call }
  dialog.add_action_callback('refresh') { |_c| refresh.call }
  dialog.add_action_callback('locate') do |_c,json|
   begin
    raise 'Volvé al modelo revisado y salí de la edición de componentes.' unless model==Sketchup.active_model && !model.active_path
    ids=JSON.parse(json);allowed=report ? report['items'].map { |q| q['id'] } : []
    found=model.entities.grep(Sketchup::ComponentInstance).select { |q| ids.include?(q.persistent_id)&&allowed.include?(q.persistent_id) }
    raise 'El elemento ya no existe. Volvé a revisar.' if found.empty?
    raise 'El elemento está oculto. Mostralo desde Etiquetas o el Esquema y volvé a localizarlo.' if found.any? { |q| q.hidden?||!q.layer.visible? }
    model.selection.clear;found.each { |q| model.selection.add(q) };model.active_view.zoom(found)
   rescue StandardError=>e;dialog.execute_script("reviewError(#{JSON.generate(e.message)})");end
  end
  dialog.show
 rescue StandardError=>e;UI.messagebox(e.message)
 end
end
