# encoding: UTF-8
module Marea::Modulos
 def self.start_reference(params,item=nil,model=Sketchup.active_model)
  cancel_placement
  raise 'Volvé al modelo original y salí de la edición de componentes.' unless model==Sketchup.active_model && !model.active_path
  data=Manufacturing.ensure_valid!(Planner.plan(params))
  @reference_tool=ReferenceTool.new(model,data,item);model.select_tool(@reference_tool);true
 end
 class ReferenceTool
  def initialize(model,data,item)
   @model,@data,@item=model,data,item;@ip=Sketchup::InputPoint.new
   @tr=item ? item.transformation : Geom::Transformation.new
   @definition=item.definition if item
   @anchor=@tr.origin unless item
   p=data['parameters'];@size=%w[width depth height].map{|k|p[k].to_f.mm}
  end
  def finished?;!!@finished;end
  def activate;status;end
  def status
   Sketchup.status_text=@anchor ? 'Señalá el destino y hacé clic. X/Y/Z: restringir al eje del mueble; repetir: libre. Esc cancela.' : 'Imán: hacé clic en el punto del mueble que querés apoyar. Después elegí su destino.'
  end
  def pick(x,y,v)
   @dest=nil;@ip.pick(v,x,y);return unless @ip.valid?
   chain=@ip.instance_path.to_a
   return if @item && (@anchor ? chain.include?(@item) : !chain.include?(@item))
   @dest=@ip.position
   if @anchor
    delta=@dest-@anchor
    @surface=false
    if @item && !@axis && @ip.face && @ip.degrees_of_freedom==2 && !@ip.edge && !@ip.vertex
     axes=@ip.face.normal.axes
     normal=axes[0].transform(@ip.transformation).cross(axes[1].transform(@ip.transformation)).normalize
     delta=Geom::Vector3d.new(normal.to_a.map{|u|u*delta.dot(normal)});@surface=true
    end
    if @axis
     axis=[@tr.xaxis,@tr.yaxis,@tr.zaxis][@axis];delta=Geom::Vector3d.new(axis.to_a.map{|s|s*delta.dot(axis)})
    end
    @pose=Geom::Transformation.translation(delta)*@tr
   end
  end
  def onMouseMove(flags,x,y,v);pick(x,y,v);v.tooltip=@dest ? @ip.tooltip : 'Elegí una referencia válida';v.invalidate;end
  def onKeyDown(key,repeat,flags,v)
   return false unless [88,89,90].include?(key)
   return true if repeat>1
   k=key-88;@axis=@axis==k ? nil : k;@dest=nil;v.invalidate;status;true
  end
  def onLButtonDown(flags,x,y,v)
   pick(x,y,v);return unless @dest
   unless @anchor;@anchor=@dest;@dest=nil;status;v.invalidate;return;end
   raise 'El modelo cambió. Volvé a elegir el módulo.' unless Sketchup.active_model==@model && !@model.active_path
   if @item
    raise 'El módulo cambió.' unless @item.valid? && !@item.locked? && @item.definition==@definition && @item.transformation.to_a==@tr.to_a
    @model.start_operation('Marea · Imantar módulo',true)
    begin;@item.transformation=@pose;@model.commit_operation;rescue StandardError;@model.abort_operation;raise;end
   else
    ::Marea::Modulos.generate(@data['parameters'],nil,@model,@pose)
   end
   cancel
  rescue StandardError=>e;UI.messagebox(e.message);cancel;end
  def draw(v)
   @ip.draw(v) if @dest && @ip.display?
   return unless @dest && @anchor && @pose
   w,d,h=@size;q=[[0,0,0],[w,0,0],[w,d,0],[0,d,0],[0,0,h],[w,0,h],[w,d,h],[0,d,h]].map{|a|Geom::Point3d.new(a).transform(@pose)}
   v.drawing_color='DodgerBlue';v.line_width=2;v.draw(GL_LINES,PlacementTool::EDGES.flat_map{|a,b|[q[a],q[b]]})
   v.draw_text([16,16],@axis ? "Eje #{%w[X Y Z][@axis]} · clic para colocar" : (@surface ? 'Apoyar sobre esta cara · conserva la posición lateral' : 'Clic para colocar · libre'))
  end
  def getMenu(menu,*args);menu.add_item('Imán por caras · opciones avanzadas'){cancel;::Marea::Modulos.begin_docking(@data['parameters'],@item,@model)};end
  def cancel;@finished=true;@model.select_tool(nil);end
  def deactivate(v);@finished=true;v.invalidate;end
  def onCancel(reason,v);cancel;end
 end
end
