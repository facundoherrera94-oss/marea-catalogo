# encoding: UTF-8
require 'digest'
module Marea::Modulos
 HARDWARE_TAGS=['Pistones','Manijas','Perfiles de agarre','Herrajes','Patas','Perfiles Classic','Herrajes Classic','Barrales','Soportes barral','Escuadras de colgado','Kits corredizos','Tornillería','Bachas'].freeze
 def self.part_layer(model,tag)
  layer=model.layers["Marea · #{tag}"] || model.layers.add("Marea · #{tag}")
  if model.layers.respond_to?(:add_folder)
   group=if ['Mesadas','Alzadas de mesada','Bachas'].include?(tag);'Marea · 04 Mesadas'
    elsif tag=='Tornillería';'Marea · 05 Tornillería'
    elsif HARDWARE_TAGS.include?(tag);'Marea · 03 Herrajes'
    elsif ['Puertas','Frentes de cajones','Puertas corredizas'].include?(tag);'Marea · 02 Frentes'
    else;'Marea · 01 Placas';end
   folder=model.layers.folders.find { |f| f.name==group } || model.layers.add_folder(group)
   folder.add_layer(layer) unless layer.folder==folder
  end
  layer
 end
 def self.organize_tags
  model=Sketchup.active_model;model.start_operation('Marea · Organizar etiquetas',true)
  TAGS.each { |t| part_layer(model,t) if model.layers["Marea · #{t}"] }
  model.commit_operation
 rescue StandardError=>e
  model.abort_operation;UI.messagebox(e.message)
 end
 def self.box(model,entities,part,p,band,index,cache)
  return raw_box(model,entities,part,p,band,index,{}) unless part['role']=='hardware'
  screw_transform=nil
  if part['tag']=='Tornillería'
   axis=part['size'].each_with_index.max[1];axes={0=>[1,2,0],1=>[2,0,1],2=>[0,1,2]}[axis];basis=[[1,0,0],[0,1,0],[0,0,1]]
   screw_transform=Geom::Transformation.axes(Geom::Point3d.new(part['pos'].map(&:mm)),*axes.map { |a| Geom::Vector3d.new(basis[a]) })
   dims=axes.map { |a| part['size'][a] };radius=dims[0]/2
   part=part.merge('pos'=>[0,0,0],'size'=>dims,'primitives'=>[{'kind'=>'cylinder','a'=>[radius,radius,0],'b'=>[radius,radius,dims[2]],'radius'=>radius}])
  end
  name,pack=Production.purchase(part)
  shape=part.slice('size','segments','primitives','shape','assembly')
  key=Digest::SHA256.hexdigest(JSON.generate([name,shape]))
  definition=cache[key] || model.definitions.find { |d| d.get_attribute(DICT,'hardware_key')==key }
  if definition
   angle=part.fetch('rotation_z',0)
   tr=Geom::Transformation.translation(part['pos'].map(&:mm))*Geom::Transformation.rotation(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),angle)
   child=entities.add_instance(definition,tr)
  elsif part['assembly']
   definition=model.definitions.add(name)
   part['assembly'].each_with_index do |q,i|
    group=definition.entities.add_group
    group.name=q['name'];group.layer=model.layers[0]
    visual=raw_box(model,group.entities,q,p,nil,i,{})
    visual.explode
    group.material=material(model,name,5,p)
    group.set_attribute(DICT,'part_name',q['name'])
    group.set_attribute(DICT,'motion',JSON.generate(q['motion'])) if q['motion']
    group.set_attribute(DICT,'closed_transform',group.transformation.to_a)
   end
   child=entities.add_instance(definition,Geom::Transformation.new)
  else
   canonical=part.merge('name'=>name)
   child=raw_box(model,entities,canonical,p,nil,index,{})
   definition=child.definition;definition.name=name
  end
  definition.set_attribute(DICT,'hardware_key',key)
  definition.set_attribute(OCL,'instance_count_by_part',pack)
  definition.set_attribute(OCL,'tags',[part['tag'],pack==2 ? 'Compra por par' : 'Compra por unidad'])
  definition.description=part.fetch('machining_note',pack==2 ? 'Un par comercial = dos laterales. Cantidad de OpenCutList expresada en pares.' : '')
  child.name=name;child.layer=part_layer(model,part['tag']);child.material=material(model,name,5,p)
  child.transformation=screw_transform if screw_transform
  cache[key]=definition;child
 end
end
