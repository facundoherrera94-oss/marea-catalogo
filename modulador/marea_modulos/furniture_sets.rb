# encoding: UTF-8
module Marea::Modulos
 module FurnitureSets
  extend self
  def instance?(item)
   item.is_a?(Sketchup::ComponentInstance) || item.is_a?(Sketchup::Group)
  end
  def key(item)
   item.get_attribute(DICT,'furniture_set') if instance?(item)
  end
  def title(model,id)
   model.get_attribute(DICT,"set_title_#{id}",id)
  end
  def module?(item)
   item.get_attribute(DICT,'module',false)
  end
  def loose?(item)
   key(item) && !module?(item)
  end
  def plate_name(item)
   name=item.definition.name.to_s.strip
   name=item.name.to_s.strip if name.empty? || item.is_a?(Sketchup::Group)
   name.empty? ? 'Placa especial' : name
  end
  def all(model)
   model.entities.select { |e| instance?(e) }
  end
  def expand(model,items)
   keys=items.filter_map { |e| key(e) }.uniq
   keys.empty? ? items : (items+all(model).select { |e| keys.include?(key(e)) }).uniq
  end
  def member_label(model,item,name)
   key(item) ? "#{title(model,key(item))} · #{name}" : name
  end
  def frame(item)
   tr=item.transformation
   axis=[tr.xaxis,tr.yaxis,tr.zaxis].find { |v| v.length>0 && v.z.abs/v.length<0.0001 }
   raise 'La placa necesita un eje horizontal de referencia.' unless axis
   angle=Math.atan2(axis.y,axis.x)
   [Geom::Transformation.translation(tr.origin.to_a)*Geom::Transformation.rotation(ORIGIN,Z_AXIS,angle),angle]
  end
  def plate(item,editing=false)
   pose,angle=frame(item)
   part=ManualParts.extract(nil,item,false,pose.inverse*item.transformation,editing)
   [part,pose,angle]
  end
  def record(model,item)
   part,pose,angle=plate(item)
   name=item.get_attribute(DICT,'set_piece_name',plate_name(item))
   part['name']=name;part['drawing_definition']=name
   origin=Geom::Point3d.new(part['pos'].map(&:mm)).transform(pose).to_a.map(&:to_mm)
   part['pos']=[0,0,0]
   w,d,h=part['size']
   params=Planner::DEFAULTS.merge('name'=>name,'width'=>w,'depth'=>d,'height'=>h)
   # Persistent instance ID keeps references unique even for copies sharing a definition.
   {item:item,loose:true,code:"#{key(item)}-A#{item.persistent_id}",name:member_label(model,item,name),
    placement:{'origin'=>origin,'angle'=>angle},data:{'parameters'=>params,'parts'=>[part]}}
  end
  def manage
   model=Sketchup.active_model
   raise 'Salí de la edición y seleccioná módulos y placas independientes.' if model.active_path
   items=model.selection.to_a
   raise 'Seleccioná uno o más módulos o placas independientes.' if items.empty? || items.any? { |e| !instance?(e) || e.locked? }
   keys=all(model).filter_map { |e| key(e) }.uniq.sort
   labels=keys.map { |id| "#{id} · #{title(model,id)}".tr('|','/') }
   existing=items.map { |e| key(e) }.compact.uniq
   options=['Crear conjunto']+labels
   options<<'Quitar de su conjunto' unless existing.empty?
   options<<'Renombrar conjunto' if existing.size==1
   chosen=UI.inputbox(['Destino de la selección'],[existing.size==1 ? labels[keys.index(existing.first)] : options.first],[options.join('|')],'Marea · Conjunto de mueble')
   return unless chosen
   action=chosen.first
   remove=action=='Quitar de su conjunto';rename=action=='Renombrar conjunto'
   if action=='Crear conjunto' || rename
    answer=UI.inputbox(['Nombre del mueble'],[rename ? title(model,existing.first) : 'Mueble'], 'Conjunto de módulos y piezas')
    return unless answer
    name=answer.first.to_s.strip;raise 'Ingresá un nombre de 1 a 80 caracteres.' unless name.size.between?(1,80)
   end
   piece_names={}
   unless remove || rename
    plates=items.reject { |e| module?(e) }
    linked=all(model).select { |e| module?(e) }.flat_map { |e| ManualParts.links(e).map { |link| link['id'] } } unless plates.empty?
    plates.each do |e|
     raise 'Esta placa ya está vinculada a un módulo. Agregá ese módulo al conjunto o quitá el vínculo anterior.' if linked.include?(e.persistent_id)
     raise 'Elegí placas individuales. Las mesadas y piezas corridas conservan su exportador específico.' if e.get_attribute(DICT,'shared_run') || e.get_attribute(DICT,'countertop')
     plate(e)
    end
    unless plates.empty?
     labels_for_parts=plates.map { |e| "Pieza #{e.persistent_id} · nombre en plano" }
     defaults=plates.map { |e| e.get_attribute(DICT,'set_piece_name',plate_name(e)) }
     names=UI.inputbox(labels_for_parts,defaults,'Nombres de las piezas independientes')
     return unless names
     names=names.map { |v| v.to_s.strip }
     raise 'Usá nombres de pieza de 1 a 80 caracteres.' unless names.all? { |v| v.size.between?(1,80) }
     piece_names=plates.zip(names).to_h
    end
   end
   model.start_operation('Marea · Conjunto de mueble',true)
   begin
    if rename
     model.set_attribute(DICT,"set_title_#{existing.first}",name)
    elsif remove
     items.each { |e| e.delete_attribute(DICT,'furniture_set') }
    else
     if action=='Crear conjunto'
      seq=model.get_attribute(DICT,'set_sequence',0)+1
      id='C'+seq.to_s.rjust(2,'0')
      model.set_attribute(DICT,'set_sequence',seq)
      model.set_attribute(DICT,"set_title_#{id}",name)
     else
      id=keys.fetch(labels.index(action))
     end
     items.each do |e|
      e.set_attribute(DICT,'furniture_set',id)
      e.set_attribute(DICT,'set_piece_name',piece_names.fetch(e)) if piece_names.key?(e)
     end
    end
    model.commit_operation
   rescue StandardError
    model.abort_operation;raise
   end
  rescue StandardError=>e
   UI.messagebox(e.message)
  end
 end
end
