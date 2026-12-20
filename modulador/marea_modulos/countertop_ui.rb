# encoding: UTF-8
require_relative 'countertops'
module Marea::Modulos
 def self.countertop_instances(model)
  model.entities.grep(Sketchup::ComponentInstance).select { |q| q.get_attribute(DICT,'countertop',false) }
 end
 def self.countertop_records(items,anchor)
  items.map do |item|
   record=placement_record(item)
   raise 'Seleccioná módulos Marea sin escalar, visibles y desbloqueados.' unless record && !item.locked? && !item.hidden? && item.layer.visible?
   tr=anchor.inverse*item.transformation
   raise 'Los módulos deben estar verticales.' unless tr.zaxis.dot(Geom::Vector3d.new(0,0,1))>0.99999
   angle=(Math.atan2(tr.xaxis.y,tr.xaxis.x)*180/Math::PI).round(5)
   x,y,z=tr.origin.to_a.map(&:to_mm)
   {'x'=>x,'y'=>y,'z'=>z,'angle'=>angle,'id'=>item.persistent_id,'parameters'=>record['parameters']}
  end
 end
 def self.countertop_sources(item,model)
  ids=JSON.parse(item.get_attribute(DICT,'source_ids','[]'))
  sources=model.entities.grep(Sketchup::ComponentInstance).select { |q| ids.include?(q.persistent_id) }
  raise 'Faltan módulos de apoyo de esta mesada.' if sources.empty? || sources.length!=ids.length
  sources
 end
 def self.check_countertop(item,model)
  sources=countertop_sources(item,model)
  raise 'Mesada desactualizada: seleccionála y usá Mesada de conjunto para recalcularla.' unless item.get_attribute(DICT,'source_fingerprint')==run_fingerprint(sources) && item.get_attribute(DICT,'original_transform')==item.transformation.to_a
  item.definition.entities.grep(Sketchup::ComponentInstance).each do |child|
   raise 'Se movió una pieza interior de la mesada. Usá Mesada de conjunto para regenerarla y Ubicar / mover bacha para actualizar el calado.' unless child.get_attribute(DICT,'countertop_transform')==child.transformation.to_a
  end
  p=JSON.parse(item.definition.get_attribute(DICT,'countertop_options'))
  Countertops.plan(countertop_records(sources,item.transformation),p)
 end
 def self.build_countertop(model,items,anchor,options,target=nil)
  raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==model && !model.active_path
  raise 'La mesada ya no existe o está bloqueada.' if target && (!target.valid? || target.locked?)
  records=countertop_records(items,anchor);data=Countertops.plan(records,options)
  if options['toe_kick']
   related=run_instances(model).any? { |r| !(JSON.parse(r.get_attribute(DICT,'source_ids','[]')) & items.map(&:persistent_id)).empty? && r.definition.entities.grep(Sketchup::ComponentInstance).any? { |q| JSON.parse(q.get_attribute(DICT,'part_data','{}'))['tag']=='Zócalos' } }
   raise 'Ya hay zócalos corridos vinculados. Desactivá Zócalo inferior en esta mesada para no duplicarlos.' if related
  end
  old=countertop_instances(model).reject { |q| q==target }
  raise 'Algún módulo ya tiene mesada vinculada. Seleccioná esa mesada para editarla.' if old.any? { |q| !(JSON.parse(q.get_attribute(DICT,'source_ids','[]')) & items.map(&:persistent_id)).empty? }
  model.start_operation('Marea · Mesada y calado de bacha',true)
  begin
   definition=run_definition(model,data,'Mesada de conjunto')
   definition.set_attribute(DICT,'countertop_options',JSON.generate(data['options']))
   definition.entities.grep(Sketchup::ComponentInstance).each { |q| q.set_attribute(DICT,'countertop_transform',q.transformation.to_a) }
   item=target || model.entities.add_instance(definition,anchor)
   item.definition=definition if target
   item.name='Marea · Mesada de conjunto';item.layer=model.layers[0]
   item.set_attribute(DICT,'countertop',true);item.set_attribute(DICT,'source_ids',JSON.generate(items.map(&:persistent_id)))
   item.set_attribute(DICT,'source_fingerprint',run_fingerprint(items));item.set_attribute(DICT,'original_transform',item.transformation.to_a)
   model.selection.clear;model.selection.add(item);model.commit_operation
   item
  rescue StandardError
   model.abort_operation;raise
  end
 end
 def self.countertop_dialog
  cancel_placement;model=Sketchup.active_model;selection=model.selection.to_a
  raise 'Salí de la edición de componentes. Seleccioná módulos de apoyo o una mesada Marea.' if model.active_path || selection.empty?
  target=selection.length==1 && selection[0].get_attribute(DICT,'countertop',false) ? selection[0] : nil
  items=target ? countertop_sources(target,model) : selection
  anchor=target ? target.transformation : items.first.transformation
  records=countertop_records(items,anchor);options=target ? JSON.parse(target.definition.get_attribute(DICT,'countertop_options')) : Countertops::DEFAULTS.dup
  unless target
   options['sink_x']=Float(records[0]['parameters']['width'])/2;options['sink_y']=Float(records[0]['parameters']['depth'])/2
  end
  @countertop_dialog.close if @countertop_dialog
  dialog=UI::HtmlDialog.new(dialog_title:'Marea · Mesada de conjunto',preferences_key:'marea.countertop',width:850,height:840,resizable:true,scrollable:true);@countertop_dialog=dialog
  dialog.set_file(File.join(__dir__,'countertop.html'))
  fingerprint=run_fingerprint(items)
  guard=lambda do
   raise 'Los módulos cambiaron. Cerrá y abrí nuevamente esta ventana.' unless model==Sketchup.active_model && items.all?(&:valid?) && run_fingerprint(items)==fingerprint
   raise 'La mesada cambió de posición o está bloqueada.' if target && (!target.valid? || target.locked? || target.transformation.to_a!=anchor.to_a)
  end
  dialog.add_action_callback('ready') { |_ctx| dialog.execute_script("loadCountertop(#{JSON.generate(options)})") }
  dialog.add_action_callback('preview_countertop') do |_ctx,json|
   begin
    request=JSON.parse(json);request_id=request['request_id']
    guard.call;data=Countertops.plan(records,request.fetch('options',request));dialog.execute_script("showCountertop(#{JSON.generate(data)},'',#{JSON.generate(request_id)})")
   rescue StandardError=>e;dialog.execute_script("showCountertop(null,#{JSON.generate(e.message)},#{JSON.generate(request_id)})");end
  end
  dialog.add_action_callback('build_countertop') do |_ctx,json|
   begin
    guard.call;build_countertop(model,items,anchor,JSON.parse(json),target);dialog.close
   rescue StandardError=>e;dialog.execute_script("showCountertop(null,#{JSON.generate(e.message)})");end
  end
  dialog.set_on_closed { @countertop_dialog=nil if @countertop_dialog==dialog };dialog.show
 rescue StandardError=>e;UI.messagebox(e.message)
 end
 class SinkPlacementTool
  def initialize(item,model)
   @item=item;@model=model;@sources=Marea::Modulos.countertop_sources(item,model);@anchor=item.transformation
   @options=JSON.parse(item.definition.get_attribute(DICT,'countertop_options'));@options['sink_enabled']=true
   @records=Marea::Modulos.countertop_records(@sources,@anchor);@fingerprint=Marea::Modulos.run_fingerprint(@sources)
   @z=@records.map { |r| r['z']+Float(r['parameters']['height']) }.max+Float(@options['thickness'])
  end
  def activate;Sketchup.status_text='Marea · Mové el cursor sobre la mesada; clic coloca la bacha y rehace el calado. Esc cancela.';end
  def onMouseMove(_flags,x,y,view)
   ray=view.pickray(x,y);plane=[Geom::Point3d.new(0,0,@z.mm).transform(@anchor),@anchor.zaxis]
   hit=Geom.intersect_line_plane(ray,plane);@candidate=nil;@error=nil
   if hit
    point=hit.transform(@anchor.inverse)
    @candidate=@options.merge('sink_x'=>point.x.to_mm.round(1),'sink_y'=>point.y.to_mm.round(1))
    begin;@data=Countertops.plan(@records,@candidate);rescue StandardError=>e;@error=e.message;end
   end
   view.tooltip=@error || (@candidate ? "Centro bacha: #{@candidate['sink_x']}, #{@candidate['sink_y']} mm · clic para colocar" : 'Apuntá a la mesada');view.invalidate
  end
  def draw(view)
   return unless @candidate
   w=Float(@candidate['cut_width']);d=Float(@candidate['cut_depth']);w,d=d,w if @candidate['sink_turn'].to_i==90
   x=@candidate['sink_x'];y=@candidate['sink_y']
   pts=[[x-w/2,y-d/2],[x+w/2,y-d/2],[x+w/2,y+d/2],[x-w/2,y+d/2]].map { |a,b| Geom::Point3d.new(a.mm,b.mm,(@z+1).mm).transform(@anchor) }
   view.drawing_color=@error ? 'red' : 'green';view.line_width=3;view.draw(GL_LINE_LOOP,pts)
  end
  def onLButtonDown(_flags,_x,_y,_view)
   return unless @candidate
   raise @error if @error
   raise 'Los módulos o la mesada cambiaron. Volvé a activar Ubicar bacha.' unless @item.valid? && @item.transformation.to_a==@anchor.to_a && Marea::Modulos.run_fingerprint(@sources)==@fingerprint
   Marea::Modulos.build_countertop(@model,@sources,@anchor,@candidate,@item);@model.select_tool(nil)
  rescue StandardError=>e;UI.messagebox(e.message)
  end
  def onCancel(_reason,_view);@model.select_tool(nil);end
  def deactivate(view);view.invalidate;end
 end
 def self.place_sink
  cancel_placement;model=Sketchup.active_model;selected=model.selection.to_a
  raise 'Seleccioná una mesada Marea completa, desbloqueada y fuera de grupos.' unless !model.active_path && selected.length==1 && selected[0].get_attribute(DICT,'countertop',false) && !selected[0].locked?
  check_countertop(selected[0],model)
  model.select_tool(SinkPlacementTool.new(selected[0],model))
 rescue StandardError=>e;UI.messagebox(e.message)
 end
end
