# encoding: UTF-8
require_relative 'door_hardware'
require_relative 'lift_grip'
require_relative 'cutlery'
require_relative 'melamine_l'
require_relative 'gola'
require_relative 'preview_dimensions'
require_relative 'manufacturing'
module Marea
  module Modulos
    module Details
      def self.door_left?(name,p)
        match=name.match(/\AC(\d+)(?: E(\d+))? Puerta (\d+)/)
        return true unless match
        c=p['columns'][match[1].to_i-1]
        c=c.fetch('spaces',[])[match[2].to_i-1] if match[2]
        return true unless c
        c.fetch('doors',0).to_i==2 ? match[3].to_i==1 : c.fetch('door_swing','left')=='left'
      end
      def self.apply(data)
        p=data['parameters'];parts=data['parts']
        adjustments=p.fetch('part_adjustments',{})
        raise 'Ajustes por pieza inválidos.' unless adjustments.is_a?(Hash) && adjustments.size<=500
        adjustments.each do |name,values|
          raise 'Ajuste de pieza inválido.' unless name.is_a?(String) && values.is_a?(Hash)
          values.each do |key,value|
            raise 'Campo de ajuste inválido.' unless %w[sx sy sz dx dy dz].include?(key)
            v=Float(value);raise 'Ajuste fuera de rango (±4000 mm).' unless v.finite? && v.abs<=4000
          end
        end
        # Originales para reubicar bisagras después de acortar o desplazar hojas.
        old_doors=parts.select { |q| q['tag']=='Puertas' }.map { |q| Marshal.load(Marshal.dump(q)) }
        parts.each do |part|
          next unless part['role']=='panel'
          part['base_size']=part['size'].dup;part['base_pos']=part['pos'].dup
          a=adjustments.fetch(part['name'],{});thin=part['size'].each_with_index.min[1]
          3.times do |axis|
            extra=Float(a.fetch(%w[sx sy sz][axis],0));delta=Float(a.fetch(%w[dx dy dz][axis],0))
            raise "#{part['name']}: el espesor se configura en Medidas exteriores." if axis==thin && extra!=0
            part['size'][axis]+=extra;part['pos'][axis]+=delta
          end
          raise "#{part['name']}: medida resultante inválida." unless part['size'].all? { |v| v>0.5 && v<=8000 }
          raise "#{part['name']}: ancho y largo deben superar el espesor." unless part['size'].each_with_index.all? { |v,i| i==thin || v>part['size'][thin] }
        end
        if p['plinth_shared'] && p['module_type']=='cabinet'
          parts.reject! { |q| q['tag']=='Zócalos' && ['Zócalo delantero','Frente de zócalo con patas'].include?(q['name']) }
        end
        LiftGrip.apply(data)
        handles(data)
        doors=parts.select { |q| q['tag']=='Puertas' }
        # Las bisagras esquemáticas mantienen tamaño; se reposicionan en la hoja.
        parts.select { |q| q['name'].include?('Bisagra cazoleta') }.each do |hinge|
          old=old_doors.select { |d| hinge['pos'][0]>=d['pos'][0]-1 && hinge['pos'][0]<=d['pos'][0]+d['size'][0]+1 && (hinge['pos'][1]-d['pos'][1]-d['size'][1]).abs<1 && hinge['pos'][2].between?(d['pos'][2],d['pos'][2]+d['size'][2]) }.first
          next unless old
          door=doors.find { |d| d['name']==old['name'] }
          left=door_left?(door['name'],p)
          hx=hinge['pos'][0]-old['pos'][0]
          hinge['pos'][0]=door['pos'][0]+(left ? hx : door['size'][0]-(old['size'][0]-hx))
          hinge['pos'][1]=door['pos'][1]+door['size'][1]
          hinge['pos'][2]=door['pos'][2]+(hinge['pos'][2]-old['pos'][2])*door['size'][2]/old['size'][2]
        end
        motions(data)
        Cutlery.apply(data)
        DoorHardware.apply(data)
        data['dimensions']=PreviewDimensions.build(data)
        Manufacturing.attach(data)
      end
      def self.handles(data)
        p=data['parameters'];parts=data['parts'];style=p.fetch('handle_style','none')
        raise 'Tipo de manija inválido.' unless %w[none bar gola l melamine melamine_l euro_gola wood_gola].include?(style)
        return if style=='none' || p['module_type']=='plinth'
        return Gola.apply(data) if %w[euro_gola wood_gola].include?(style)
        scope=p.fetch('handle_scope','both')
        raise 'Aplicación de manija inválida.' unless %w[both doors drawers].include?(scope)
        fronts=parts.select { |q| (q['tag']=='Puertas' && scope!='drawers' && q['lift_grip']!='push') || (q['tag']=='Frentes de cajones' && !q['internal_drawer'] && scope!='doors') }
        melamine=%w[melamine melamine_l].include?(style)
        finish=p.fetch('handle_finish','Aluminio').to_s
        raise 'Elegí Aluminio o Negro.' unless melamine || %w[Aluminio Negro].include?(finish)
        unless melamine
          length=Planner.number(p,'handle_length',30,600);projection=Planner.number(p,'handle_projection',8,80);margin=Planner.number(p,'handle_margin',10,150)
        end
        gap=melamine ? Planner.number(p,'melamine_gap',15,100) : Planner.number(p,'profile_gap',15,100);depth=melamine ? 0 : Planner.number(p,'profile_depth',6,60)
        location=p.fetch('profile_location','top_and_between')
        raise 'Ubicación de perfil inválida.' unless %w[top_and_between top_only between_only].include?(location)
        add=lambda do |name,pos,size,tag,segments=nil,attachment=nil|
          next unless p['hardware']
          part={'name'=>name,'pos'=>pos,'size'=>size,'tag'=>tag,'material'=>finish,'edges'=>[],'default_edges'=>[],'role'=>'hardware'}
          part['segments']=segments if segments;part['attachment']=attachment if attachment
          parts << part
        end
        fronts.each do |front|
          drawer=front['tag']=='Frentes de cajones';x,y,z=front['pos'];w,t,h=front['size']
          if style=='bar'
            left=door_left?(front['name'],p)
            direction=DoorHardware.swing(front['name'],p)
            horizontal=drawer || %w[up down].include?(direction)
            size=horizontal ? [length,projection,10.0] : [10.0,projection,length]
            raise "#{front['name']}: la manija no entra; revisá largo o retiro." if (horizontal ? w : h)<length+2*margin || (!horizontal && w<2*margin+10)
            pos=horizontal ? [x+(w-length)/2,y-projection,z+h-margin-10] : [left ? x+w-margin-10 : x+margin,y-projection,z+h-margin-length]
            pos[2]=z+margin if direction=='up' && !drawer
            label="Manija #{p['brand']} #{finish} #{length} × #{projection} #{horizontal ? 'horizontal' : 'vertical'} · esquemática"
            # Barra exterior y dos apoyos; dejar libre el paso de los dedos.
            bar_depth=[8.0,projection/2].min
            segments=if horizontal
              [[[0,0,0],[length,bar_depth,10]],[[0,bar_depth,0],[10,projection-bar_depth,10]],[[length-10,bar_depth,0],[10,projection-bar_depth,10]]]
            else
              [[[0,0,0],[10,bar_depth,length]],[[0,bar_depth,0],[10,projection-bar_depth,10]],[[0,bar_depth,length-10],[10,projection-bar_depth,10]]]
            end
            add.call(label,pos,size,'Manijas',segments,front['name'])
            next
          end
          if drawer
            prefix=front['name'].sub(/ Cajón \d+ Frente\z/,'')
            siblings=fronts.select { |q| q['tag']=='Frentes de cajones' && q['name'].sub(/ Cajón \d+ Frente\z/,'')==prefix }
            highest=siblings.max_by { |q| q['pos'][2] }.equal?(front)
            next if location=='top_only' && !highest || location=='between_only' && highest
          end
          raise "#{front['name']}: el perfil necesita quedar detrás del plano del frente. Reducí profundidad del perfil." if depth>t
          raise "#{front['name']}: no queda altura de frente para el perfil." if h-gap<80
          bottom_profile=!drawer && DoorHardware.swing(front['name'],p)=='up'
          if style=='melamine_l'
            MelamineL.add(data,front,gap,bottom_profile)
          else
            front['size'][2]-=gap
            front['pos'][2]+=gap if bottom_profile
          end
          if drawer
            prefix=front['name'].sub(/ Frente\z/,'')
            ceiling=front['pos'][2]+front['size'][2]-Float(p['drawer_top_gap'])
            parts.select { |q| q['name'].start_with?(prefix+' ') && q['tag']=='Cajas de cajones' }.each do |box|
              box['size'][2]=[box['size'][2],ceiling-box['pos'][2]].min
              raise "#{prefix}: caja demasiado baja al reservar el perfil." if box['size'][2]<Float(p['drawer_bottom'])+35
            end
          end
          next if melamine # Solo reserva: la pieza de melamina se diseña por separado.
          wall=1.5
          segments=[[[0,depth-wall,0],[w,wall,gap]],[[0,0,gap-wall],[w,depth-wall,wall]]]
          segments << [[0,0,0],[w,depth-wall,wall]] if style=='gola'
          label="Perfil #{style=='gola' ? 'Gola' : 'L'} #{finish} · corte #{w.round(2)} mm · #{depth} × #{gap} · esquemático"
          add.call(label,[x,y+t-depth,bottom_profile ? z : z+h-gap],[w,depth,gap],'Perfiles de agarre',segments)
        end
        MelamineL.validate(data) if style=='melamine_l'
      end
      def self.motions(data)
        p=data['parameters'];parts=data['parts']
        parts.select { |q| q['tag']=='Puertas' }.each do |door|
          direction=DoorHardware.swing(door['name'],p)
          left=door_left?(door['name'],p);x,y,z=door['pos'];w=door['size'][0]
          if %w[up down].include?(direction)
            door['motion']={'id'=>door['name'],'kind'=>'door','pivot'=>[x,y,z+(direction=='up' ? door['size'][2] : 0)],'axis'=>[1,0,0],'angle'=>direction=='up' ? -90.0 : 90.0}
            next
          end
          door['motion']={'id'=>door['name'],'kind'=>'door','pivot'=>[left ? x : x+w,y,z],'angle'=>left ? -90.0 : 90.0}
        end
        parts.select { |q| q['tag']=='Frentes de cajones' }.each do |front|
          id=front['name'].sub(/ Frente\z/,'')
          box=parts.find { |q| q['name']==id+' Lateral I' };length=box ? box['size'][1] : Float(p['drawer_depth'])
          motion={'id'=>id,'kind'=>'drawer','vector'=>[0,-length*0.8,0]}
          parts.each { |q| q['motion']=motion if q['role']=='panel' && q['name'].start_with?(id+' ') }
        end
        leaves=parts.select { |q| q['tag']=='Puertas corredizas' }
        leaves.each_with_index do |leaf,i|
          step=leaves.length>1 ? (leaves.last['pos'][0]-leaves.first['pos'][0])/(leaves.length-1) : 0
          leaf['motion']={'id'=>"Classic Hoja #{i+1}",'kind'=>'sliding','vector'=>[i==0 ? step : -step,0,0]}
        end
        parts.each do |part|
          if part['attachment']
            owner=parts.find { |q| q['name']==part['attachment'] }
            part['motion']=owner['motion'] if owner && owner['motion']
          elsif !leaves.empty? && part['name'].match?(/MCL18 manija|felpa incluida|Classic rueda|Classic patín/)
            leaf=leaves.min_by { |q| (part['pos'][1]-q['pos'][1]).abs*1000+(part['pos'][0]-q['pos'][0]-q['size'][0]/2).abs }
            part['motion']=leaf['motion']
          end
        end
      end
    end
  end
end
