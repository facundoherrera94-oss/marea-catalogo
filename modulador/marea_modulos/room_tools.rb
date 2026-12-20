# encoding: UTF-8
module Marea::Modulos
  def self.add_module_dimensions(entities, params)
    width, depth, height = %w[width depth height].map { |key| Float(params.fetch(key)).mm }
    group = entities.add_group
    group.name = 'Cotas Marea · ancho, alto y profundidad'
    group.set_attribute(DICT, 'module_dimensions', true)
    gap = 90.mm
    left,right=params['width_mode']=='finished' ? SideCover.extensions(params).map(&:mm) : [0,0]
    origin = Geom::Point3d.new(0,0,0)
    [
      [[width+right,0,0], [0,-gap,0]],
      [[0,0,height], [-gap,0,0]],
      [[0,depth,0], [-gap,0,0]]
    ].each do |endpoint, offset|
      start=endpoint[0]>0 ? Geom::Point3d.new(-left,0,0) : origin
      group.entities.add_dimension_linear(start, Geom::Point3d.new(endpoint), Geom::Vector3d.new(offset))
    end
  end

  def self.toggle_dimensions
    cancel_placement
    model = Sketchup.active_model
    item = model.selection.first
    record = placement_record(item) if model.selection.length == 1 && !model.active_path
    raise 'Seleccioná un módulo Marea completo y desbloqueado.' unless record && !item.locked?
    model.start_operation('Marea · Cotas automáticas', true)
    begin
      item.make_unique if item.definition.instances.size > 1
      entities = item.definition.entities
      existing = entities.grep(Sketchup::Group).select { |g| g.get_attribute(DICT,'module_dimensions',false) }
      if existing.empty?
        add_module_dimensions(entities,record.fetch('parameters'))
      else
        entities.erase_entities(existing)
      end
      item.set_attribute(DICT,'dimensions',existing.empty?)
      model.commit_operation
    rescue StandardError
      model.abort_operation
      raise
    end
  rescue StandardError => e
    UI.messagebox(e.message)
  end

  WALL_GUIDE = 'Seleccioná una sola pared agrupada como sólido rectangular, vertical y desbloqueado. Dentro del grupo, el largo y el espesor deben seguir los ejes locales rojo y verde, y la altura el azul. Podés girar el grupo en planta. Usá caras y aristas sin subgrupos ni escala. El vano debe quedar libre de otros huecos.'.freeze

  def self.wall_opening
    cancel_placement
    model = Sketchup.active_model
    wall = model.selection.first
    raise WALL_GUIDE unless !model.active_path && model.selection.size == 1 && wall.is_a?(Sketchup::Group) && !wall.locked? && wall.manifold?
    transform = wall.transformation
    axes = [transform.xaxis, transform.yaxis, transform.zaxis]
    raise WALL_GUIDE unless axes.all? { |v| (v.length-1).abs < 0.00001 } && axes[2].z > 0.99999 && axes[0].cross(axes[1]).dot(axes[2]) > 0.99999
    raise WALL_GUIDE unless wall.entities.all? { |e| e.is_a?(Sketchup::Edge) || e.is_a?(Sketchup::Face) }
    faces = wall.entities.grep(Sketchup::Face)
    raise WALL_GUIDE unless faces.all? { |f| f.normal.to_a.any? { |v| v.abs > 0.99999 } }
    bounds = wall.definition.bounds
    along_x = bounds.width >= bounds.height
    length, thickness = [bounds.width,bounds.height].sort.reverse
    raise WALL_GUIDE unless length > thickness && thickness > 0
    point = lambda do |along, across, up|
      bounds.min + Geom::Vector3d.new(along_x ? [along,across,up] : [across,along,up])
    end
    kind = UI.inputbox(['Abertura','Representación'],['Puerta','Con marco y hoja'],['Puerta|Ventana','Con marco y hoja|Solo vano'],'Marea · Aberturas en pared')
    return unless kind
    door = kind.first == 'Puerta'
    labels = ['Ancho de vano (mm)','Alto de vano (mm)',"Desde el extremo del eje #{along_x ? 'rojo' : 'verde'} negativo (mm)"]
    labels << 'Antepecho desde la base (mm)' unless door
    answer = UI.inputbox(labels,door ? [800,2000,100] : [1200,1000,100,900],"#{kind.first} · pared #{length.to_mm.round} × #{bounds.depth.to_mm.round} mm")
    return unless answer
    w,h,start,sill = answer.map { |v| Float(v).mm }
    sill ||= 0.mm
    raise 'El vano debe quedar dentro de la pared con espacio a ambos lados y arriba.' unless w>0 && h>0 && start>0 && start+w<length && sill>=0 && sill+h<bounds.depth
    rect = [[start,sill],[start+w,sill],[start+w,sill+h],[start,sill+h]]
    outline = rect.map { |x,z| point.call(x,0,z) }
    center = point.call(start+w/2,0,sill+h/2)
    model.start_operation("Marea · Vano de #{kind.first.downcase}",true)
    begin
      wall.make_unique if wall.definition.instances.size > 1
      entities = wall.entities
      before = wall.volume
      face = entities.grep(Sketchup::Face).find { |f| f.classify_point(center) == Sketchup::Face::PointInside }
      raise 'La posición elegida cruza un borde o un vano.' unless face && outline.all? { |p| [Sketchup::Face::PointInside,Sketchup::Face::PointOnEdge,Sketchup::Face::PointOnVertex].include?(face.classify_point(p)) }
      patch = entities.add_face(outline)
      area = w.to_f*h.to_f
      raise 'El contorno cruza otro vano.' unless patch && patch.valid? && (patch.area-area).abs < area*0.00001
      inward = point.call(0,thickness,0)-point.call(0,0,0)
      patch.pushpull(patch.normal.dot(inward))
      removed = area*thickness.to_f
      raise 'No se pudo verificar el hueco pasante. Revisá la geometría del muro.' unless wall.manifold? && (before-wall.volume-removed).abs < [removed*0.0001,0.00001].max
      if kind[1]=='Con marco y hoja'
        fixture=model.entities.add_group
        fixture.name="#{kind.first} · #{w.to_mm.round} × #{h.to_mm.round} mm"
        fixture.transformation=transform
        trim=[45.mm,w/6,h/6].min
        frame_depth=[thickness,75.mm].min
        block=lambda do |name,x,z,width,height,depth,color|
          piece=fixture.entities.add_group
          piece.name=name
          mid=(thickness-depth)/2
          corners=[[x,z],[x+width,z],[x+width,z+height],[x,z+height]]
          f=piece.entities.add_face(corners.map { |u,v| point.call(u,mid,v) })
          f.pushpull(f.normal.dot(point.call(0,depth,0)-point.call(0,0,0)))
          piece.material=color
        end
        block.call('Jamba',start,sill,trim,h,frame_depth,'Wheat')
        block.call('Jamba',start+w-trim,sill,trim,h,frame_depth,'Wheat')
        block.call('Dintel del marco',start+trim,sill+h-trim,w-2*trim,trim,frame_depth,'Wheat')
        bottom=door ? 0 : trim
        block.call('Travesaño',start+trim,sill,w-2*trim,trim,frame_depth,'Wheat') unless door
        glass=model.materials['Marea · Vidrio ventana']
        unless door || glass
          glass=model.materials.add('Marea · Vidrio ventana')
          glass.color='LightBlue'
          glass.alpha=0.35
        end
        block.call(door ? 'Hoja' : 'Vidrio',start+trim,sill+bottom,w-2*trim,h-trim-bottom,[frame_depth,door ? 35.mm : 6.mm].min,door ? 'BurlyWood' : glass)
      end
      model.commit_operation
    rescue StandardError
      model.abort_operation
      raise
    end
  rescue StandardError => e
    UI.messagebox(e.message)
  end
end
