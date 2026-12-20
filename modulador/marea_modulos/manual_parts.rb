# encoding: UTF-8
require_relative 'board_length'
module Marea::Modulos
 require_relative 'manual_bands'
 module ManualParts
  extend self
  KEY='manual_parts'.freeze
  def links(item)
   return [] unless item.get_attribute(DICT,'manual_owner')==item.persistent_id
   JSON.parse(item.get_attribute(DICT,KEY,'[]'))
  end
  def write(item,entries)
   item.set_attribute(DICT,'manual_owner',item.persistent_id)
   item.set_attribute(DICT,KEY,JSON.generate(entries))
  end
  # Measure the real outer loop in module coordinates. Reject holes, tapers
  # and stepped faces rather than approximating them with a rectangular blank.
  def geometry(faces)
   pts=faces.flatten(1)
   bounds=pts.transpose.map(&:minmax)
   origin=bounds.map(&:first)
   size=bounds.map { |a,b| b-a }
   thin=size.each_with_index.min.last
   axes=[0,1,2]-[thin]
   profile=lambda { |loop| loop.map { |p| axes.map { |k| (p[k]-origin[k]).round(4) } } }
   caps=bounds[thin].map do |level|
    found=faces.select { |loop| loop.all? { |p| (p[thin]-level).abs<0.001 } }
    raise 'La pieza debe ser una placa plana de espesor constante, con las caras principales paralelas a un plano del módulo.' unless found.size==1
    profile.call(found.first)
   end
   cycle=caps.last+caps.last
   match=[caps.first,caps.first.reverse].any? { |loop| (0...caps.last.size).any? { |i| cycle[i,loop.size]==loop } }
   raise 'El contorno cambia de una cara a la otra.' unless match && caps.first.size==caps.last.size
   raise 'La pieza contiene rebajes o mecanizados que requieren una ficha especial.' unless faces.size==caps.first.size+2 && pts.all? { |p| bounds[thin].any? { |v| (v-p[thin]).abs<0.001 } }
   {'size'=>size,'pos'=>origin,'manual_axis'=>thin,'manual_profile'=>caps.first}
  end
  def extract(item,source,local=false,override=nil,editing=false)
   entities=source.definition.entities
   unless source.definition.manifold? && entities.all? { |e| e.is_a?(Sketchup::Edge) || e.is_a?(Sketchup::Face) }
    raise 'Elegí una placa sólida, con caras y aristas en un solo componente.'
   end
   transform=override || (local ? source.transformation : item.transformation.inverse*source.transformation)
   faces=entities.grep(Sketchup::Face).map do |face|
    raise 'La pieza tiene perforaciones interiores. Esta versión admite recortes del borde exterior.' unless face.loops.size==1
    face.outer_loop.vertices.map { |v| v.position.transform(transform).to_a.map(&:to_mm) }
   end
   part=geometry(faces)
   BoardLength.check!(part.merge('role'=>'panel','name'=>source.definition.name))
   ManualBands.read(source,part,transform,editing)
   material=source.material || entities.grep(Sketchup::Face).max_by(&:area).material
   part.merge('role'=>'panel','name'=>source.definition.name,'drawing_definition'=>source.definition.name,
    'tag'=>'Piezas manuales','material'=>material ? material.display_name : 'Sin asignar','edges'=>[],'default_edges'=>[],
    'machining_note'=>('Contorno real. Medidas exteriores de corte. '+(part['pvc_set'] ? 'Cantos según tramos marcados.' : 'Cantos a definir en taller.')))
  end
  def resolved(item)
   internal=nested(item).map { |c| [c.get_attribute(DICT,'manual_target'),extract(item,c,true)] }
   internal+links(item).map do |link|
    source=Sketchup.active_model.find_entity_by_persistent_id(link['id'])
    raise 'Una pieza vinculada fue eliminada o agrupada. Revisá los vínculos antes de exportar.' unless source.is_a?(Sketchup::ComponentInstance) && source.parent==item.parent
    [link['target'],extract(item,source)]
   end
  end
  def merge!(parts,entries)
   original=parts.map { |q| q['role']=='panel' ? q['name'] : nil }
   entries.each do |target,part|
    if target
     i=original.index(target)
     raise "Ya no existe la placa reemplazada: #{target}. Revisá el vínculo." unless i
     parts[i]=part.merge('tag'=>parts[i]['tag'])
    else
     parts<<part
    end
   end
   parts
  end
  def nested(item)
   item.definition.entities.grep(Sketchup::ComponentInstance).select { |c| c.get_attribute(DICT,'manual_nested',false) }
  end
  def transfer(source,entities,tr)
   copy=entities.add_instance(source.definition,tr)
   copy.material=source.material
   copy.layer=source.layer
   copy.name=source.name
   copy.hidden=source.hidden?
   copy.casts_shadows=source.casts_shadows?
   copy.receives_shadows=source.receives_shadows?
   source.attribute_dictionaries&.each { |dict| dict.each_pair { |k,v| copy.set_attribute(dict.name,k,v) } }
   copy.locked=source.locked?
   copy
  end
  def original(entities,target)
   return unless target
   entities.grep(Sketchup::ComponentInstance).find { |c| c.get_attribute(DICT,'part_name')==target && !c.get_attribute(DICT,'manual_nested',false) }
  end
  def cover_original(entities,target)
   if (c=original(entities,target))
    c.set_attribute(DICT,'before_manual_hidden',c.hidden?)
    c.hidden=true
   end
  end
  def insert(item,source,target)
   copy=transfer(source,item.definition.entities,item.transformation.inverse*source.transformation)
   copy.set_attribute(DICT,'manual_nested',true)
   copy.set_attribute(DICT,'manual_target',target) if target
   cover_original(item.definition.entities,target)
   source.erase!
   item.set_attribute(DICT,'manual_copy_owner',item.persistent_id)
  end
  def migrate(item)
   entries=links(item)
   entries.each do |entry|
    source=Sketchup.active_model.find_entity_by_persistent_id(entry['id'])
    raise 'Falta la pieza vinculada. Revisá el componente original.' unless source && source.valid? && source.parent==item.parent && !source.locked?
    extract(item,source)
    insert(item,source,entry['target'])
   end
   write(item,[]) unless entries.empty?
  end
  def carry(item,container,params)
   unless links(item).empty?
    item.make_unique if item.definition.instances.size>1
    migrate(item)
   end
   manual=nested(item)
   manual.each do |c|
    target=c.get_attribute(DICT,'manual_target')
    if target && container.entities.grep(Sketchup::ComponentInstance).none? { |part| part.get_attribute(DICT,'part_name')==target }
     raise "La nueva configuración elimina #{target}. Desvinculá su reemplazo antes de continuar."
    end
    transfer(c,container.entities,c.transformation)
    cover_original(container.entities,target)
   end
  end
  def dimensions_changed?(item,p)
   prior=JSON.parse(item.definition.get_attribute(DICT,'parameters'))
   %w[width height depth].any? { |k| (prior[k].to_f-p[k].to_f).abs>0.001 }
  end
  def manage
   model=Sketchup.active_model
   raise 'Salí de la edición de componentes.' if model.active_path
   selected=model.selection.to_a
   owners=selected.select { |q| Marea::Modulos.placement_record(q) }
   item=owners.first
   raise 'Seleccioná un módulo y su placa manual, o solo el módulo para gestionar sus vínculos.' unless owners.size==1 && selected.size<=2 && !item.locked?
   source=(selected-owners).first
   if source
    raise 'Elegí una placa manual independiente y desbloqueada.' unless source.is_a?(Sketchup::ComponentInstance) && !source.locked? && !source.definition.get_attribute(DICT,'parameters') && !source.get_attribute(DICT,'countertop') && !source.get_attribute(DICT,'shared_run')
    extract(item,source)
    raise 'La pieza ya tiene un vínculo anterior. Seleccioná su módulo y elegí Incorporar vínculos anteriores.' if model.entities.grep(Sketchup::ComponentInstance).any? { |m| links(m).any? { |e| e['id']==source.persistent_id } }
    panels=item.definition.entities.grep(Sketchup::ComponentInstance).filter_map { |c| p=JSON.parse(c.get_attribute(DICT,'part_data','{}'));p['name'] if p['role']=='panel' }
    choices=['Agregar pieza']+panels.map.with_index { |name,i| "Reemplazar #{i+1} · "+name.tr('|','/') }
    answer=UI.inputbox(['Incorporar al módulo'],[choices.first],[choices.join('|')],'Pieza manual')
    return unless answer
    i=choices.index(answer.first);target=i>0 ? panels[i-1] : nil
    taken=links(item).map { |e| e['target'] }+nested(item).map { |c| c.get_attribute(DICT,'manual_target') }
    raise 'Ya existe un reemplazo de esa placa.' if target && taken.include?(target)
   else
    children=nested(item)
    options=children.map.with_index { |c,i| "Desvincular #{i+1} · "+c.definition.name.tr('|','/') }
    legacy=links(item)
    options<<'Incorporar vínculos anteriores' unless legacy.empty?
    options.concat(legacy.map.with_index { |e,i| "Quitar vínculo anterior #{i+1} · "+e['label'].tr('|','/') })
    raise 'Este módulo no tiene piezas manuales.' if options.empty?
    answer=UI.inputbox(['Acción'],[options.first],[options.join('|')],'Piezas manuales')
    return unless answer
    action=options.index(answer.first)
   end
   model.start_operation('Marea · Gestionar pieza manual',true)
   begin
    item.make_unique if item.definition.instances.size>1
    if source
     migrate(item)
     insert(item,source,target)
    elsif action<children.size
     c=nested(item).fetch(action)
     copy=transfer(c,model.entities,item.transformation*c.transformation)
     %w[manual_nested manual_target].each { |key| copy.delete_attribute(DICT,key) }
     base=original(item.definition.entities,c.get_attribute(DICT,'manual_target'))
     if base
      base.hidden=base.get_attribute(DICT,'before_manual_hidden',false)
      base.delete_attribute(DICT,'before_manual_hidden')
     end
     c.erase!
    elsif action==children.size
     migrate(item)
    else
     legacy.delete_at(action-children.size-1)
     write(item,legacy)
    end
    model.selection.clear
    model.selection.add(item)
    model.commit_operation
   rescue StandardError
    model.abort_operation
    raise
   end
  rescue StandardError=>e
   UI.messagebox(e.message)
  end
 end
end
