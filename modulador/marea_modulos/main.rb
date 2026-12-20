# encoding: UTF-8
require 'sketchup.rb'
require 'json'
require_relative 'planner'
require_relative 'toolbar'
require_relative 'templates_dialog'
require_relative 'profiles'
require_relative 'placement'
require_relative 'resize'
require_relative 'openings'
require_relative 'infill_tool'
require_relative 'hardware_geometry'
require_relative 'dock_tool'
require_relative 'shared_runs_ui'
require_relative 'workshop_ui'
require_relative 'organization'
require_relative 'countertop_ui'
require_relative 'wizard'
require_relative 'project_review_ui'
require_relative 'batch_materials'
require_relative 'module_identity'
require_relative 'manual_parts'
require_relative 'furniture_sets'
require_relative 'quote_bridge'
require_relative 'quote_description'
require_relative 'manual_copies'
require_relative 'drawings_ui'
require_relative 'reference_tools'
require_relative 'room_tools'
require_relative 'portable_wardrobe_ui'
require_relative 'catalog'
module Marea
  module Modulos
    DICT='marea_modulos'.freeze
    OCL='ladb_opencutlist'.freeze
    TAGS=['Tapas','Mesadas','Alzadas de mesada','Bachas','Kits corredizos','Tornillería','Escuadras de colgado','Gola de melamina','Pistones','Divisiones de vano','Manijas','Perfiles de agarre','Separadores de espacios','Bauleras','Estructura','Fondos','Estantes','Puertas','Frentes de cajones','Cajas de cajones','Fondos de cajones','Fajas','Zócalos','Patas','Herrajes','Puertas corredizas','Perfiles Classic','Herrajes Classic','Barrales','Soportes barral'].freeze
    def self.material(model, label, type, p)
      prefix=type==2 ? 'Placa' : type==4 ? 'Canto' : 'Accesorio'
      key="Marea | #{prefix} | #{label}"
      existing=model.materials[key]
      if existing
        if type==2
          thick=[p['thickness'],p['back'],p['drawer_bottom'],p['cap_enabled'] ? p['cap_thickness'] : nil].compact.map { |v| Float(v) }.select { |v| v>0 }.map { |v| "#{v}mm" }
          existing.set_attribute(OCL,'std_thicknesses',(existing.get_attribute(OCL,'std_thicknesses','').split(';')+thick).uniq.join(';'))
        end
        return existing
      end
      m=model.materials.add(key)
      m.color=type==4 ? Sketchup::Color.new(220,110,30) : type==5 ? Sketchup::Color.new(130,140,145) : label.downcase.include?('blanco') ? Sketchup::Color.new(242,240,235) : Sketchup::Color.new(174,139,99)
      m.color=Sketchup::Color.new(40,40,40) if type==5 && (label.include?('Negro') || label.match?(/Euro S[LC]ON /))
      m.set_attribute(OCL,'type',type)
      if type==2
        m.set_attribute(OCL,'std_sizes','2600mm x 1830mm')
        m.set_attribute(OCL,'std_thicknesses',"#{p['thickness']}mm;#{p['back']}mm;#{p['drawer_bottom']}mm".split(';').reject { |s| s=='0mm' }.uniq.join(';'))
        m.set_attribute(OCL,'grained',false)
      elsif type==4
        m.set_attribute(OCL,'thickness',"#{p['edge_thickness']}mm")
        m.set_attribute(OCL,'std_widths','35mm')
        m.set_attribute(OCL,'edge_decremented',p['edge_reduce']==true)
      end
      m
    end
    def self.raw_box(model, entities, part, p, band, index, hardware_cache)
      if part['role']=='hardware' && hardware_cache[part['name']]
        definition=hardware_cache[part['name']]
        angle=part.fetch('rotation_z',0)
        tr=Geom::Transformation.translation(part['pos'].map(&:mm))*Geom::Transformation.rotation(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),angle)
        cached=entities.add_instance(definition,tr)
        cached.name=part['name']
        cached.layer=part_layer(model,part['tag'])
        cached.material=material(model,part['name'],5,p)
        return cached
      end
      definition=model.definitions.add("#{p['name']} — #{part['name']}")
      size=part['size']; pos=part['pos']
      # Permutaciones cíclicas mantienen un sistema de ejes de mano derecha.
      thin=part.fetch('thickness_axis') { size.each_with_index.min[1] }
      axes=case thin; when 0 then [1,2,0]; when 1 then [2,0,1]; else [0,1,2]; end
      axes=[0,1,2] if part['role']=='hardware'
      a,b,c=axes.map { |k| size[k].mm }
      if part['footprint']
        face=definition.entities.add_face(part['footprint'].map { |x,y| [x.mm,y.mm,0] })
        raise 'No se pudo dibujar el contorno del esquinero.' unless face
        face.reverse! if face.normal.z<0
        if part['holes'] && !part['holes'].empty?
          part['holes'].each do |hole|
            cut=definition.entities.add_face(hole.map { |x,y| [x.mm,y.mm,0] })
            raise 'No se pudo crear el calado de la mesada.' unless cut
            cut.erase!
          end
          face=definition.entities.grep(Sketchup::Face).max_by(&:area)
          raise 'El calado eliminó toda la mesada.' unless face
          face.reverse! if face.normal.z<0
        end
        face.pushpull(c)
      elsif part['outline']
        # Contorno YZ con calados, extruido en X; conserva ejes de placa para OCL.
        points=part['outline'].map { |y,z| raw=[0,y,z]; axes.map { |k| raw[k].mm } }
        face=definition.entities.add_face(points)
        raise 'No se pudo dibujar el lateral calado.' unless face
        face.reverse! if face.normal.z<0
        face.pushpull(c)
      elsif part['primitives']
        hardware_primitives(definition.entities,part['primitives'],model)
      elsif part['shape']=='oval'
        # Sección exterior oval 14 x 31; sólido esquemático, sin pared calibrada.
        points=32.times.map do |j|
          angle=2*Math::PI*j/32
          [0,b/2+b/2*Math.cos(angle),c/2+c/2*Math.sin(angle)]
        end
        face=definition.entities.add_face(points)
        face.reverse! if face.normal.x < 0
        face.pushpull(a)
      elsif part['segments']
        part['segments'].each do |origin, dimensions|
          x,y,z=origin.map(&:mm); sx,sy,sz=dimensions.map(&:mm)
          face=definition.entities.add_face([x,y,z],[x+sx,y,z],[x+sx,y+sy,z],[x,y+sy,z])
          face.reverse! if face.normal.z < 0
          face.pushpull(sz)
        end
      else
        face=definition.entities.add_face([0,0,0],[a,0,0],[a,b,0],[0,b,0])
        face.reverse! if face.normal.z < 0
        face.pushpull(c)
      end
      definition.entities.each { |entity| entity.layer=model.layers[0] if entity.respond_to?(:layer=) }
      angle=part.fetch('rotation_z',0);co=Math.cos(angle);si=Math.sin(angle)
      basis=[[co,si,0],[-si,co,0],[0,0,1]]
      vectors=axes.map { |k| Geom::Vector3d.new(basis[k]) }
      transform=Geom::Transformation.axes(Geom::Point3d.new(pos.map(&:mm)),*vectors)
      instance=entities.add_instance(definition,transform)
      instance.name="#{p['name']} — #{part['name']}"
      instance.layer=part_layer(model,part['tag'])
      instance.material=material(model,part['role']=='hardware' ? part['name'] : part['material'],part['role']=='hardware' ? 5 : 2,part['role']=='panel' ? p.merge('thickness'=>size[thin]) : p)
      definition.set_attribute(OCL,'tags',[part['tag'],p['name']])
      definition.description=part.fetch('machining_note','')
      definition.set_attribute(DICT,'part',true)
      definition.set_attribute(DICT,'role',part['role'])
      definition.set_attribute(DICT,'nominal_mm',size)
      definition.set_attribute(DICT,'machining_note',part['machining_note']) if part['machining_note']
      definition.set_attribute(DICT,'edge_faces',part['edges'].join(','))
      definition.set_attribute(DICT,'reference',"#{p['name']}-#{index+1}")
      if p['bands'] && band && part['role']=='panel'
        definition.entities.grep(Sketchup::Face).each do |f|
          n=f.normal.to_a
          local=n.each_with_index.max_by { |value,_| value.abs }[1]
          world=axes[local]
          code="#{%w[x y z][world]}#{n[local]>0 ? '+' : '-'}"
          if part['edges'].include?(code)
            f.material=band
            f.back_material=band
          end
        end
      end
      hardware_cache[part['name']]=definition if part['role']=='hardware'
      instance
    end
    def self.generate(input, target, original_model, placement_transform=nil, batch: false)
      model=Sketchup.active_model
      raise 'Volvé al archivo donde abriste el generador.' unless model==original_model
      raise 'Salí de la edición de grupos/componentes antes de generar.' if model.active_path
      data=Manufacturing.ensure_valid!(Planner.plan(input)); p=data['parameters']
      if target
        raise 'El módulo seleccionado ya no existe.' unless target.valid?
        raise 'Desbloqueá el módulo antes de editarlo.' if target.locked?
        tr=target.transformation
        raise 'Este módulo está escalado o reflejado. Usá una copia sin escalar y cambiá las medidas desde el plugin.' unless [tr.xaxis,tr.yaxis,tr.zaxis].all? { |v| (v.length-1).abs<0.0001 } && tr.xaxis.cross(tr.yaxis).dot(tr.zaxis)>0.9999
        unless batch
          answer=UI.messagebox('Se regenerarán las piezas internas del módulo. Las ediciones manuales dentro del módulo se perderán. Podés deshacer con Ctrl+Z. ¿Continuar?',MB_YESNO)
          return false unless answer==IDYES
        end
      end
      model.start_operation('Marea · Generar módulo',true) unless batch
      begin
        if target && ManualParts.dimensions_changed?(target,p) && (!ManualParts.nested(target).empty? || !ManualParts.links(target).empty?)
          raise 'Revisá la pieza manual antes de cambiar las medidas del casco.' unless UI.messagebox('Cambian las medidas del casco. La pieza manual conserva su tamaño y posición local. ¿Confirmás conservarla para revisar su encastre?',MB_YESNO)==IDYES
        end
        band_label="PVC #{p['edge_thickness']} mm · #{p['edge_reduce'] ? 'con descuento' : 'sin descuento'}"
        band=p['bands'] ? material(model,band_label,4,p) : nil
        container=model.definitions.add("Marea #{p['name']}")
        hardware_cache={}
        Production.assembly_parts(data).each_with_index do |part,i|
          child=box(model,container.entities,part,p,band,i,hardware_cache)
          child.set_attribute(DICT,'part_name',part['name'])
          child.set_attribute(DICT,'part_data',JSON.generate(part))
          if part['motion']
            child.set_attribute(DICT,'motion',JSON.generate(part['motion']))
            child.set_attribute(DICT,'closed_transform',child.transformation.to_a)
          end
        end
        add_module_dimensions(container.entities,p) if target && target.get_attribute(DICT,'dimensions',false)
        container.set_attribute(DICT,'parameters',JSON.generate(p))
        if target
          ManualParts.carry(target,container,p)
          target.definition=container
          target.transformation=placement_transform if placement_transform
          item=target
        else
          item=model.entities.add_instance(container,placement_transform || Geom::Transformation.new)
          item.layer=model.layers[0]
        end
        category={'kitchen'=>'Cocina','wardrobe'=>'Placard','free'=>'Libre'}[p['category']] || 'Libre'
        category+=' · Zócalo' if p['module_type']=='plinth'
        code=ModuleIdentity.assign(model,item)
        if !target || ModuleIdentity.number(p['name'])>0
          p['name']=code
          container.set_attribute(DICT,'parameters',JSON.generate(p))
        end
        item.name=ModuleIdentity.label(item,p)
        part_counts=Hash.new(0)
        container.entities.grep(Sketchup::ComponentInstance).each do |child|
          part=JSON.parse(child.get_attribute(DICT,'part_data','{}'))
          next if child.get_attribute(DICT,'manual_nested',false)
          prefix=part['role']=='panel' ? 'P' : 'H';part_counts[prefix]+=1
          reference="#{item.get_attribute(DICT,'module_code')}-#{prefix}#{part_counts[prefix].to_s.rjust(2,'0')}"
          child.set_attribute(DICT,'reference',reference)
          if part['role']=='panel'
            child.name=''
            child.definition.set_attribute(DICT,'reference',reference)
          end
        end
        item.set_attribute(DICT,'module',true)
        item.set_attribute(DICT,'category',p['category'])
        item.set_attribute(DICT,'module_type',p['module_type'])
        item.set_attribute(DICT,'open_states','{}')
        model.set_attribute(DICT,'last_parameters',JSON.generate(p))
        model.selection.clear
        model.selection.add(item)
        TAGS.each { |tag| layer=model.layers["Marea · #{tag}"]; if layer;layer.visible=true;layer.folder.visible=true if layer.respond_to?(:folder) && layer.folder;end } unless batch
        model.commit_operation unless batch
        model.active_view.zoom(item) unless target || placement_transform
        true
      rescue StandardError
        model.abort_operation unless batch
        raise
      end
    end
    def self.open_dialog(edit=false,templates=false)
      cancel_placement
      model=Sketchup.active_model
      if model.active_path
        UI.messagebox('Salí de la edición del componente antes de abrir Marea.'); return
      end
      target=nil
      if edit
        selected=model.selection.to_a
        target=selected.first
        unless selected.length==1 && target.is_a?(Sketchup::ComponentInstance) && target.get_attribute(DICT,'module',false)
          UI.messagebox('Seleccioná un solo módulo creado con Marea.'); return
        end
      end
      @dialog.close if @dialog
      params=JSON.parse(JSON.generate(Planner::DEFAULTS))
      begin
        unless target
          initial=Profiles.new.initial;params.merge!(initial)
          params['drawer_auto']=false if initial.key?('drawer_depth') && !initial.key?('drawer_auto')
        end
      rescue StandardError => e
        UI.messagebox("No se pudo cargar el perfil inicial: #{e.message}")
      end
      if target
        saved=JSON.parse(target.definition.get_attribute(DICT,'parameters'))
        return PortableWardrobe.edit_front(model,target,saved) if saved['module_type']=='wardrobe_front'
        params.merge!(saved)
        params['drawer_auto']=false unless saved.key?('drawer_auto')
      end
      if params['module_type']=='infill'
        show_infill_dialog(params,target.transformation,target,model)
        return
      end
      dialog=UI::HtmlDialog.new(dialog_title:'Marea · Módulos 0.51.1',preferences_key:'marea.modulos.preview.v08',width:1100,height:820,resizable:true,scrollable:true)
      @dialog=dialog
      dialog.set_file(File.join(__dir__,'panel.html'))
      store=bind_templates(dialog,edit)
      profiles=bind_profiles(dialog,edit)
      dialog.add_action_callback('open_catalog') { |_ctx| open_catalog(dialog) }
      dialog.add_action_callback('ready') do |_ctx|
        number=target && target.get_attribute(DICT,'module_code')
        number=ModuleIdentity.next_code(model) if number.to_s.empty?
        dialog.execute_script("window.moduleNumber=#{JSON.generate(number)};document.getElementById('name').readOnly=true;")
        dialog.execute_script("loadForm(#{JSON.generate(params)},#{edit})")
        if target
          code=target.get_attribute(DICT,'module_code','Sin número · se asignará al actualizar')
          dialog.execute_script("document.getElementById('mode').textContent=#{JSON.generate(code+' · Editar módulo · navegación libre')}")
        end
        template_list(dialog,store)
        profile_list(dialog,profiles)
        dialog.execute_script('MareaTemplates.focus()') if templates
      end
      dialog.add_action_callback('wizard_validate') do |_ctx,json|
        id=nil
        begin
          request=JSON.parse(json);id=request['id']
          result=Wizard.validate(request.fetch('step'),request.fetch('parameters'))
          dialog.execute_script("MareaWizard.receive(#{JSON.generate(result.merge('id'=>id))})")
        rescue StandardError=>e
          dialog.execute_script("MareaWizard.receive(#{JSON.generate({'id'=>id,'ok'=>false,'error'=>e.message})})")
        end
      end
      # Solo calcula datos: la vista previa no escribe geometría ni materiales.
      dialog.add_action_callback('preview_model') do |_ctx,json|
        request_id=nil
        begin
          request=JSON.parse(json); request_id=request['id']
          data=Planner.plan(request.fetch('parameters'))
          payload={'id'=>request_id,'parts'=>data['parts'],'width'=>data['parameters']['width'],
            'height'=>data['parameters']['height'],'depth'=>data['parameters']['depth'],
            'bands'=>data['parameters']['bands'],'regions'=>data.fetch('regions',[]),'dimensions'=>data.fetch('dimensions',[]),'manufacturing'=>data.fetch('manufacturing',[]),'front_measures'=>data.fetch('front_measures',[]),'corner_plan'=>data['corner_plan'],'drawer_lengths'=>data['drawer_lengths']}
          dialog.execute_script("MareaPreview.receive(#{JSON.generate(payload)})")
        rescue StandardError => e
          dialog.execute_script("MareaPreview.receive(#{JSON.generate({'id'=>request_id,'error'=>e.message})})")
        end
      end
      dialog.add_action_callback('describe_draft') do |_ctx,json|
        begin
          data = Planner.plan(JSON.parse(json))
          QuoteDescription.show([QuoteDescription.module_data(data.fetch('parameters'),data.fetch('parts'))])
        rescue StandardError => e
          UI.messagebox(e.message)
        end
      end
      dialog.add_action_callback('preview_parts') do |_ctx,json|
        begin
          data=Planner.plan(JSON.parse(json))
          parts=data['parts'].select { |part| part['role']=='panel' }.map do |part|
            {'name'=>part['name'],'size'=>part['size'],'base_size'=>part['base_size'] || part['size'],'edges'=>part['edges'],
             'default_edges'=>part['default_edges'],'allowed'=>Planner.allowed_edges(part['size'],part['thickness_axis'])}
          end
          dialog.execute_script("loadEdgeParts(#{JSON.generate(parts)},#{JSON.generate(data['classic'])},#{JSON.generate(data['rods'])})")
        rescue StandardError => e
          dialog.execute_script("showError(#{JSON.generate(e.message)})")
        end
      end
      dialog.add_action_callback('build') do |_ctx,json|
        begin
          payload=JSON.parse(json)
          Manufacturing.ensure_valid!(Planner.plan(payload))
          success=target ? generate(payload,target,model) : start_reference(payload,nil,model)
          if success
            dialog.close
          else
            dialog.execute_script('unlock()')
          end
        rescue StandardError => e
          dialog.execute_script("showError(#{JSON.generate(e.message)})")
        end
      end
      dialog.set_on_closed { @dialog=nil if @dialog==dialog }
      dialog.show
    end
    def self.visibility(mode)
      cancel_placement
      model=Sketchup.active_model
      model.start_operation('Marea · Visibilidad',true)
      model.layers.folders.each { |f| f.visible=true if f.name.start_with?('Marea · ') } if model.layers.respond_to?(:folders)
      TAGS.each do |tag|
        layer=model.layers["Marea · #{tag}"]
        layer.visible=(mode=='all' || (mode=='panels' && !HARDWARE_TAGS.include?(tag)) || (mode=='hardware' && HARDWARE_TAGS.include?(tag))) if layer
      end
      model.commit_operation
    end
    # Limpia los nombres de copia automáticos sin regenerar piezas editadas.
    def self.prepare_leader_labels
      model=Sketchup.active_model
      items=model.selection.to_a
      unless !model.active_path && !items.empty? && items.all? { |item| placement_record(item) && !item.locked? }
        UI.messagebox('Seleccioná uno o más módulos Marea completos y desbloqueados.')
        return
      end
      automatic=lambda do |child|
        name=child.get_attribute(DICT,'part_name')
        ref=child.get_attribute(DICT,'reference')
        name && ref && child.definition.get_attribute(DICT,'role')=='panel' && child.name=="#{ref} · #{name}"
      end
      model.start_operation('Marea · Usar definición para etiquetas',true)
      begin
        count=0
        items.each do |item|
          children=item.definition.entities.grep(Sketchup::ComponentInstance)
          next unless children.any?(&automatic)
          item.make_unique if item.definition.instances.size>1
          item.definition.entities.grep(Sketchup::ComponentInstance).select(&automatic).each do |child|
            child.name=''
            count+=1
          end
        end
        model.commit_operation
      rescue StandardError
        model.abort_operation
        raise
      end
      UI.messagebox("Nombres de copia automáticos quitados: #{count}.")
    rescue StandardError=>e
      UI.messagebox(e.message)
    end
    def self.help
      UI.openURL('file:///'+File.join(__dir__,'ayuda.html').tr('\\','/'))
    end
    unless file_loaded?(__FILE__)
      menu=UI.menu('Extensions').add_submenu('Marea · Módulos')
      install_toolbar(menu)
      menu.add_item('Descripción del trabajo…') { QuoteDescription.from_selection }
      menu.add_item('Exportar a Marea Control…') { QuoteDescription.export_to_control }
      ManualCopies.install
      menu.add_item('Placard desmontable con frente compartido…') { PortableWardrobe.start }
      menu.add_item('Crear / editar conjunto de mueble…') { FurnitureSets.manage }
      menu.add_item('Marcar cantos de pieza manual…') { ManualBands.edit }
      menu.add_item('Vincular pieza manual al módulo…') { ManualParts.manage }
      menu.add_item('Usar definición para etiquetas de placas') { prepare_leader_labels }
      UI.add_context_menu_handler do |context|
        selected=Sketchup.active_model.selection
        if selected.length==1 && selected.first.get_attribute(DICT,'module',false)
          context.add_item('Marea · Editar módulo…') { open_dialog(true) }
          context.add_item('Marea · Ubicar con imán…') { move_selected }
          context.add_item('Marea · Redimensionar módulo…') { resize_selected }
          context.add_item('Marea · Abrir / cerrar frentes') { toggle_selected_fronts }
          context.add_item('Marea · Cotas automáticas') { toggle_dimensions }
        end
      end
      file_loaded(__FILE__)
    end
  end
end
