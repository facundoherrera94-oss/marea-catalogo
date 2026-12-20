# encoding: UTF-8
module Marea
  module Modulos
    module Rods
      # Euro OVO: sección exterior 14 x 31 mm, barra comercial 3000 mm.
      # Los soportes son esquemáticos; el descuento total de corte es de 4 mm.
      def self.apply(data)
        p=data['parameters']; parts=data['parts']; summary=[]
        t=Float(p['thickness']); w=Float(p['width']); h=Float(p['height'])
        base=p['base_mode']=='none' ? 0.0 : Float(p['base_height'])
        floor=base+(p['bottom_mode']=='none' ? 0 : t)
        ceiling=h-(p['top_mode']=='rails_vertical' ? Float(p['rail_width']) : (p['top_mode']=='none' ? 0 : t))
        lofts=parts.select { |a| a['tag']=='Bauleras' }
        ceiling=lofts.map { |a| a['pos'][2] }.min unless lofts.empty?
        divs=parts.select { |a| a['name'].start_with?('División ') }.sort_by { |a| a['pos'][0] }
        lefts=[p['left_side'] ? t : 0]+divs.map { |a| a['pos'][0]+t }
        rights=divs.map { |a| a['pos'][0] }+[p['right_side'] ? w-t : w]
        p['columns'].each_with_index do |c,i|
          next if c['kind']=='spaces'
          mode=c.fetch('rod_mode','none')
          raise "C#{i+1}: opción de barral inválida." unless %w[none single double].include?(mode)
          next if mode=='none'
          raise "C#{i+1}: el barral requiere ambos apoyos laterales." if (i==0 && !p['left_side']) || (i==p['columns'].length-1 && !p['right_side'])
          num=lambda { |key,default,min,max| Planner.number({'v'=>c.fetch(key,default)},'v',min,max) }
          discount=4.0
          length=rights[i]-lefts[i]-discount
          raise "C#{i+1}: largo de barral fuera del rango 50–3000 mm." unless length.between?(50,3000)
          finish=c.fetch('rod_finish','anodized')
          raise 'Acabado de barral inválido.' unless %w[anodized black].include?(finish)
          central=c.fetch('rod_central','auto')
          raise 'Soporte central inválido.' unless %w[auto yes no].include?(central)
          threshold=num.call('rod_threshold',1000,100,3000)
          use_central=central=='yes' || (central=='auto' && length>threshold)
          classic=p['front_system']=='euro_classic'
          front=classic ? Classic::RESERVE : (p['columns'].any? { |col| %w[drawers mixed].include?(col['kind']) || (col['kind']=='shelves' && col['doors'].to_i>0 && col.fetch('door_fit','overlay')=='overlay') } ? t+Float(p['gap']) : 0)
          front+=[t+Float(p['gap']),Float(p['shelf_setback'])].max if !classic && c['doors'].to_i>0 && c.fetch('door_fit','overlay')=='inset'
          rear=Float(p['depth'])-(p['back_mode']=='none' ? 0 : Float(p['back']))
          offset=num.call('rod_depth',0,0,1200)
          y=offset==0 ? (front+rear)/2 : offset
          raise "C#{i+1}: el barral queda fuera de la profundidad interior." if y-12<front || y+12>rear
          upper=num.call('rod_upper',0,0,3000); upper=ceiling-100 if upper==0
          lower=num.call('rod_lower',0,0,3000); lower=floor+(upper-floor)/2 if lower==0
          heights=mode=='double' ? [lower,upper] : [upper]
          raise "C#{i+1}: separá los barrales al menos 60 mm." if mode=='double' && upper-lower<60
          suffix=finish=='black' ? 'N' : ''; finish_label=finish=='black' ? 'Negro' : 'Anodizado'
          heights.each_with_index do |z,j|
            raise "C#{i+1}: altura del eje fuera del interior." if z-20<floor || z+20>ceiling
            # Comprobar el espacio de barral y soportes contra las placas existentes.
            hit=parts.find do |a|
              next false unless a['role']=='panel'
              lo=a['pos']; hi=lo.zip(a['size']).map { |v,s| v+s }
              hi[0]>lefts[i]+0.01 && lo[0]<rights[i]-0.01 && hi[1]>y-12 && lo[1]<y+12 && hi[2]>z-20 && lo[2]<z+20
            end
            raise "C#{i+1}: el barral #{j+1} cruza #{hit['name']}. Ajustá altura o estantes." if hit
            add=lambda do |name,pos,size,tag,shape=nil|
              a={'name'=>name,'pos'=>pos,'size'=>size,'tag'=>tag,'material'=>finish_label,'role'=>'hardware','edges'=>[],'default_edges'=>[]}
              a['shape']=shape if shape
              parts << a if p['hardware']
            end
            label="Euro OVO #{finish_label} · corte #{format('%.2f',length)} mm · comercial 3000 mm"
            add.call(label,[lefts[i]+discount/2,y-7,z-15.5],[length,14,31],'Barrales','oval')
            [lefts[i],rights[i]-5].each { |x| add.call("Euro SLO#{suffix} soporte lateral · esquemático",[x,y-12,z-20],[5,24,40],'Soportes barral') }
            if use_central
              mid=(lefts[i]+rights[i])/2
              anchors=parts.select do |a|
                a['role']=='panel' && a['size'][2]<=t+0.01 && a['pos'][2]>z+20 && a['pos'][0]<=mid-8 && a['pos'][0]+a['size'][0]>=mid+8 && a['pos'][1]<=y-10 && a['pos'][1]+a['size'][1]>=y+10
              end
              anchor=anchors.min_by { |a| a['pos'][2] }
              raise "C#{i+1}: falta una placa superior para fijar el soporte central. Agregá techo/estante o elegí Sin soporte central." unless anchor
              # Símbolo local: no inventar una extensión hasta la placa superior.
              add.call("Euro SCO#{suffix} soporte central · esquemático",[mid-8,y-12,z-20],[16,24,40],'Soportes barral')
            end
            summary << "C#{i+1} barral #{j+1}: #{format('%.2f',length)} mm, eje a #{z.round(2)} mm; 2 SLO#{suffix}#{use_central ? ' + 1 SCO'+suffix : ''}"
          end
        end
        data['rods']=summary
        data
      end
    end
  end
end
