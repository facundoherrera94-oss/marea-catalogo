# encoding: UTF-8
module Marea::Modulos
 module PortableWardrobe
  def self.start
   Marea::Modulos.cancel_placement
   model=Sketchup.active_model
   raise 'Salí de la edición de componentes.' if model.active_path
   rows=UI.inputbox(['Nombre del conjunto','Ancho terminado (mm)','Alto terminado (mm)','Profundidad total con guías (mm)','Torre izquierda (ancho mm)','Torre derecha (ancho mm)','Baulera desde la cara inferior del estante hasta el techo exterior (mm)','Puertas corredizas','Material del casco','Material de las hojas'],
    ['Placard desmontable',2900,2400,600,700,700,450,'Un frente de altura completa','Blanco MDF','Madera MDF'],
    ['','','','','','','','Dos frentes independientes|Un frente de altura completa','',''],'Placard desmontable · Euro Classic')
   return unless rows
   title=rows.first.to_s.strip
   raise 'Ingresá un nombre para el conjunto.' if title.empty?
   entries=layout(*rows[1..6].map { |v| Float(v) },rows[7]=='Dos frentes independientes',rows[8],rows[9])
   model.select_tool(PlaceWardrobe.new(model,title,entries))
  rescue StandardError=>e
   UI.messagebox(e.message)
  end
  def self.edit_front(model,target,saved)
   result=UI.inputbox(['Material del marco','Material de las hojas'],[saved['material'],saved['front_material']],'Frente compartido · materiales')
   return unless result
   raise 'Ingresá ambos materiales.' if result.any? { |v| v.to_s.strip.empty? }
   Marea::Modulos.generate(saved.merge('material'=>result[0],'front_material'=>result[1]),target,model)
  rescue StandardError=>e
   UI.messagebox(e.message)
  end
  class PlaceWardrobe
   def initialize(model,title,entries)
    @model=model;@title=title;@entries=entries;@point=Sketchup::InputPoint.new
   end
   def activate
    Sketchup.status_text='Placard · Hacé clic en la esquina inferior izquierda del frente. El ancho sigue el eje rojo. Esc cancela.'
   end
   def onMouseMove(flags,x,y,view)
    @point.pick(view,x,y);view.invalidate
   end
   def draw(view)
    @point.draw(view) if @point.valid?
   end
   def onCancel(reason,view)
    @model.select_tool(nil)
   end
   def onLButtonDown(flags,x,y,view)
    @point.pick(view,x,y);return unless @point.valid? && !@model.active_path
    origin=@point.position
    @model.start_operation('Marea · Placard desmontable',true)
    begin
     seq=@model.get_attribute(DICT,'set_sequence',0)+1;id=format('C%02d',seq)
     @model.set_attribute(DICT,'set_sequence',seq);@model.set_attribute(DICT,"set_title_#{id}",@title)
     items=@entries.map do |p,offset|
      tr=Geom::Transformation.translation(origin.to_a)*Geom::Transformation.translation(offset.map(&:mm))
      Marea::Modulos.generate(p,nil,@model,tr,batch:true)
      item=@model.selection.first
      saved=JSON.parse(item.definition.get_attribute(DICT,'parameters')).merge('name'=>p['name'])
      item.definition.set_attribute(DICT,'parameters',JSON.generate(saved))
      item.name=ModuleIdentity.label(item,saved)
      item.set_attribute(DICT,'furniture_set',id)
      item
     end
     @model.selection.clear;@model.selection.add(items)
     @model.commit_operation
    rescue StandardError=>e
     @model.abort_operation;UI.messagebox(e.message)
    ensure
     @model.select_tool(nil)
    end
   end
  end
 end
end
