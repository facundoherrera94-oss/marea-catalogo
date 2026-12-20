# encoding: UTF-8
module Marea
  module Modulos
    module ResizeMath
      KEYS=%w[width depth height].freeze
      LABELS=['Ancho','Profundidad','Alto'].freeze
      def self.parameters(original,axis,value,sign)
        raise 'Eje inválido.' unless (0..2).include?(axis) && [-1,1].include?(sign)
        value=Float(value)
        raise 'Ingresá una medida positiva en mm.' unless value.finite? && value>0
        p=Marshal.load(Marshal.dump(original))
        old=Float(p.fetch(KEYS[axis]));p[KEYS[axis]]=value
        offset=[0.0,0.0,0.0];offset[axis]=old-value if sign<0
        [p,offset]
      end
      # Parámetro de la recta del control más cercano al rayo del cursor.
      # Todos los puntos en mm. Devuelve nil si la vista mira a lo largo del eje.
      def self.ray_parameter(origin,axis,ray_origin,ray_direction)
        dot=lambda { |a,b| a.zip(b).sum { |x,y| x*y } }
        w=origin.zip(ray_origin).map { |a,b| a-b }
        a=dot.call(axis,axis);b=dot.call(axis,ray_direction);c=dot.call(ray_direction,ray_direction)
        denominator=a*c-b*b
        return nil if denominator.abs<1e-6*a*c
        (b*dot.call(ray_direction,w)-c*dot.call(axis,w))/denominator
      end
    end
  end
end
