# encoding: UTF-8
require_relative 'dock_math'
module Marea
 module Modulos
  def self.begin_docking(parameters,item=nil,model=Sketchup.active_model)
   cancel_placement
   raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==model && !model.active_path
   data=Planner.plan(parameters)
   @dock_tool=DockTool.new(model,data,item);model.select_tool(@dock_tool);true
  rescue StandardError => e
   UI.messagebox(e.message);false
  end
  class DockTool < PlacementTool
   LABELS={'left'=>'A la izquierda','right'=>'A la derecha','front'=>'Delante','back'=>'Detrás','plinth'=>'Sobre zócalo','ground'=>'Piso del modelo Z=0','floor'=>'Sobre piso / superficie','ceiling'=>'Bajo techo / superficie','wall'=>'Contra pared / cara vertical'}.freeze
   def initialize(model,data,item=nil)
    super
    @source_definition=item.definition if item
    @source_transform=item.transformation.to_a if item
    @moving_contact={'box'=>DockMath.contact(data['parts']),'angle'=>@angle,'origin'=>item ? item.transformation.origin.to_a.map(&:to_mm) : [0,0,0]}
    @options=DockMath.options({'mode'=>'auto','confirm'=>'click'});@locked=false;@candidate=nil;@pose=nil;@error=nil
   end
   def activate
    @dialog=UI::HtmlDialog.new(dialog_title:'Marea · Imán',preferences_key:'marea.dock.v029',width:390,height:530,resizable:true,scrollable:true)
    @dialog.set_file(File.join(__dir__,'dock.html'))
    @dialog.add_action_callback('ready') { |_c| @dialog.execute_script("loadDock(#{JSON.generate(@options)})");report }
    @dialog.add_action_callback('configure') do |_c,json|
     begin
      previous_scope=@options['scope'];previous_mode=@options['mode'];@options=DockMath.options(JSON.parse(json))
      @input_valid=true
      if (previous_mode=='ground')!=(@options['mode']=='ground')
       @locked=false;@candidate=nil;@raw_hit=nil
      end
      @candidate=describe(@raw_hit) if @raw_hit && previous_scope!=@options['scope']
      refresh_pose
     rescue StandardError => e;@input_valid=false;@pose=nil;@error=e.message;report;@model.active_view.invalidate;end
    end
    @dialog.add_action_callback('invalid_dock') { |_c| @input_valid=false;@pose=nil;@error='Completá los valores del panel antes de colocar.';report;@model.active_view.invalidate }
    @dialog.add_action_callback('choose_again') { |_c| @locked=false;@raw_hit=nil;@candidate=nil;@pose=nil;@error=nil;report;@model.active_view.invalidate }
    @dialog.add_action_callback('apply_dock') { |_c| apply }
    @dialog.add_action_callback('free_move') do |_c|
     data=@data;item=@item;model=@model;cancel;Modulos.begin_placement(data['parameters'],item,model)
    end
    @dialog.set_on_closed { cancel(false) }
    @dialog.show;instructions
   end
   def instructions
    Sketchup.status_text=@locked ? 'Destino fijo. Revisá y pulsá Aplicar. Esc cancela.' : direct? ? 'Señalá una cara: vista previa azul. Clic coloca el módulo. Esc cancela.' : 'Apuntá al destino y hacé clic para fijarlo. Después pulsá Aplicar. Esc cancela.'
   end
   def direct?;@options['confirm']=='click';end
   def report
    return if @finished || !@dialog
    mode=@candidate && @options['mode']=='auto' && !@error ? DockMath.auto_mode(@candidate) : @options['mode']
    text=@error || (@candidate ? "#{LABELS[mode]} · #{@candidate['label']}" : 'Señalá una cara de un módulo, grupo o componente en el modelo.')
    text+="\nBase resultante: #{(@pose['origin'][2]+@moving_contact['box'][0][2]).round(2)} mm" if @pose
    @dialog.execute_script("dockStatus(#{JSON.generate({'text'=>text,'locked'=>@locked,'valid'=>!!@pose,'error'=>!!@error})})")
    instructions
   end
   def pick(view,x,y)
    ray=view.pickray(x,y);direction=ray[1].normalize;hit=nil
    if @options['mode']=='ground'
     point=Geom.intersect_line_plane(ray,[Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1)])
     return nil unless point && (point-ray[0]).dot(direction)>0
     return {'point'=>point,'path'=>[],'ray'=>direction,'ground'=>true}
    end
    # Atravesar solamente la geometría del módulo que se está moviendo.
    # No modifica etiquetas, ocultamiento ni selección para hacer la captura.
    128.times do
     hit=@model.raytest(ray,true);return nil unless hit
     break unless @item && hit[1].include?(@item)
     ray=[hit[0].offset(direction,0.05.mm),direction];hit=nil
    end
    return nil unless hit
    {'point'=>hit[0],'path'=>hit[1],'ray'=>direction}
   end
   def describe(raw)
    return nil unless raw
    path=raw['path'];raise 'El destino ya no existe.' unless path.all? { |e| e.valid? && (!e.respond_to?(:hidden?) || !e.hidden?) && (!e.respond_to?(:layer) || e.layer.visible?) }
    raise 'No se puede usar el propio módulo como destino.' if @item && path.include?(@item)
    tr=Geom::Transformation.new;containers=[];face=nil;face_tr=nil
    path.each do |entity|
     if entity.respond_to?(:transformation)
      tr=tr*entity.transformation;containers << [entity,tr]
     elsif entity.is_a?(Sketchup::Face);face=entity;face_tr=tr;end
    end
    record={'hit'=>raw['point'].to_a.map(&:to_mm),'label'=>'Cara del modelo'}
    if raw['ground'];record['normal']=[0,0,1];record['label']='Piso del modelo Z=0';return record;end
    if face
     vertices=face.outer_loop.vertices.map { |v| v.position.transform(face_tr) }
     record['face_points']=vertices.map { |v| v.to_a.map(&:to_mm) }
     normal=nil
     vertices.drop(1).each_cons(2) { |a,b| v=(a-vertices[0]).cross(b-vertices[0]);if v.length>0.00001;normal=v.normalize;break;end }
     if normal;normal.reverse! if normal.dot(raw['ray'])>0;record['normal']=normal.to_a;end
    end
    chosen=if @options['scope']=='inner';containers.last
    else;containers.find { |e,t| e.get_attribute(DICT,'module',false) } || containers.first;end
    if chosen
     entity,transform=chosen
     record['label']=entity.name.to_s.empty? ? 'Grupo / componente' : entity.name.to_s
     # Ejes inclinados o deformados no sirven para definir costados verticales.
     x=transform.xaxis;y=transform.yaxis;z=transform.zaxis
     upright=[x,y,z].all? { |v| v.length>0.000001 } && x.z.abs/x.length<0.001 && y.z.abs/y.length<0.001 && z.normalize.z.abs>0.999 && x.normalize.dot(y.normalize).abs<0.001
     if upright
      record['angle']=Math.atan2(x.y,x.x)
      if entity.get_attribute(DICT,'module',false)
       params=JSON.parse(entity.definition.get_attribute(DICT,'parameters'))
       local=DockMath.corners(DockMath.contact(Planner.plan(params)['parts']))
       record['points']=local.map { |q| Geom::Point3d.new(q.map(&:mm)).transform(transform).to_a.map(&:to_mm) }
      else
       bounds=entity.definition.bounds
       record['points']=[0,1,3,2,4,5,7,6].map { |i| bounds.corner(i).transform(transform).to_a.map(&:to_mm) }
      end
     end
    end
    record
   end
   def refresh_pose
    @pose=nil;@error=nil
    if @candidate
     @pose=DockMath.pose(@moving_contact,@candidate,@options)
     @points=world(@wire,@pose)
     @bounds=world(DockMath.corners(@moving_contact['box']),@pose)
    end
    report;@model.active_view.invalidate
   rescue StandardError => e
    @pose=nil;@error=e.message;report;@model.active_view.invalidate
   end
   def onMouseMove(flags,x,y,view)
    return if @finished || @locked || @input_valid==false
    @raw_hit=pick(view,x,y);@candidate=describe(@raw_hit);refresh_pose
   rescue StandardError => e;@pose=nil;@candidate=nil;@error=e.message;report;view.invalidate;end
   def onLButtonDown(flags,x,y,view)
    return if @finished || @locked || @input_valid==false
    onMouseMove(flags,x,y,view)
    return unless @candidate && @pose
    @locked=true;report;view.invalidate
    apply if direct?
   end
   def apply
    return if @finished
    raise 'Fijá un destino válido con un clic antes de aplicar.' unless @locked && @pose
    raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==@model && !@model.active_path
    current=describe(@raw_hit)
    raise 'El destino cambió. Elegí nuevamente el destino.' unless current==@candidate
    transform=transformation(@pose)
    if @item
     raise 'El módulo cambió, se eliminó o se bloqueó. Volvé a iniciar el imán.' unless @item.valid? && !@item.locked? && @item.definition==@source_definition && @item.transformation.to_a==@source_transform
     @model.start_operation('Marea · Imán preciso',true)
     begin
      @item.transformation=transform;@model.selection.clear;@model.selection.add(@item);@model.commit_operation
     rescue StandardError;@model.abort_operation;raise;end
    else
     Modulos.generate(@data['parameters'],nil,@model,transform)
    end
    cancel
   rescue StandardError => e
    @error=e.message;@pose=nil;report
   end
   def draw(view)
    return if @finished
    if @candidate && @candidate['points']
     points=@candidate['points'].map { |q| Geom::Point3d.new(q.map(&:mm)) }
     view.line_width=2;view.line_stipple='-';view.drawing_color='DarkOrange';view.draw(GL_LINES,EDGES.flat_map { |a,b| [points[a],points[b]] });view.line_stipple=''
    end
    if @pose
     view.drawing_color='SlateGray';view.line_width=1;view.draw(GL_LINES,@points)
     view.drawing_color=@locked ? 'Green' : 'DodgerBlue';view.line_width=3;view.draw(GL_LINES,EDGES.flat_map { |a,b| [@bounds[a],@bounds[b]] })
    end
    view.draw_text([16,16],@error || (@locked ? 'Destino fijo · Revisá y aplicá desde el panel' : direct? ? 'Clic para colocar · Esc cancela' : 'Clic en el destino para fijarlo'))
   end
   def getExtents
    b=Geom::BoundingBox.new;@model.bounds.tap { |bb| b.add(bb) };@bounds&.each { |p| b.add(p) };b
   end
   def onKeyDown(*args);false;end
   def onKeyUp(*args);false;end
   def onUserText(*args);end
   def enableVCB?;false;end
   def getMenu(menu,*args);menu.add_item('Elegir otro destino') { @locked=false;@pose=nil;@candidate=nil;report };menu.add_item('Cancelar') { cancel };end
   def resume(view);instructions;view.invalidate;end
   def suspend(view);view.invalidate;end
   def deactivate(view);cancel(true,false);view.invalidate;end
   def onCancel(reason,view);cancel;end
   def cancel(close=true,deselect=true)
    return if @finished
    @finished=true;@dialog.close if close && @dialog;Sketchup.status_text=''
    @model.select_tool(nil) if deselect && Sketchup.active_model==@model;@model.active_view.invalidate
   end
  end
 end
end
