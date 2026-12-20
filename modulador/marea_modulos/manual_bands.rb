# encoding: UTF-8
module Marea::Modulos
 module ManualBands
  extend self
  def keys(part,tr)
   axis=part['manual_axis'];axes=[0,1,2]-[axis];poly=part['manual_profile']
   local=poly.map do |a,b|
    pt=part['pos'].dup;pt[axis]+=part['size'][axis]/2.0;pt[axes[0]]+=a;pt[axes[1]]+=b
    Geom::Point3d.new(pt.map(&:mm)).transform(tr.inverse).to_a.map { |v| (v.to_mm*100).round }
   end
   local.each_index.map { |i| JSON.generate([local[i],local[(i+1)%local.size]].sort) }
  end
  def read(source,part,tr,editing)
   ids=keys(part,tr);saved=JSON.parse(source.get_attribute(DICT,'pvc_segments','[]'))
   raise "#{source.definition.name}: cambió el contorno. Revisá sus cantos manuales." unless editing || (saved-ids).empty?
   part['segment_keys']=ids
   part['pvc_indices']=ids.each_index.select { |i| saved.include?(ids[i]) }
   part['pvc_set']=!!source.get_attribute(DICT,'pvc_segments')
  end
  def edit
   model=Sketchup.active_model;source=model.selection.first
   raise 'Seleccioná una placa manual independiente o entrá al módulo y seleccioná la placa incorporada.' unless model.selection.length==1 && FurnitureSets.instance?(source) && !source.locked? && !FurnitureSets.module?(source) && !source.get_attribute(DICT,'part_data')
   part=FurnitureSets.plate(source,true).first
   dialog=UI::HtmlDialog.new(dialog_title:'Marea · Cantos de placa manual',width:660,height:560,resizable:true)
   dialog.set_file(File.join(__dir__,'manual_bands.html'))
   dialog.add_action_callback('ready') { |_ctx| dialog.execute_script("loadPlate(#{JSON.generate(part.slice('manual_profile','pvc_indices'))})") }
   dialog.add_action_callback('save') do |_ctx,raw|
    begin
     fresh=FurnitureSets.plate(source,true).first
     raise 'La geometría cambió. Volvé a abrir la placa.' unless fresh['segment_keys']==part['segment_keys']
     ids=JSON.parse(raw).uniq.map { |i| part['segment_keys'].fetch(Integer(i)) }
     model.start_operation('Marea · Marcar PVC',true)
     begin
      source.set_attribute(DICT,'pvc_segments',JSON.generate(ids))
      model.commit_operation
     rescue StandardError
      model.abort_operation;raise
     end
     dialog.close
    rescue StandardError=>e
     UI.messagebox(e.message)
    end
   end
   dialog.show_modal
  rescue StandardError=>e
   UI.messagebox(e.message)
  end
 end
end
