# encoding: UTF-8
module Marea::Modulos
  module Cutlery
    GAP = 10.0

    def self.apply(data)
      p = data['parameters']
      parts = data['parts']
      fronts = parts.select { |part| part['tag'] == 'Frentes de cajones' }
      fronts.each do |front|
        match = front['name'].match(/\AC(\d+)(?: E(\d+))? Cajón (\d+) Frente\z/)
        next unless match
        column = p['columns'].fetch(match[1].to_i - 1)
        owner = match[2] ? column['spaces'].fetch(match[2].to_i - 1) : column
        options = owner.fetch('cutlery', {})[match[3]]
        next unless options
        build(parts, p, front, options)
      end
    end

    def self.build(parts, p, front, options)
      parent = front['motion']
      id = parent['id']
      label = "#{id} Cubiertero"
      box = parts.select { |q| q['name'].start_with?(id + ' ') }.to_h { |q| [q['name'].delete_prefix(id + ' '), q] }
      left = box.fetch('Lateral I')
      right = box.fetch('Lateral D')
      t = Float(p['thickness'])
      bottom = Float(p['drawer_bottom'])
      side = Float(p['drawer_side_gap'])
      depth = left['size'][1]
      y = left['pos'][1]
      x = left['pos'][0] + t + side
      width = right['pos'][0] - side - x
      raise "#{label}: falta ancho para dos laterales y las correderas interiores." if width - 2*t < 40
      raise "#{label}: revisá la profundidad de los laterales." if depth - 2*t < 40
      unless [left,right].all? { |q| q['size'][0] == t && q['size'][1] == depth && q['pos'][1] == y }
        raise "#{label}: los laterales deben tener el mismo largo y retiro para apoyar las correderas."
      end
      top = [left, right, front].map { |q| q['pos'][2] + q['size'][2] }.min
      ends = [box.fetch('Contrafrente'), box.fetch('Trasera')]
      min_height = [bottom + 35, 45.0].max
      available = top - ends.map { |q| q['pos'][2] }.max - GAP - bottom - 35
      raise "#{label}: falta altura. Aumentá el frente al menos #{(min_height-available).ceil} mm o reducí la reserva superior." if available < min_height
      requested = Float(options.fetch('height', 0))
      height = requested.zero? ? [70.0, available].min : requested
      unless height.finite? && height.between?(min_height, available)
        raise "#{label}: elegí un alto entre #{min_height.round(1)} y #{available.floor(1)} mm o usá 0 para automático."
      end
      z = top - height
      ends.each do |q|
        q['size'][2] = z - GAP - q['pos'][2]
        q['base_size'][2] = q['size'][2]
      end
      motion = {'kind'=>'tray', 'id'=>label, 'parent'=>id, 'vector'=>parent['vector'].dup}
      add = lambda do |name, pos, size, floor=false|
        key = "#{label} #{name}"
        if p.fetch('part_adjustments', {}).fetch(key, {}).values.any? { |v| Float(v) != 0 }
          raise "#{key}: ajustá el alto desde Cubiertero interno por cajón para mantener el encastre."
        end
        defaults = floor ? [] : ['z+']
        edges = p.fetch('edge_overrides', {}).fetch(key, defaults)
        raise "#{key}: cantos inválidos." unless edges.is_a?(Array) && (edges - Planner.allowed_edges(size)).empty?
        parts << {'name'=>key, 'pos'=>pos, 'size'=>size, 'base_pos'=>pos.dup, 'base_size'=>size.dup,
                  'role'=>'panel', 'tag'=>floor ? 'Fondos de cajones' : 'Cajas de cajones',
                  'material'=>left['material'], 'edges'=>edges, 'default_edges'=>defaults, 'motion'=>motion}
      end
      add.call('Lateral I', [x,y,z], [t,depth,height])
      add.call('Lateral D', [x+width-t,y,z], [t,depth,height])
      add.call('Contrafrente', [x+t,y,z], [width-2*t,t,height])
      add.call('Trasera', [x+t,y+depth-t,z], [width-2*t,t,height])
      add.call('Fondo embutido', [x+t,y+t,z], [width-2*t,depth-2*t,bottom], true)
      return unless p['hardware']
      {'I'=>x-side, 'D'=>x+width}.each do |hand, sx|
        parts << {'name'=>"Corredera cubiertero #{p['brand']} #{depth.round(2)} mm #{hand} · esquemática",
                  'pos'=>[sx,y,z+bottom], 'size'=>[side,depth,12], 'tag'=>'Herrajes',
                  'role'=>'hardware', 'material'=>'Corredera', 'edges'=>[], 'default_edges'=>[], 'motion'=>parent}
      end
    end

    # El retroceso se mide respecto del cajón abierto y nunca supera su salida.
    def self.opening(motion, states)
      value = states.fetch(motion['id'], 0).to_f
      return value unless motion['kind'] == 'tray'
      states.fetch(motion['parent'], 0).to_f * (1 - value / 100.0)
    end
  end
end
