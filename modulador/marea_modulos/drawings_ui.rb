# encoding: UTF-8
require_relative 'studio_sheets'
require 'tmpdir'
require 'tempfile'
require 'base64'
module Marea::Modulos
 def self.check_drawing_module(item)
  record=placement_record(item)
  raise "#{item.name}: se necesita un módulo Marea vertical sin escalar ni reflejar." unless record
  states=JSON.parse(item.get_attribute(DICT,'open_states','{}'))
  raise "#{item.name}: cerrá sus frentes antes de sacar planos." if states.values.any? { |v| v.to_f.abs>0.001 }
  data=Manufacturing.ensure_valid!(Planner.plan(record['parameters']))
  expected=data['parts'].select { |p| p['role']=='panel' }
  children=item.definition.entities.grep(Sketchup::ComponentInstance).select { |c| JSON.parse(c.get_attribute(DICT,'part_data','{}'))['role']=='panel' }
  raise "#{item.name}: piezas faltantes o sin datos. Regenerá el módulo antes de sacar planos." unless children.length==expected.length
  expected.each_with_index do |part,i|
   child=children[i];stored=JSON.parse(child.get_attribute(DICT,'part_data'))
   keys=%w[name size pos outline footprint rotation_z]
   raise "#{item.name}: el modelo y su configuración difieren. Regenerá el módulo." unless stored.slice(*keys)==part.slice(*keys)
   size=part['size'];thin=part.fetch('thickness_axis') { size.each_with_index.min[1] };axes={0=>[1,2,0],1=>[2,0,1],2=>[0,1,2]}[thin]
   a=part.fetch('rotation_z',0);co=Math.cos(a);si=Math.sin(a);basis=[[co,si,0],[-si,co,0],[0,0,1]]
   expected_tr=Geom::Transformation.axes(Geom::Point3d.new(part['pos'].map(&:mm)),*axes.map { |k| Geom::Vector3d.new(basis[k]) })
   raise "#{part['name']}: pieza movida, girada o escalada manualmente. Regenerá antes de emitir planos." unless expected_tr.to_a.zip(child.transformation.to_a).all? { |x,y| (x-y).abs<0.00001 }
   bounds=child.definition.bounds;actual=bounds.max.to_a.zip(bounds.min.to_a).map { |x,y| (x-y).to_mm }
   raise "#{part['name']}: medidas reales distintas. Regenerá antes de emitir planos." unless axes.each_with_index.all? { |k,j| (actual[j]-size[k]).abs<0.1 }
   # Reflejar el material asignado actualmente al componente, como en Despiece.
   part['drawing_definition']=child.definition.name
   if child.material
    part['material']=child.material.name.sub(/\AMarea \| Placa \| /,'')
   end
  end
  ManualParts.merge!(data['parts'],ManualParts.resolved(item))
  data
 end
 def self.drawing_scene(view)
  Dir.mktmpdir('marea-plano') do |dir|
   path=File.join(dir,'ambiente.jpg')
   return nil unless view.write_image(filename:path,width:1600,antialias:true,compression:0.90)
   'data:image/jpeg;base64,'+Base64.strict_encode64(File.binread(path))
  end
 rescue StandardError
  nil
 end
 def self.export_drawings
  cancel_placement;model=Sketchup.active_model
  raise 'Salí de la edición de componentes antes de sacar planos.' if model.active_path
  selected=model.selection.to_a
  valid=lambda { |q| FurnitureSets.instance?(q) && (FurnitureSets.module?(q) || FurnitureSets.loose?(q)) }
  items=selected.empty? ? FurnitureSets.all(model).select { |q| valid.call(q) && !q.hidden? && q.layer.visible? } : selected
  items=FurnitureSets.expand(model,items)
  raise 'Seleccioná módulos o piezas de un conjunto.' if items.empty? || !items.all?(&valid)
  raise 'Desbloqueá los módulos para guardar su numeración en el modelo.' if items.any?(&:locked?)
  records=items.sort_by(&:persistent_id).map { |item| FurnitureSets.loose?(item) ? FurnitureSets.record(model,item) : {item:item,name:item.name,placement:placement_record(item),data:check_drawing_module(item)} }
  ids=items.map { |e| FurnitureSets.key(e) }.uniq
  default_title=ids.size==1 && ids.first ? FurnitureSets.title(model,ids.first) : 'Proyecto Marea'
  answer=UI.inputbox(['Nombre del proyecto','Documento'],[default_title,'Plano de taller'],['','Plano de taller|Informe técnico completo'],'Marea · Planos y referencias');return unless answer
  project=answer[0].to_s.strip;raise 'Escribí un nombre de proyecto (hasta 100 caracteres).' if project.empty?||project.length>100
  # Resolve copied-module numbers for the preview without modifying the model on cancel.
  model.start_operation('Marea · Preparar referencias',true)
  begin
   records.each do |r|
    next if r[:loose]
    r[:code]=ModuleIdentity.assign(model,r[:item])
    r[:name]=FurnitureSets.member_label(model,r[:item],r[:data]['parameters']['name'])
   end
  ensure
   model.abort_operation
  end
  records.sort_by! { |r| [r[:loose] ? 1 : 0,ModuleIdentity.number(r[:code]),r[:code]] }
  preview_drawings(model,records,project,answer[1])
 rescue StandardError=>e
  UI.messagebox('No se pudieron generar los planos: '+e.message)
 end
 def self.sheet_editor_html(html,state,preview)
  script=File.read(File.join(__dir__,'sheet_editor.js'),encoding:'UTF-8')
  data=JSON.generate(state).gsub('<') { '\u003c' }
  controls=preview ? File.read(File.join(__dir__,'sheet_controls.html'),encoding:'UTF-8') : ''
  html.sub('</nav>'){controls+'</nav>'}.sub('</html>'){"<script>window.sheetState=#{data};</script><script>#{script}</script></html>"}
 end
 def self.preview_drawings(model,records,project,format)
  scene=records.size>1 ? drawing_scene(model.active_view) : nil
  dialog=UI::HtmlDialog.new(dialog_title:'Marea · Vista previa del plano',preferences_key:'marea.drawing.preview',width:1100,height:800,resizable:true,scrollable:true)
  Dir.mktmpdir('marea-vista') do |dir|
   content=nil
   edits={}
   revision=0
   render=lambda do
    content=format=='Informe técnico completo' ? Drawings.html(records,project) : StudioSheets.html(records,project,scene)
    controls="<nav style='position:sticky;top:0;z-index:5'><button onclick='sketchup.edit(JSON.stringify(window.sheetState || {}))'>Editar proyecto y títulos</button><button onclick='sketchup.save(JSON.stringify(window.sheetState || {}))'>Guardar plano…</button><button onclick='sketchup.cancel()'>Cancelar</button></nav>"
    revision+=1
    file=File.join(dir,"vista-#{revision}.html")
    html=content.sub(/<nav>.*?<\/nav>/m){controls}.sub(/<script>.*?<\/script>/m,'')
    html=sheet_editor_html(html,edits,true) if format=='Plano de taller'
    File.write(file,html,mode:'w:UTF-8')
    dialog.set_file(file)
   end
   dialog.add_action_callback('edit') do |_ctx,json|
    edits=JSON.parse(json) if format=='Plano de taller' && json
    labels=['Proyecto','Documento']+records.map { |r| "Título de #{r[:code]}" }
    values=[project,format]+records.map { |r| r[:name] }
    edited=UI.inputbox(labels,values,['','Plano de taller|Informe técnico completo']+Array.new(records.size,''),'Editar plano')
    next unless edited
    names=edited.map { |v| v.to_s.strip }
    if names.any? { |v| v.empty? || v.size>100 }
     UI.messagebox('Usá títulos de entre 1 y 100 caracteres.');next
    end
    project,format=names.first(2)
    records.each_with_index { |r,i| r[:name]=names[i+2] }
    render.call
   end
   dialog.add_action_callback('cancel') { |_ctx| dialog.close }
   dialog.add_action_callback('save') do |_ctx,json|
    begin
     path=UI.savepanel('Guardar plano revisado',nil,'Planos_Marea.html')
     next unless path
     path+='.html' unless File.extname(path).downcase=='.html'
     next if File.exist?(path) && UI.messagebox('El archivo ya existe. ¿Reemplazarlo?',MB_YESNO)!=IDYES
     model.start_operation('Marea · Numerar módulos para planos',true)
     begin
      records.sort_by { |r| r[:item].persistent_id }.each do |r|
       next if r[:loose]
       raise 'Cambió la numeración. Generá nuevamente la vista previa.' unless ModuleIdentity.assign(model,r[:item])==r[:code]
       r[:item].name=ModuleIdentity.label(r[:item],r[:data]['parameters'])
      end
      Tempfile.create(['.marea-plano-','.html'],File.dirname(path)) do |file|
       file.binmode
       saved=format=='Plano de taller' ? sheet_editor_html(content,JSON.parse(json || '{}'),false) : content
       file.write(saved.encode('UTF-8'))
       file.close
       File.rename(file.path,path)
      end
      model.commit_operation
     rescue StandardError
      model.abort_operation
      raise
     end
     dialog.close
     UI.messagebox("Plano guardado. Abrí el HTML y elegí Imprimir / guardar PDF.\n#{path}")
    rescue StandardError=>e
     UI.messagebox('No se pudo guardar el plano: '+e.message)
    end
   end
   render.call
   dialog.show_modal
  end
 end

end
