# encoding: UTF-8
module Marea
 module Modulos
  def self.start_infill
   cancel_placement
   model=Sketchup.active_model
   raise 'Salí de la edición de grupos o componentes antes de marcar el vano.' if model.active_path
   @dialog.close if @dialog
   p=JSON.parse(JSON.generate(Planner::DEFAULTS))
   p.merge!(JSON.parse(model.get_attribute(DICT,'last_parameters','{}')))
   p.merge!('module_type'=>'infill','name'=>'Vano01','part_adjustments'=>{},'edge_overrides'=>{},'handle_style'=>'none')
   p.merge!('cap_enabled'=>false,'side_cover'=>'none','filler_side'=>'none','corner_type'=>'none',
            'front_system'=>'columns','screws_enabled'=>false,'wall_brackets'=>false,'loft_mode'=>'none')
   p.delete('classic_summary')
   p.delete('wardrobe_component')
   @infill_tool=InfillMeasureTool.new(model,p);model.select_tool(@infill_tool)
  rescue StandardError => e
   UI.messagebox(e.message)
  end
  def self.show_infill_dialog(p,tr,target,model)
   raise 'El vano debe estar vertical, sin escalar ni reflejar.' if target && !placement_record(target)
   dialog=UI::HtmlDialog.new(dialog_title:'Marea · Completar espacio',preferences_key:'marea.infill.v016',width:600,height:850,resizable:true,scrollable:true)
   preview=InfillPreviewTool.new(model,tr,p,dialog)
   @infill_tool=preview;@infill_dialog=dialog;model.select_tool(preview)
   original_definition=target.definition if target
   original_transform=target.transformation.to_a if target
   dialog.set_file(File.join(__dir__,'infill.html'))
   dialog.add_action_callback('ready') { |_ctx| dialog.execute_script("loadForm(#{JSON.generate(p)})") }
   dialog.add_action_callback('preview_infill') do |_ctx,json|
    id=nil
    begin
     request=JSON.parse(json);id=request['id'];data=Planner.plan(request.fetch('parameters'))
     preview.update(data,nil)
     dialog.execute_script("receive(#{JSON.generate({'id'=>id,'summary'=>data['infill_summary'],'parts'=>data['parts'],'parameters'=>data['parameters'],'front_measures'=>data.fetch('front_measures',[]),'manufacturing'=>data.fetch('manufacturing',[])})})")
    rescue StandardError => e
     preview.update(nil,e.message)
     dialog.execute_script("receive(#{JSON.generate({'id'=>id,'error'=>e.message})})")
    end
   end
   dialog.add_action_callback('build_infill') do |_ctx,json|
    begin
     raise 'La vista previa ya se cerró. Volvé a marcar el espacio.' if preview.finished?
     raise 'Volvé al archivo original y salí de la edición de componentes.' unless Sketchup.active_model==model && !model.active_path
     if target
      raise 'El componente cambió mientras editabas. Volvé a abrirlo.' unless target.valid? && target.definition==original_definition && target.transformation.to_a==original_transform
     end
     if generate(JSON.parse(json),target,model,tr)
      preview.cancel
     else
      dialog.execute_script('unlock()')
     end
    rescue StandardError => e
     dialog.execute_script("fail(#{JSON.generate(e.message)})")
    end
   end
   dialog.set_on_closed do
    @infill_dialog=nil if @infill_dialog==dialog
    preview.cancel(false)
   end
   dialog.show
  end
  class InfillMeasureTool
   PROMPTS=['1/4 · Esquina inferior izquierda del vano, mirando el frente.','2/4 · Esquina inferior derecha, a la misma altura.','3/4 · Borde superior frontal. También podés escribir el alto en mm y Enter.','4/4 · Límite posterior del vano. También podés escribir la profundidad en mm y Enter.'].freeze
   def initialize(model,p);@model=model;@p=p;@points=[];@ip=Sketchup::InputPoint.new;@finished=false;end
   def finished?;@finished;end
   def activate;status;end
   def status;Sketchup.status_text=PROMPTS[@points.length];Sketchup.set_status_text(@points.length==3 ? 'Profundidad (mm)' : 'Alto (mm)',SB_VCB_LABEL);end
   def enableVCB?;@points.length>=2;end
   def onMouseMove(flags,x,y,view);@ip.pick(view,x,y);view.tooltip=@ip.tooltip if @ip.valid?;view.invalidate;end
   def draw(view)
    @ip.draw(view) if @ip.valid?
    view.drawing_color='DodgerBlue';view.line_width=3
    pts=@points.map { |q| Geom::Point3d.new(q.map(&:mm)) }
    pts << @ip.position if @ip.valid?
    view.draw(GL_LINE_STRIP,pts) if pts.length>1
   end
   def onLButtonDown(flags,x,y,view)
    @ip.pick(view,x,y);accept(@ip.position.to_a.map(&:to_mm)) if @ip.valid?
   end
   def onUserText(text,view)
    return unless @points.length>=2
    value=Float(text.strip.tr(',','.'));raise 'Ingresá una medida positiva en mm.' unless value.finite? && value>0
    frame=Infill.frame(@points)
    q=frame['origin'].dup
    if @points.length==2; q[2]+=value
    else; q=q.each_with_index.map { |v,i| v+frame['yaxis'][i]*value };end
    accept(q)
   rescue StandardError => e
    UI.messagebox(e.message)
   end
   def accept(q)
    raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==@model && !@model.active_path
    proposed=@points+[q];frame=Infill.frame(proposed) if proposed.length>=2
    @points=proposed
    if @points.length==4
     @p.merge!(frame.select { |k,v| %w[width height depth].include?(k) })
     tr=Geom::Transformation.axes(Geom::Point3d.new(frame['origin'].map(&:mm)),Geom::Vector3d.new(frame['xaxis']),Geom::Vector3d.new(frame['yaxis']),Geom::Vector3d.new(0,0,1))
     @finished=true
     Modulos.show_infill_dialog(@p,tr,nil,@model)
    else;status;@model.active_view.invalidate;end
   rescue StandardError => e
    UI.messagebox(e.message)
   end
   def onCancel(reason,view);cancel;end
   def deactivate(view);@finished=true;Sketchup.status_text='';view.invalidate;end
   def cancel;return if @finished;@finished=true;@model.select_tool(nil);end
  end
  class InfillPreviewTool < PlacementTool
   def initialize(model,tr,p,dialog)
    @model=model;@tr=tr;@p=p;@dialog=dialog;@finished=false;@data=nil;@error=nil
   end
   def activate;Sketchup.status_text='Configurá el contenido. Las medidas de los huecos se muestran antes de crear. Esc cancela.';end
   def update(data,error);return if @finished;@data=data;@error=error;@p=data['parameters'] if data;@model.active_view.invalidate;end
   def world(q);Geom::Point3d.new(q.map(&:mm)).transform(@tr);end
   def outline;corners([0,0,0],%w[width depth height].map { |k| Float(@p[k]) });end
   def getExtents
    b=Geom::BoundingBox.new;outline.each { |q| b.add(world(q)) }
    (@data ? @data['parts'] : []).each { |part| corners(part['pos'],part['size']).each { |q| b.add(world(q)) } };b
   end
   def draw(view)
    view.line_width=2;view.drawing_color=@error ? 'Red' : 'DodgerBlue';view.line_stipple='-'
    view.draw(GL_LINES,lines(outline).map { |q| world(q) });view.line_stipple=''
    if @data
     view.drawing_color='DarkOrange'
     @data['parts'].select { |part| part['role']=='panel' }.each { |part| view.draw(GL_LINES,lines(corners(part['pos'],part['size'])).map { |q| world(q) }) }
     @data['annotations'].each { |a| view.draw_text(view.screen_coords(world(a['pos'])),a['text'],color:'Black',size:12) }
    end
    text=@error || "Vano: #{@p['width'].to_f.round(1)} × #{@p['height'].to_f.round(1)} × #{@p['depth'].to_f.round(1)} mm"
    view.draw_text(view.screen_coords(world([0,0,@p['height'].to_f+35])),text,color:@error ? 'Red' : 'Navy',size:12)
   end
   def enableVCB?;false;end
   def resume(view);activate;view.invalidate;end
   def getMenu(*args);end
   def onMouseMove(*args);end
   def onLButtonDown(*args);end
   def onKeyDown(*args);end
   def onKeyUp(*args);end
   def onUserText(*args);end
   def onCancel(reason,view);cancel;end
   def deactivate(view);cancel(true,false);view.invalidate;end
   def cancel(close=true,deselect=true)
    return if @finished
    @finished=true;@dialog.close if close
    Sketchup.status_text='';@model.select_tool(nil) if deselect && Sketchup.active_model==@model
    @model.active_view.invalidate
   end
  end
 end
end
