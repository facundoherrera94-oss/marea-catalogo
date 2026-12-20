# encoding: UTF-8
require_relative 'placement_math'
require_relative 'wall_snap'
module Marea
  module Modulos
    def self.placement_record(item)
      return nil unless item.is_a?(Sketchup::ComponentInstance) && item.valid? && item.get_attribute(DICT,'module',false)
      tr=item.transformation
      # Un módulo vertical puede girar alrededor de Z, pero no estar escalado,
      # reflejado o inclinado: sus medidas nominales dejarían de ser aplicables.
      return nil unless [tr.xaxis,tr.yaxis,tr.zaxis].all? { |v| (v.length-1).abs<0.0001 } &&
        tr.xaxis.cross(tr.yaxis).dot(tr.zaxis)>0.9999 && tr.zaxis.dot(Geom::Vector3d.new(0,0,1))>0.9999
      p=JSON.parse(item.definition.get_attribute(DICT,'parameters','{}'))
      dims=%w[width depth height].map { |k| Float(p.fetch(k)) }
      return nil unless dims.all? { |v| v.finite? && v>0 }
      {'origin'=>tr.origin.to_a.map(&:to_mm),'angle'=>Math.atan2(tr.xaxis.y,tr.xaxis.x),
        'width'=>dims[0],'depth'=>dims[1],'height'=>dims[2],'entity'=>item,'parameters'=>p}
    rescue StandardError
      nil
    end
    def self.cancel_placement
      @reference_tool.cancel if @reference_tool && !@reference_tool.finished?
      @dock_tool.cancel if @dock_tool && !@dock_tool.finished?
      @infill_tool.cancel if @infill_tool && !@infill_tool.finished?
      @placement_tool.cancel if @placement_tool && !@placement_tool.finished?
      @resize_tool.cancel if @resize_tool && !@resize_tool.finished?
    end
    def self.move_selected
      cancel_placement
      model=Sketchup.active_model
      selected=model.selection.to_a
      item=selected.first
      unless !model.active_path && selected.length==1 && placement_record(item) && !item.locked? && !item.hidden? && item.layer.visible?
        UI.messagebox('Seleccioná un único módulo Marea visible, desbloqueado y sin escalar, reflejar ni inclinar. Salí de la edición de componentes.');return
      end
      start_reference(placement_record(item)['parameters'],item,model)
    rescue StandardError => e
      UI.messagebox(e.message)
    end
    def self.begin_placement(parameters,item=nil,model=Sketchup.active_model)
      cancel_placement
      raise 'Volvé al archivo donde abriste el generador.' unless Sketchup.active_model==model
      raise 'Salí de la edición de componentes para ubicar el módulo.' if model.active_path
      data=Planner.plan(JSON.parse(JSON.generate(parameters)))
      @placement_tool=PlacementTool.new(model,data,item)
      model.select_tool(@placement_tool)
      true
    end
    class PlacementTool
      EDGES=[[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]].freeze
      def initialize(model,data,item=nil)
        @model=model;@data=data;@item=item;@finished=false;@magnet=true;@turns=0;@shift=false;@walls=false
        record=item ? Modulos.placement_record(item) : nil
        raise 'El módulo no admite esta colocación.' if item && !record
        @angle=record ? record['angle'] : 0.0
        @elevation=record ? record['origin'][2] : 0.0
        p=data['parameters'];@moving={'width'=>Float(p['width']),'depth'=>Float(p['depth']),'height'=>Float(p['height']),'parameters'=>p}
        @wire=data['parts'].flat_map { |part| lines(corners(part['pos'],part['size'])) }
      end
      def finished?;@finished;end
      def corners(pos,size)
        x,y,z=pos;w,d,h=size
        [[x,y,z],[x+w,y,z],[x+w,y+d,z],[x,y+d,z],[x,y,z+h],[x+w,y,z+h],[x+w,y+d,z+h],[x,y+d,z+h]]
      end
      def lines(points);EDGES.flat_map { |a,b| [points[a],points[b]] };end
      def transformation(pose)
        Geom::Transformation.translation(pose['origin'].map(&:mm))*Geom::Transformation.rotation(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),pose['angle'])
      end
      def world(points,pose)
        tr=transformation(pose)
        points.map { |p| Geom::Point3d.new(p.map(&:mm)).transform(tr) }
      end
      def bounds_points(pose)
        world(corners([0,0,0],[pose['width'],pose['depth'],pose['height']]),pose)
      end
      def refresh_targets
        @targets=@model.entities.grep(Sketchup::ComponentInstance).filter_map do |entity|
          next if entity==@item || entity.hidden? || !entity.layer.visible?
          Modulos.placement_record(entity)
        end
      end
      def activate
        refresh_targets
        Sketchup.set_status_text('Altura (mm)',SB_VCB_LABEL)
        Sketchup.set_status_text(@elevation.round(2).to_s,SB_VCB_VALUE)
        instructions
      end
      def instructions
        extra=@pose && (@pose['target'] || @pose['wall']) ? "IMÁN: #{@pose['label']}. " : (@overlap ? 'Superposición de volúmenes; clic acepta la posición libre. ' : '')
        Sketchup.set_status_text(extra+'Clic: colocar · R: girar 90° · M: imán '+(@magnet ? 'activado' : 'desactivado')+' · W: paredes '+(@walls ? 'activadas' : 'desactivadas')+' · Shift: libre · Altura en mm · Esc: cancelar',SB_PROMPT)
      end
      def onMouseMove(flags,x,y,view)
        return if @finished
        @last=[flags,x,y];@view=view
        ray=view.pickray(x,y)
        wall=nil
        if @walls && @magnet && !@shift && (flags & CONSTRAIN_MODIFIER_MASK)==0
          wall=WallSnap.pick(@model,ray,@moving,@data['parts'],@elevation,@turns,@item)
          wall=nil if wall && @targets.any? { |other| PlacementMath.overlap?(wall,other) }
        end
        point=Geom.intersect_line_plane(ray,[Geom::Point3d.new(0,0,@elevation.mm),Geom::Vector3d.new(0,0,1)])
        point=nil if point && point.to_a.zip(ray[0].to_a,ray[1].to_a).sum { |p,o,d| (p-o)*d }<0
        unless point || wall
          @pose=nil;Sketchup.set_status_text('Usá una vista en perspectiva o superior para colocar sobre el plano de altura.',SB_PROMPT);view.invalidate;return
        end
        raw=point ? point.to_a.map(&:to_mm) : wall['origin']
        tolerance=point ? [[view.pixels_to_model(18,point).to_mm,20.0].max,150.0].min : 20
        target=nil
        if !wall && @magnet && !@shift && (flags & CONSTRAIN_MODIFIER_MASK)==0
          target=PlacementMath.snap(raw,@moving,@targets,tolerance,@turns)
        end
        @pose=wall || target || @moving.merge('origin'=>raw,'angle'=>@angle+@turns*Math::PI/2)
        @overlap=@targets.any? { |other| PlacementMath.overlap?(@pose,other) }
        @points=world(@wire,@pose);@bounds=bounds_points(@pose)
        Sketchup.set_status_text(@pose['origin'][2].round(2).to_s,SB_VCB_VALUE)
        instructions;view.invalidate
      rescue StandardError => e
        fail_tool(e)
      end
      def update_view
        onMouseMove(*@last,@view) if @last && @view && !@finished
      end
      def onKeyDown(key,repeat,flags,view)
        return false if @finished
        if key==CONSTRAIN_MODIFIER_KEY
          @shift=true;update_view;return false
        end
        return false unless [82,77,87].include?(key)
        return true if repeat>1
        case key;when 82;@turns=(@turns+1)%4;when 77;@magnet=!@magnet;when 87;@walls=!@walls;end
        update_view;instructions;true
      end
      def onKeyUp(key,repeat,flags,view)
        if key==CONSTRAIN_MODIFIER_KEY
          @shift=false;@last[0]=flags & ~CONSTRAIN_MODIFIER_MASK if @last;update_view
        end
        false
      end
      def enableVCB?;true;end
      def onUserText(text,view)
        raw=text.to_s.strip.sub(/\s*mm\z/i,'').tr(',','.')
        value=Float(raw)
        raise 'Escribí una altura en mm entre -1000000 y 1000000.' unless value.finite? && value.abs<=1_000_000
        @elevation=value;Sketchup.set_status_text(value.round(2).to_s,SB_VCB_VALUE);update_view
      rescue StandardError
        UI.messagebox('Ingresá la altura de la base en milímetros. Ejemplo: 900 o 900 mm.')
      end
      def onLButtonDown(flags,x,y,view)
        return if @finished
        onMouseMove(flags,x,y,view)
        return unless @pose && !@finished
        raise 'Volvé al modelo original y salí de la edición de componentes.' unless Sketchup.active_model==@model && !@model.active_path
        tr=transformation(@pose)
        if @item
          raise 'El módulo ya no está disponible o está bloqueado.' unless @item.valid? && !@item.locked?
          @model.start_operation('Marea · Ubicar módulo',true)
          begin
            @item.transformation=tr
            @model.selection.clear;@model.selection.add(@item)
            @model.commit_operation
          rescue StandardError
            @model.abort_operation;raise
          end
        else
          Modulos.generate(@data['parameters'],nil,@model,tr)
        end
        @finished=true;@model.select_tool(nil);view.invalidate
      rescue StandardError => e
        fail_tool(e)
      end
      def draw(view)
        return unless @pose && !@finished
        view.line_width=1;view.line_stipple=''
        view.drawing_color=Sketchup::Color.new(105,125,155)
        view.draw(GL_LINES,@points) unless @points.empty?
        view.line_width=3
        view.drawing_color=(@pose['target'] || @pose['wall']) ? Sketchup::Color.new(30,160,85) : (@overlap ? Sketchup::Color.new(210,125,25) : Sketchup::Color.new(50,110,195))
        view.draw(GL_LINES,EDGES.flat_map { |a,b| [@bounds[a],@bounds[b]] })
        if @pose['target']
          points=bounds_points(@pose['target']);view.line_width=2;view.line_stipple='-'
          view.draw(GL_LINES,EDGES.flat_map { |a,b| [points[a],points[b]] });view.line_stipple=''
        end
        view.draw_text([16,16],(@pose['target'] || @pose['wall']) ? 'Imán: '+@pose['label'] : 'Colocación libre · base '+@elevation.round(1).to_s+' mm')
      end
      def getExtents
        bounds=@model.bounds
        @bounds.each { |p| bounds.add(p) } if @bounds
        bounds
      end
      def resume(view);refresh_targets;update_view;instructions;view.invalidate;end
      def suspend(view);view.invalidate;end
      def deactivate(view)
        @finished=true;Sketchup.set_status_text('',SB_PROMPT);Sketchup.set_status_text('',SB_VCB_LABEL);Sketchup.set_status_text('',SB_VCB_VALUE);view.invalidate
      end
      def cancel
        return if @finished
        @finished=true;@model.select_tool(nil)
      end
      def onCancel(reason,view);cancel;view.invalidate;end
      def fail_tool(error);cancel;UI.messagebox('No se pudo ubicar el módulo: '+error.message);end
      def getMenu(menu,*args)
        menu.add_item(@walls ? 'Desactivar imán a paredes' : 'Activar imán a paredes/componentes') { @walls=!@walls;update_view;instructions }
        menu.add_item(@magnet ? 'Desactivar imán' : 'Activar imán') { @magnet=!@magnet;update_view;instructions }
        menu.add_item('Girar 90°') { @turns=(@turns+1)%4;update_view }
        menu.add_item('Cambiar altura de base…') do
          values=UI.inputbox(['Altura de base (mm)'],[@elevation],'Marea · Altura')
          onUserText(values[0].to_s,@model.active_view) if values
        end
        menu.add_separator;menu.add_item('Cancelar colocación') { cancel }
      end
    end
  end
end
