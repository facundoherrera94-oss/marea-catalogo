# encoding: UTF-8
module Marea
  module Modulos
    def self.cap_selected
      cancel_placement
      model=Sketchup.active_model;items=model.selection.to_a;item=items.first
      record=items.length==1 && !model.active_path && placement_record(item)
      raise 'Seleccioná un módulo Marea desbloqueado, sin escalar ni inclinar.' unless record && !item.locked?
      p=Planner::DEFAULTS.merge(record['parameters'])
      p['drawer_auto']=false unless record['parameters'].key?('drawer_auto')
      raise 'La tapa individual requiere un módulo recto sin corredizas Classic. Para el conjunto usá Mesada.' unless p['module_type']=='cabinet' && p['corner_type']=='none' && p['front_system']!='euro_classic'
      values=UI.inputbox(['Espesor tapa (mm)','Material tapa','Vuelo frontal y laterales (mm)'],[p['cap_thickness'],p['cap_material'],p['cap_overhang']],"Tapa sobre fajas · alto total #{p['height']} mm sin cambios")
      return unless values
      p.merge!('cap_enabled'=>true,'top_mode'=>'rails','cap_thickness'=>Float(values[0]),'cap_material'=>values[1].to_s,'cap_overhang'=>Float(values[2]))
      generate(p,item,model)
    rescue StandardError=>e
      UI.messagebox(e.message)
    end
    def self.install_toolbar(menu)
      @toolbar=UI::Toolbar.new('Marea · Módulos')
      items=[
        ['Nuevo módulo…','new','Crear un mueble con medidas, distribución y vista previa.',lambda { open_dialog }],
        ['Completar espacio…','infill','Marcar un vano y agregar puertas, cajones o divisiones.',lambda { start_infill }],
        ['Editar módulo seleccionado…','edit','Seleccioná un módulo Marea para modificar su configuración.',lambda { open_dialog(true) }],
        ['Catálogo de muebles…','templates','Seleccionar un diseño y colocarlo directamente en el modelo.',lambda { open_catalog }],
        ['Imán · Señalar y colocar…','placement','Elegir un punto del mueble y hacerlo coincidir con una referencia del modelo.',lambda { move_selected }],
        ['Tapa individual…','cap','Agregar o editar tapa sobre fajas: conserva el alto total y fija desde abajo.',lambda { cap_selected }],
        ['Redimensionar módulo…','resize','Cambiar ancho, alto o profundidad manteniendo espesores y configuraciones.',lambda { resize_selected }],
        ['Abrir / cerrar frentes…','openings','Alternar los frentes del módulo con el porcentaje configurado.',lambda { toggle_selected_fronts }],
        ['Generar / actualizar piezas corridas…','runs','Unir golas y zócalos de una fila de módulos seleccionados.',lambda { generate_shared_runs }],
        ['Mesada de conjunto…','countertop','Seleccionar módulos para agregar mesada, alzada y zócalos; seleccionar mesada para editar.',lambda { countertop_dialog }],
        ['Ubicar / mover bacha…','sink','Seleccionar una mesada: ubicar bacha con un clic y actualizar el calado.',lambda { place_sink }],
        ['Organizar etiquetas Marea','tags','Agrupar etiquetas de Marea en carpetas de placas, frentes, herrajes, mesadas y tornillería.',lambda { organize_tags }],
        ['Materiales en conjunto…','materials','Cambiar materiales de módulos seleccionados con revisión previa y un único Deshacer.',lambda { batch_materials_dialog }],
        ['Revisión del proyecto…','review','Comprobar módulos y conjuntos seleccionados, localizar errores y revisar avisos antes del taller.',lambda { project_review_dialog }],
        ['Planos y referencias…','drawings','Exportar vistas acotadas, fichas de piezas y listado de módulos seleccionados.',lambda { export_drawings }],
        ['Despiece para taller…','cutlist','Exportar placas, cantos, calados y accesorios de los módulos seleccionados.',lambda { export_workshop }],
        ['Mostrar todo','all','Mostrar todas las etiquetas de Marea en el modelo.',lambda { visibility('all') }],
        ['Mostrar placas','panels','Mostrar las placas y ocultar las etiquetas de herrajes Marea.',lambda { visibility('panels') }],
        ['Mostrar herrajes','hardware','Mostrar los herrajes y ocultar las etiquetas de placas Marea.',lambda { visibility('hardware') }],
        ['Guía y límites de esta versión','help','Abrir la guía de Marea Módulos.',lambda { help }]
      ]
      @commands=items.each_with_index.map do |(label,icon,description,action),i|
        if %w[all help].include?(icon)
          @toolbar.add_separator
          menu.add_separator
        end
        command=UI::Command.new(label,&action)
        command.tooltip=label.delete('…')
        command.status_bar_text=description
        command.small_icon=File.join(__dir__,'icons',"#{icon}.svg")
        command.large_icon=File.join(__dir__,'icons',"#{icon}.svg")
        if %w[new templates infill].include?(icon)
          command.set_validation_proc { Sketchup.active_model.active_path ? MF_GRAYED : MF_ENABLED }
        elsif %w[runs cutlist review materials drawings].include?(icon)
          command.set_validation_proc { Sketchup.active_model.active_path ? MF_GRAYED : MF_ENABLED }
        elsif %w[edit placement resize openings cap].include?(icon)
          command.set_validation_proc do
            model=Sketchup.active_model
            selected=model.selection.to_a
            item=selected.first
            valid=!model.active_path && selected.length==1 && item.is_a?(Sketchup::ComponentInstance) && item.get_attribute(DICT,'module',false) && !item.locked?
            valid=valid && !item.hidden? && item.layer.visible? && !placement_record(item).nil? if %w[placement resize openings cap].include?(icon)
            valid ? MF_ENABLED : MF_GRAYED
          end
        end
        @toolbar.add_item(command)
        menu.add_item(command)
        command
      end
      menu.add_separator
      menu.add_item('Abrir o cerrar haciendo clic en cada frente') { cancel_placement; Sketchup.active_model.select_tool(FrontClickTool.new) }
      menu.add_item('Apertura por frente y porcentaje…') { openings_dialog }
      menu.add_item('Cotas automáticas · mostrar / quitar') { toggle_dimensions }
      menu.add_item('Puerta o ventana en pared…') { wall_opening }
      menu.add_item('Mostrar barra de herramientas Marea') { @toolbar.show }
      @toolbar.get_last_state==TB_NEVER_SHOWN ? @toolbar.show : @toolbar.restore
    end
  end
end
