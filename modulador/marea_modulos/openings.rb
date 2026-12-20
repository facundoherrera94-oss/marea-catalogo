# encoding: UTF-8
module Marea
  module Modulos
    def self.motion_transform(motion,percentage)
      ratio=Float(percentage)/100
      if motion['kind']=='door'
        Geom::Transformation.rotation(Geom::Point3d.new(motion['pivot'].map(&:mm)),Geom::Vector3d.new(motion.fetch('axis',[0,0,1])),motion['angle']*Math::PI/180*ratio)
      else
        Geom::Transformation.translation(motion['vector'].map { |v| (v*ratio).mm })
      end
    end
    def self.apply_opening(item,model,data,id,percentage)
      raise 'Volvé al modelo original y seleccioná el módulo fuera de grupos.' unless model==Sketchup.active_model && !model.active_path && item.valid? && !item.locked?
      percentage=Float(percentage)
      raise 'Apertura inválida.' unless percentage.finite? && percentage.between?(0,100)
      current=Planner.plan(JSON.parse(item.definition.get_attribute(DICT,'parameters')))['parameters']
      raise 'La configuración cambió. Cerrá y volvé a abrir esta ventana.' unless current==data['parameters']
      groups=data['parts'].filter_map { |p| p['motion'] }.uniq { |m| m['id'] }
      raise 'Frente no encontrado.' unless id=='all' || groups.any? { |m| m['id']==id }
      model.start_operation('Marea · Abrir / cerrar frentes',true)
      begin
        item.make_unique if item.definition.instances.length>1
        states=JSON.parse(item.get_attribute(DICT,'open_states','{}'))
        id=='all' ? states['all']=percentage : states.delete('all')
        groups.each { |m| states[m['id']]=percentage if m['id']==id || (id=='all' && (m['kind']!='sliding' || percentage==0)) }
        groups.select { |m| m['kind']=='tray' }.each do |tray|
          if id==tray['id'] && percentage>0 && states[tray['parent']].to_f.zero?
            states[tray['parent']]=opening_percent
          end
          states[tray['id']]=0 if id=='all' || states[tray['parent']].to_f.zero?
        end
        matches=0
        children=item.definition.entities.grep(Sketchup::ComponentInstance)
        children.select { |q| JSON.parse(q.get_attribute(DICT,'part_data','{}'))['assembly'] }.each do |kit|
          kit.make_unique if kit.definition.instances.length>1
          kit.definition.delete_attribute(DICT,'hardware_key')
          children+=kit.definition.entities.grep(Sketchup::Group)
        end
        children.each do |child|
          next if child.get_attribute(DICT,'manual_nested',false)
          stored=child.get_attribute(DICT,'part_data',nil)
          next if stored && !JSON.parse(stored)['motion']
          label=child.get_attribute(DICT,'part_name',nil) || child.name.sub(/\A#{Regexp.escape(data['parameters']['name'])} — /,'')
          part=data['parts'].find { |p| p['name']==label && p['motion'] }
          next unless part
          motion=child.get_attribute(DICT,'motion',nil)
          motion=motion ? JSON.parse(motion) : part['motion']
          closed=child.get_attribute(DICT,'closed_transform',nil)
          unless closed
            closed=child.transformation.to_a
            child.set_attribute(DICT,'closed_transform',closed)
            child.set_attribute(DICT,'motion',JSON.generate(motion))
          end
          if motion['kind']=='piston'
            child.make_unique if child.definition.instances.length>1
            child.definition.delete_attribute(DICT,'hardware_key')
            child.definition.entities.clear!
            hardware_primitives(child.definition.entities,DoorHardware.piston_primitives(motion,states.fetch(motion['id'],0)),model)
            child.transformation=Geom::Transformation.new(closed)
            matches+=1
            next
          end
          child.transformation=motion_transform(motion,Cutlery.opening(motion,states))*Geom::Transformation.new(closed)
          matches+=1
        end
        raise 'No se encontraron frentes editables. Abrí Editar módulo y actualizalo para habilitar la apertura.' if matches==0
        item.set_attribute(DICT,'open_states',JSON.generate(states))
        model.commit_operation
        states
      rescue StandardError
        model.abort_operation;raise
      end
    end
    class FrontClickTool
      def activate
        Sketchup.status_text='Hacé clic en una puerta o cajón Marea para alternar su apertura. Esc para salir.'
      end
      def onCancel(reason,view)
        Sketchup.active_model.select_tool(nil)
      end
      def onLButtonDown(flags,x,y,view)
        model=Sketchup.active_model
        return if model.active_path
        pick=view.pick_helper
        pick.do_pick(x,y)
        path=pick.path_at(0) if pick.count>0
        return unless path && Modulos.placement_record(path.first)
        item=path.first
        child=path.drop(1).find { |e| e.get_attribute(DICT,'motion') }
        return unless child
        id=JSON.parse(child.get_attribute(DICT,'motion')).fetch('id')
        data=Planner.plan(JSON.parse(item.definition.get_attribute(DICT,'parameters')))
        states=JSON.parse(item.get_attribute(DICT,'open_states','{}'))
        Modulos.apply_opening(item,model,data,id,states.fetch(id,0).to_f>0 ? 0 : Modulos.opening_percent)
      rescue StandardError=>e
        UI.messagebox(e.message)
      end
    end
    def self.opening_percent
      Sketchup.read_default('Marea.Modulos','opening_percent',100).to_i.clamp(1,100)
    end
    def self.toggle_selected_fronts
      cancel_placement
      model=Sketchup.active_model
      item=model.selection.first
      raise 'Seleccioná un módulo completo.' unless model.selection.length==1 && placement_record(item)
      data=Planner.plan(JSON.parse(item.definition.get_attribute(DICT,'parameters')))
      motions=data['parts'].filter_map { |part| part['motion'] }.uniq { |m| m['id'] }
      raise 'Este módulo no tiene frentes móviles.' if motions.empty?
      states=JSON.parse(item.get_attribute(DICT,'open_states','{}'))
      active=motions.reject { |m| m['kind']=='sliding' }
      if active.empty?
        # Una hoja por vez para que las corredizas no se superpongan al moverse.
        motion=motions.find { |m| states[m['id']].to_f>0 } || motions.first
        apply_opening(item,model,data,motion['id'],states[motion['id']].to_f>0 ? 0 : opening_percent)
      else
        close=motions.any? { |m| states[m['id']].to_f>0 }
        apply_opening(item,model,data,'all',close ? 0 : opening_percent)
      end
    rescue StandardError=>e
      UI.messagebox(e.message)
    end
    def self.openings_dialog
      cancel_placement
      model=Sketchup.active_model;selection=model.selection.to_a;item=selection.first
      unless !model.active_path && selection.length==1 && placement_record(item) && !item.locked?
        UI.messagebox('Seleccioná un módulo Marea completo y desbloqueado.');return
      end
      data=Planner.plan(JSON.parse(item.definition.get_attribute(DICT,'parameters')))
      groups=data['parts'].filter_map { |p| p['motion'] }.uniq { |m| m['id'] }
      if groups.empty?;UI.messagebox('Este módulo no tiene puertas ni cajones para abrir.');return;end
      @openings_dialog.close if @openings_dialog
      dialog=UI::HtmlDialog.new(dialog_title:'Marea · Abrir / cerrar',preferences_key:'marea.openings',width:440,height:470,resizable:true,scrollable:true)
      @openings_dialog=dialog
      dialog.set_file(File.join(__dir__,'openings.html'))
      dialog.add_action_callback('ready') do |_ctx|
        states=JSON.parse(item.get_attribute(DICT,'open_states','{}'))
        dialog.execute_script("loadOpenings(#{JSON.generate(groups)},#{JSON.generate(states)},#{opening_percent})")
      end
      dialog.add_action_callback('percent') { |_ctx,value| Sketchup.write_default('Marea.Modulos','opening_percent',Integer(value).clamp(1,100)) }
      dialog.add_action_callback('apply') do |_ctx,json|
        begin
          request=JSON.parse(json);states=apply_opening(item,model,data,request['id'],request['value'])
          dialog.execute_script("openingResult(#{JSON.generate(states)},'')")
        rescue StandardError => e
          dialog.execute_script("openingResult(null,#{JSON.generate(e.message)})")
        end
      end
      dialog.set_on_closed { @openings_dialog=nil if @openings_dialog==dialog }
      dialog.show
    rescue StandardError => e
      UI.messagebox(e.message)
    end
  end
end
