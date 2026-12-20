# encoding: UTF-8
# Cálculo independiente de SketchUp, en mm y radianes.
module Marea
  module Modulos
    module PlacementMath
      def self.rotate(x,y,angle)
        c=Math.cos(angle);s=Math.sin(angle)
        [x*c-y*s,x*s+y*c]
      end
      def self.corners(box)
        w=box['width'];d=box['depth'];o=box['origin'];a=box['angle']
        [[0,0],[w,0],[w,d],[0,d]].map do |x,y|
          rx,ry=rotate(x,y,a);[o[0]+rx,o[1]+ry]
        end
      end
      def self.overlap?(a,b)
        return false if [a['origin'][2]+a['height'],b['origin'][2]+b['height']].min-[a['origin'][2],b['origin'][2]].max<=0.1
        ac=corners(a);bc=corners(b)
        [a['angle'],b['angle']].all? do |angle|
          [[Math.cos(angle),Math.sin(angle)],[-Math.sin(angle),Math.cos(angle)]].all? do |axis|
            ap=ac.map { |v| v[0]*axis[0]+v[1]*axis[1] };bp=bc.map { |v| v[0]*axis[0]+v[1]*axis[1] }
            [ap.max,bp.max].min-[ap.min,bp.min].max>0.1
          end
        end
      end
      def self.snap(raw,moving,targets,tolerance,turns=0)
        candidates=[]
        targets.each do |target|
          if target.dig('parameters','module_type')=='plinth' && moving.dig('parameters','module_type')!='plinth' &&
              moving.dig('parameters','base_mode')=='none' && !moving.dig('parameters','suspended')
            supported=support_snap(raw,moving,target,targets,tolerance,turns)
            candidates << supported if supported
            next
          end
          relative=turns*Math::PI/2
          footprint=corners(moving.merge('origin'=>[0,0,0],'angle'=>relative))
          minx,maxx=footprint.map(&:first).minmax;miny,maxy=footprint.map(&:last).minmax
          w=target['width'];d=target['depth']
          placements=[
            [w-minx,-miny,'Derecha · borde delantero'],[w-minx,d-maxy,'Derecha · borde trasero'],
            [-maxx,-miny,'Izquierda · borde delantero'],[-maxx,d-maxy,'Izquierda · borde trasero'],
            [-minx,-maxy,'Delante · borde izquierdo'],[w-maxx,-maxy,'Delante · borde derecho'],
            [-minx,d-miny,'Detrás · borde izquierdo'],[w-maxx,d-miny,'Detrás · borde derecho']
          ]
          placements.each do |x,y,label|
            dx,dy=rotate(x,y,target['angle'])
            origin=[target['origin'][0]+dx,target['origin'][1]+dy,target['origin'][2]]
            distance=origin.zip(raw).sum { |a,b| (a-b)**2 }
            next if distance>tolerance**2
            candidate=moving.merge('origin'=>origin,'angle'=>target['angle']+relative,'label'=>label,'target'=>target)
            next if targets.any? { |other| overlap?(candidate,other) }
            candidates << [distance,candidate]
          end
        end
        candidates.min_by(&:first)&.last
      end
      def self.support_snap(raw,moving,target,targets,tolerance,turns)
        z=target['origin'][2]+target['height']
        return nil unless raw[2].between?(target['origin'][2]-tolerance,z+tolerance)
        angle=target['angle'];relative=turns*Math::PI/2
        shape=corners(moving.merge('origin'=>[0,0,0],'angle'=>relative))
        minx,maxx=shape.map(&:first).minmax;miny,maxy=shape.map(&:last).minmax
        # El mueble puede volar por delante; su huella debe alcanzar el fondo del apoyo.
        overhang=Float(target.dig('parameters','plinth_front_overhang')||60)
        return nil if maxx-minx>target['width']+0.1 || maxy-miny-overhang<target['depth']-0.1
        rx,ry=rotate(raw[0]-target['origin'][0],raw[1]-target['origin'][1],-angle)
        lower=-minx;upper=target['width']-maxx;y=-overhang-miny
        return nil if rx<lower-tolerance || rx>upper+tolerance || (ry-y).abs>tolerance
        align=[lower,upper]
        targets.each do |other|
          next if other.equal?(target) || (other['origin'][2]-z).abs>0.1
          local=corners(other).map { |x0,y0| rotate(x0-target['origin'][0],y0-target['origin'][1],-angle) }
          left,right=local.map(&:first).minmax
          align.concat([right-minx,left-maxx])
        end
        choices=align.select { |x| x.between?(lower-0.1,upper+0.1) && (x-rx).abs<=tolerance }.sort_by { |x| (x-rx).abs }
        choices << [[rx,lower].max,upper].min
        choices.each do |x|
          dx,dy=rotate(x,y,angle)
          candidate=moving.merge('origin'=>[target['origin'][0]+dx,target['origin'][1]+dy,z],
            'angle'=>angle+relative,'target'=>target,'label'=>'Sobre zócalo · frente alineado')
          next if targets.any? { |other| overlap?(candidate,other) }
          return [(x-rx)**2+(y-ry)**2,candidate]
        end
        nil
      end
    end
  end
end
