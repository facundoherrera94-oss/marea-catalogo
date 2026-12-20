# encoding: UTF-8
require 'json'
require_relative 'planner'
module Marea::Modulos
 module BatchMaterials
  FIELDS={'material'=>'Estructura e interiores','front_material'=>'Frentes y zócalos','cap_material'=>'Tapa individual'}.freeze
  def self.prepare(parameters,changes)
   raise 'Elegí al menos un material para cambiar.' unless changes.is_a?(Hash) && !changes.empty? && (changes.keys-FIELDS.keys).empty?
   values=changes.transform_values do |value|
    raise 'El material debe ser un nombre de texto.' unless value.is_a?(String)
    value=value.strip
    raise 'Completá cada material elegido (máximo 80 caracteres).' if value.empty? || value.length>80
    value
   end
   base=Planner.plan(parameters)['parameters']
   raise 'Este acceso admite muebles y zócalos Marea. Los interiores insertados se editan individualmente.' unless %w[cabinet plinth].include?(base['module_type'])
   active=values.reject { |k,v| (k=='cap_material' && !base['cap_enabled']) || (base['module_type']=='plinth' && k!='front_material') || base[k]==v }
   candidate=JSON.parse(JSON.generate(base)).merge(active)
   data=Manufacturing.ensure_valid!(Planner.plan(candidate))
   {'parameters'=>candidate,'changes'=>active.map { |k,v| {'field'=>FIELDS[k],'before'=>base[k],'after'=>v} },'warnings'=>data.fetch('manufacturing',[]).select { |w| w['level']!='error' }.map { |w| w['message'] }}
  end
 end
 def self.batch_materials_check(model,snapshots)
  raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==model && !model.active_path
  snapshots.each do |s|
   q=s[:item]
   raise 'La selección original cambió, se bloqueó o ya no existe. Cerrá y abrí Materiales en conjunto.' unless q.valid? && !q.locked? && q.definition==s[:definition] && q.definition.get_attribute(DICT,'parameters')==s[:parameters] && q.transformation.to_a==s[:transform]
  end
 end
 def self.apply_batch_materials(model,snapshots,plans)
  batch_materials_check(model,snapshots)
  changed=plans.each_index.select { |i| !plans[i]['changes'].empty? }
  raise 'No hay cambios para aplicar.' if changed.empty?
  model.start_operation('Marea · Materiales en conjunto',true)
  begin
   changed.each { |i| raise 'No se pudo regenerar un módulo.' unless generate(plans[i]['parameters'],snapshots[i][:item],model,nil,batch:true) }
   model.selection.clear;snapshots.each { |s| model.selection.add(s[:item]) }
   model.commit_operation
  rescue StandardError
   model.abort_operation;raise
  end
  changed.length
 end
 def self.batch_materials_dialog
  cancel_placement;model=Sketchup.active_model;items=model.selection.to_a
  raise 'Seleccioná uno o varios módulos Marea desbloqueados, fuera de la edición de componentes.' if model.active_path || items.empty?
  snapshots=items.map do |q|
   raise 'La selección debe contener únicamente módulos Marea desbloqueados, sin escalar ni inclinar.' unless placement_record(q) && !q.locked?
   p=q.definition.get_attribute(DICT,'parameters');kind=JSON.parse(p).fetch('module_type','cabinet')
   raise 'Seleccioná muebles o zócalos Marea; mesadas, piezas corridas e interiores insertados se editan por separado.' unless %w[cabinet plinth].include?(kind)
   {item:q,definition:q.definition,parameters:p,transform:q.transformation.to_a}
  end
  @batch_materials_dialog.close if @batch_materials_dialog
  dialog=UI::HtmlDialog.new(dialog_title:'Marea · Materiales en conjunto',preferences_key:'marea.materials.v031',width:800,height:740,resizable:true,scrollable:true)
  @batch_materials_dialog=dialog;dialog.set_file(File.join(__dir__,'batch_materials.html'));plans=nil;preview_id=nil;done=false
  dialog.add_action_callback('ready') do |_c|
   names=model.materials.map(&:name).select { |n| n.start_with?('Marea | Placa | ') }.map { |n| n.sub('Marea | Placa | ','') }.uniq.sort
   dialog.execute_script("loadBatch(#{JSON.generate({'count'=>items.length,'materials'=>names})})")
  end
  dialog.add_action_callback('preview') do |_c,json|
   id=nil
   begin
    raise 'Los cambios ya se aplicaron. Cerrá esta ventana.' if done
    plans=nil;preview_id=nil;request=JSON.parse(json);id=request['id'];batch_materials_check(model,snapshots)
    prepared=snapshots.map { |s| BatchMaterials.prepare(JSON.parse(s[:parameters]),request['changes']) }
    links=(run_instances(model)+countertop_instances(model)).select { |q| !(JSON.parse(q.get_attribute(DICT,'source_ids','[]'))&items.map(&:persistent_id)).empty? }
    rows=prepared.each_with_index.map { |p,i| p.slice('changes','warnings').merge('name'=>"#{items[i].name} [#{items[i].persistent_id}]") }
    plans=prepared;preview_id=id
    dialog.execute_script("showBatch(#{JSON.generate({'id'=>id,'rows'=>rows,'linked'=>links.map(&:name)})})")
   rescue StandardError=>e
    plans=nil;preview_id=nil;dialog.execute_script("batchError(#{JSON.generate({'id'=>id,'message'=>e.message})})")
   end
  end
  dialog.add_action_callback('apply') do |_c,json|
   begin
    request=JSON.parse(json)
    raise 'Volvé a previsualizar y aceptá la regeneración de piezas.' unless !done && plans && request['id']==preview_id && request['ack']==true
    count=apply_batch_materials(model,snapshots,plans);done=true;plans=nil
    dialog.execute_script("batchDone(#{count})")
   rescue StandardError=>e
    plans=nil;dialog.execute_script("batchError(#{JSON.generate({'id'=>preview_id,'message'=>e.message})})")
   end
  end
  dialog.show
 rescue StandardError=>e;UI.messagebox(e.message)
 end
end
