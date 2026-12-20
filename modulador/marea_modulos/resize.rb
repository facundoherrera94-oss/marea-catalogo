# encoding: UTF-8
require_relative 'resize_math'
module Marea
  module Modulos
    def self.resize_selected
      cancel_placement
      model=Sketchup.active_model;items=model.selection.to_a;item=items.first
      unless !model.active_path && items.length==1 && placement_record(item) && !item.locked? && !item.hidden? && item.layer.visible?
        UI.messagebox('Seleccioná un módulo Marea visible y desbloqueado, sin escalar, reflejar ni inclinar. Salí de la edición de componentes.');return
      end
      @dialog.close if @dialog
      p=JSON.parse(item.definition.get_attribute(DICT,'parameters'))
      @resize_tool=ResizeTool.new(model,Planner.plan(p),item)
      model.select_tool(@resize_tool)
    rescue StandardError => e
      UI.messagebox('No se pudo iniciar Redimensionar: '+e.message)
    end
    class ResizeTool < PlacementTool
      def initialize(model,data,item)
        super
        @original=JSON.parse(JSON.generate(data['parameters']))
        @original_tr=item.transformation
        @original_definition=item.definition
        @dims=ResizeMath::KEYS.map { |key| Float(@original.fetch(key)) }
        @extra=@original['width_mode']=='finished' ? SideCover.extensions(@original) : [0,0]
        @dims[0]+=@extra.sum
        @ip=Sketchup::InputPoint.new;@ref_hit=false;@handle=nil;@candidate=nil;@error=nil;@numeric=false;@pressed=false
        @preview_tr=@original_tr;@preview_dims=@dims.dup
      end
      def activate
        status
        @model.active_view.invalidate
      end
      def status
        message=if @handle
          axis,sign=@handle
          fixed=[['derecho','izquierdo'],['trasero','delantero'],['superior','inferior']][axis][sign>0 ? 1 : 0]
          "#{ResizeMath::LABELS[axis]} · fijo: #{fixed}. " + (@error ? "NO VÁLIDO: #{@error} " : 'Señalá una cara, arista o vértice externo y hacé clic. ')
        else
          'Elegí un control o X: ancho / Y: profundidad / Z: alto. '
        end
        Sketchup.set_status_text(message+'Arrastrá o escribí medida total en mm · F: invertir extremo · Esc: cancelar. Regenera las piezas internas.',SB_PROMPT)
        Sketchup.set_status_text(@handle ? ResizeMath::LABELS[@handle[0]]+' total (mm)' : 'Medida total (mm)',SB_VCB_LABEL)
        Sketchup.set_status_text(@value ? @value.round(2).to_s : '',SB_VCB_VALUE)
      end
      def handles
        (0..2).flat_map do |axis|
          [-1,1].map do |sign|
            point=@dims.map { |n| n/2 };point[axis]=sign<0 ? 0 : @dims[axis];point[0]-=@extra.first
            [axis,sign,Geom::Point3d.new(point.map(&:mm)).transform(@original_tr)]
          end
        end
      end
      def pick_handle(x,y,view)
        handles.map do |axis,sign,point|
          screen=view.screen_coords(point)
          [Math.hypot(screen.x-x,screen.y-y),axis,sign]
        end.select { |distance,_,_| distance<=16 }.min_by(&:first)
      end
      def select_handle(axis,sign,x=nil,y=nil,view=@model.active_view)
        @handle=[axis,sign];@numeric=false;@error=nil;@start_parameter=nil
        @reference_value=@dims[axis]
        @axis_vector=[@original_tr.xaxis,@original_tr.yaxis,@original_tr.zaxis][axis]
        @axis_origin=handles.find { |a,s,_| a==axis && s==sign }[2]
        @start_parameter=cursor_parameter(x,y,view) if x && y
        preview(@dims[axis]);status;view.invalidate
      end
      def cursor_parameter(x,y,view)
        ray=view.pickray(x,y)
        ResizeMath.ray_parameter(@axis_origin.to_a.map(&:to_mm),@axis_vector.to_a,ray[0].to_a.map(&:to_mm),ray[1].to_a)
      end
      def preview(value)
        @value=value
        axis,sign=@handle
        @candidate=nil;@error=nil
        @preview_dims=@dims.dup;@preview_dims[axis]=[value,1.0].max
        shift=[0.0,0.0,0.0];shift[axis]=@dims[axis]-@preview_dims[axis] if sign<0
        @preview_tr=@original_tr*Geom::Transformation.translation(shift.map(&:mm))
        begin
          p,offset=ResizeMath.parameters(@original,axis,axis==0 ? value-@extra.sum : value,sign)
          data=Planner.plan(p)
          @candidate=data['parameters']
          @preview_tr=@original_tr*Geom::Transformation.translation(offset.map(&:mm))
          @points=data['parts'].flat_map { |part| lines(corners(part['pos'],part['size'])) }.map { |v| Geom::Point3d.new(v.map(&:mm)).transform(@preview_tr) }
        rescue StandardError => e
          @error=e.message;@points=[]
        end
        status
      end
      def onMouseMove(flags,x,y,view)
        return if @finished
        if @handle && !@numeric
          @ip.pick(view,x,y)
          @ref_hit=@ip.valid? && (@ip.face || @ip.edge || @ip.vertex || @ip.degrees_of_freedom<3) && !@ip.instance_path.to_a.include?(@item)
          if @ref_hit
            axis,sign=@handle
            local=@ip.position.transform(@original_tr.inverse).to_a[axis].to_mm
            local+=@extra.first if axis==0
            value=sign>0 ? local : @dims[axis]-local
            preview(value) if value!=@value
            view.tooltip="Hasta referencia: #{value.round(2)} mm"
          end
          parameter=cursor_parameter(x,y,view) unless @ref_hit
          if parameter
            @start_parameter=parameter if @start_parameter.nil?
            value=(@reference_value+@handle[1]*(parameter-@start_parameter)).round(1)
            preview(value) if value!=@value
          elsif !@ref_hit
            view.tooltip='Orbitá para ver este eje de costado o escribí la medida total en mm.'
          end
          @dragged=true if @pressed && @press_xy && Math.hypot(x-@press_xy[0],y-@press_xy[1])>4
        elsif !@handle
          hit=pick_handle(x,y,view)
          view.tooltip=hit ? ResizeMath::LABELS[hit[1]]+' · mover este extremo' : 'Elegí un control de color'
        end
        view.invalidate
      rescue StandardError => e
        fail_tool(e)
      end
      def onLButtonDown(flags,x,y,view)
        return if @finished
        if @handle
          onMouseMove(flags,x,y,view) unless @numeric
          return unless @numeric || @ref_hit || @dragged
          confirm(view)
        else
          hit=pick_handle(x,y,view);return unless hit
          select_handle(hit[1],hit[2],x,y,view)
          @pressed=true;@press_xy=[x,y];@dragged=false
        end
      end
      def onLButtonUp(flags,x,y,view)
        return if @finished
        dragged=@pressed && @dragged;@pressed=false
        if dragged
          onMouseMove(flags,x,y,view)
          confirm(view)
        end
      end
      def confirm(view)
        return unless @handle
        if @error || !@candidate
          UI.messagebox('No se puede aplicar esta medida: '+(@error || 'revisá la vista previa.'));return
        end
        raise 'El modelo o módulo cambió durante la vista previa. Volvé a seleccionar Redimensionar.' unless Sketchup.active_model==@model && !@model.active_path && @item.valid? && !@item.locked? && @item.definition==@original_definition && @item.transformation.to_a==@original_tr.to_a
        if (@value-@dims[@handle[0]]).abs<0.001
          cancel;return
        end
        if Modulos.generate(@candidate,@item,@model,@preview_tr)
          @finished=true;@model.select_tool(nil);view.invalidate
        end
      rescue StandardError => e
        fail_tool(e)
      end
      def onUserText(text,view)
        unless @handle
          UI.messagebox('Elegí primero un control, o X (ancho), Y (profundidad), Z (alto).');return
        end
        value=Float(text.to_s.strip.sub(/\s*mm\z/i,'').tr(',','.'))
        raise ArgumentError,'Medida inválida.' unless value.finite?
        @numeric=true;preview(value);view.invalidate
      rescue ArgumentError,TypeError
        UI.messagebox('Escribí la medida TOTAL en milímetros. Ejemplo: 1200 o 1200 mm.')
      end
      def onKeyDown(key,repeat,flags,view)
        return false if @finished || ![88,89,90,70].include?(key)
        return true if repeat>1
        if key==70
          if @handle
            axis,sign=@handle;value=@value;numeric=@numeric
            select_handle(axis,-sign,nil,nil,view)
            @numeric=numeric;@reference_value=value;preview(value)
          end
        else
          select_handle({88=>0,89=>1,90=>2}[key],1,nil,nil,view)
        end
        view.invalidate;true
      end
      def onKeyUp(*args);false;end
      def draw(view)
        return if @finished
        @ip.draw(view) if @ref_hit && @ip.valid? && @ip.display?
        view.line_stipple='';view.line_width=1
        if @handle
          view.drawing_color=Sketchup::Color.new(100,130,160)
          view.draw(GL_LINES,@points) unless @points.empty?
          view.line_width=3;view.drawing_color=@error ? Sketchup::Color.new(205,45,40) : Sketchup::Color.new(30,155,85)
          bounds=corners([0,0,0],@preview_dims).map { |p| Geom::Point3d.new(p.map(&:mm)).transform(@preview_tr) }
          view.draw(GL_LINES,lines(bounds))
          label=@error ? 'No válido: '+@error : ResizeMath::LABELS[@handle[0]]+': '+@value.round(2).to_s+' mm · clic para confirmar'
          view.draw_text([16,16],label)
        else
          colors=[[203,83,72],[59,155,103],[71,124,197]]
          handles.each do |axis,sign,point|
            view.draw_points([point],12,2,Sketchup::Color.new(*colors[axis]))
            screen=view.screen_coords(point)
            view.draw_text([screen.x+10,screen.y+6],ResizeMath::LABELS[axis]+(sign>0 ? ' +' : ' −'))
          end
        end
      end
      def getExtents
        bounds=@model.bounds
        corners([0,0,0],@preview_dims).each { |p| bounds.add(Geom::Point3d.new(p.map(&:mm)).transform(@preview_tr)) }
        bounds
      end
      def resume(view)
        @start_parameter=nil;@reference_value=@value if @handle;@pressed=false;status;view.invalidate
      end
      def fail_tool(error);cancel;UI.messagebox('No se pudo redimensionar: '+error.message);end
      def getMenu(menu,*args)
        (0..2).each do |axis|
          [-1,1].each do |sign|
            menu.add_item(ResizeMath::LABELS[axis]+(sign>0 ? ' · extremo positivo' : ' · extremo negativo')) { select_handle(axis,sign) }
          end
        end
        menu.add_item('Ingresar medida total…') do
          if @handle
            answer=UI.inputbox([ResizeMath::LABELS[@handle[0]]+' total (mm)'],[@value],'Marea · Redimensionar')
            onUserText(answer[0].to_s,@model.active_view) if answer
          end
        end
        menu.add_item('Confirmar vista previa') { confirm(@model.active_view) }
        menu.add_item('Cancelar') { cancel }
      end
    end
  end
end
