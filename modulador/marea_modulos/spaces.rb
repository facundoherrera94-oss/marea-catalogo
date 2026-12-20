# encoding: UTF-8
module Marea
  module Modulos
    module Spaces
      def self.heights(entries,total,t)
        raise 'Elegí entre 1 y 8 espacios por columna.' unless entries.is_a?(Array) && (1..8).include?(entries.length) && entries.all? { |s| s.is_a?(Hash) }
        available=total-(entries.length-1)*t
        values=entries.map do |s|
          raw=s.fetch('height','*').to_s.strip
          raw=='*' || raw.empty? ? nil : Float(raw)
        end
        if values.include?(nil)
          rest=(available-values.compact.sum)/values.count(nil)
          values=values.map { |v| v.nil? ? rest : v }
        end
        raise 'Cada espacio debe tener al menos 150 mm de altura libre.' unless values.all? { |v| v.finite? && v>=150 }
        raise "Las alturas libres deben sumar #{available.round(2)} mm, descontando los separadores. Usá * para repartir el sobrante." if (values.sum-available).abs>0.01
        values
      rescue ArgumentError,TypeError
        raise 'Ingresá alturas de espacios en mm o un asterisco (*).'
      end
      def self.fill(p,parts,widths,lt,rt,front,floor,ceiling,depth,t)
        p['columns'].each_with_index do |column,i|
          next unless column['kind']=='spaces'
          begin
            entries=column['spaces'];sizes=heights(entries,ceiling-floor,t)
            raise 'Los espacios necesitan al menos 150 mm de profundidad interior.' if depth<150
            x=lt+widths.take(i).sum+i*t;z=floor;cw=widths[i]
            append=lambda do |part|
              if part['role']=='panel' && p['edge_overrides'].key?(part['name'])
                chosen=p['edge_overrides'][part['name']]
                raise "Cantos inválidos para #{part['name']}." unless chosen.is_a?(Array) && chosen.all? { |e| Planner.allowed_edges(part['size']).include?(e) }
                part['edges']=chosen.uniq
              end
              parts << part
            end
            entries.each_with_index do |entry,j|
              begin
                height=sizes[j];kind=entry.fetch('kind','shelves')
                raise 'Elegí estantes/abierto o cajones.' unless %w[shelves drawers].include?(kind)
                c={'kind'=>kind,'shelves'=>entry.fetch('shelves',0),'doors'=>entry.fetch('doors',0),'drawers'=>entry.fetch('drawers',3),
                  'drawer_heights'=>entry.fetch('drawer_heights',''),'door_fit'=>'inset','door_swing'=>entry.fetch('door_swing','left'),'pistons'=>entry.fetch('pistons',2)}
                if kind=='drawers'
                  c['doors']=0
                  c.merge!(entry.select { |key,_| %w[drawer_fit drawer_grip drawer_setback].include?(key) })
                end
                # Classic ya cubre el vano completo; evita hojas batientes detrás.
                c['doors']=0 if p['_spaces_classic']
                if kind=='shelves' && c['doors'].to_i>0 && !p['_spaces_virtual_sides']
                  needs_left=!%w[up down].include?(c['door_swing']) && (c['doors'].to_i==2 || c['door_swing']=='left')
                  needs_right=!%w[up down].include?(c['door_swing']) && (c['doors'].to_i==2 || c['door_swing']=='right')
                  raise 'La puerta necesita un lateral donde fijar las bisagras.' if (needs_left && i==0 && lt==0) || (needs_right && i==p['columns'].length-1 && rt==0)
                end
                local=Marshal.load(Marshal.dump(p))
                local.merge!('front_system'=>'columns','width'=>cw,'height'=>height,'depth'=>depth,
                  'left_side'=>false,'right_side'=>false,'top_mode'=>'none','bottom_mode'=>'none',
                  'back_mode'=>'none','back'=>0,'base_mode'=>'none','wall_brackets'=>false,'loft_mode'=>'none','columns'=>[c],'edge_overrides'=>{})
                overlay=kind=='shelves' && c['doors'].to_i>0 && entry.fetch('door_fit','inset')=='overlay'
                raise 'Puertas superpuestas por espacio: quitá la baulera o usá puertas embutidas.' if overlay && p['loft_mode']!='none'
                local['columns'][0]['doors']=0 if overlay
                data=Planner.plan_core(local)
                local_parts=data['parts']
                if overlay
                  g=Float(p['gap']);left=i==0 ? 0 : x-t/2;right=i==p['columns'].length-1 ? Float(p['width']) : x+cw+t/2
                  bottom=j==0 ? floor-Float(p['thickness']) : z-t/2
                  top=j==entries.length-1 ? Float(p['height']) : z+height+t/2
                  top=ceiling+Float(p['scribe_lift']) if j==entries.length-1 && p['scribe_rail'] && p['top_mode']=='rails_vertical'
                  fc=c.merge('doors'=>entry['doors'],'door_fit'=>'inset','shelves'=>0,'door_gap_left'=>i==0 ? g : g/2,'door_gap_right'=>i==p['columns'].length-1 ? g : g/2,'door_gap_bottom'=>j==0 ? g : g/2,'door_gap_top'=>j==entries.length-1 ? g : g/2)
                  fp=Marshal.load(Marshal.dump(local)).merge('width'=>right-left,'height'=>top-bottom,'columns'=>[fc])
                  Planner.plan_core(fp)['parts'].select { |q| q['tag']=='Puertas' || q['name'].include?('Bisagra cazoleta') }.each do |q|
                    q['pos'][0]+=left-x;q['pos'][1]-=front;q['pos'][2]+=bottom-z
                    q['name']=q['name'].sub(' para embutida','')
                    local_parts<<q
                  end
                end
                if kind=='shelves' && entry.fetch('rod_mode','none')!='none'
                  raise 'El barral necesita apoyos laterales reales.' if (i==0 && lt==0 && !p['_spaces_virtual_sides']) || (i==p['columns'].length-1 && rt==0 && !p['_spaces_virtual_sides'])
                  rod=Marshal.load(Marshal.dump(local))
                  rod_c=c.merge(entry.select { |k,_| k.start_with?('rod_') })
                  %w[rod_upper rod_lower].each do |key|
                    value=rod_c.fetch(key,0)
                    rod_c[key]=Float(value)+t if Float(value)!=0
                  end
                  anchored=j<entries.length-1 || p['loft_mode']!='none' || p['top_mode']=='panel' || p['_spaces_virtual_top']
                  rod.merge!('width'=>cw+2*t,'height'=>height+t+(anchored ? t : 0),
                    'left_side'=>true,'right_side'=>true,'bottom_mode'=>'between','top_mode'=>anchored ? 'panel' : 'none','columns'=>[rod_c])
                  # Apoyos virtuales para usar la misma validación de barrales;
                  # no se agregan al despiece.
                  existing=Marshal.load(Marshal.dump(local_parts))
                  existing.each { |a| a['pos'][0]+=t;a['pos'][2]+=t }
                  existing << {'name'=>'Apoyo superior del espacio','role'=>'panel','pos'=>[t,0,height+t],'size'=>[cw,depth,t]} if anchored
                  previous=existing.length
                  Rods.apply({'parameters'=>rod,'parts'=>existing})
                  existing.drop(previous).each do |a|
                    a['pos'][0]-=t;a['pos'][2]-=t;local_parts << a
                  end
                end
                local_parts.each do |a|
                  a['name']="C#{i+1} E#{j+1} #{a['name'].sub(/\AC1 /,'')}"
                  a['pos'][0]+=x;a['pos'][1]+=front;a['pos'][2]+=z
                  append.call(a)
                end
                z+=height
                if j<entries.length-1
                  append.call({'name'=>"C#{i+1} Separador de espacios #{j+1}",'pos'=>[x,front,z],'size'=>[cw,depth,t],
                    'tag'=>'Separadores de espacios','material'=>p['material'],'role'=>'panel','edges'=>['y-'],'default_edges'=>['y-']})
                  z+=t
                end
              rescue StandardError => e
                raise "Espacio #{j+1}: #{e.message}"
              end
            end
          rescue StandardError => e
            raise "Columna #{i+1}: #{e.message}"
          end
        end
      end
    end
  end
end
