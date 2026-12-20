# encoding: UTF-8
module Marea
  module Modulos
    # Bastidor independiente. Medidas exteriores reales, sin volumen de casco.
    module Plinth
      def self.plan(input)
        p=Marshal.load(Marshal.dump(Planner::DEFAULTS)).merge(Marshal.load(Marshal.dump(input)))
        w=Planner.number(p,'width',150,4000);d=Planner.number(p,'depth',150,1200)
        h=Planner.number(p,'height',40,300);t=Planner.number(p,'thickness',12,30)
        n=Planner.number(p,'plinth_cross_count',0,12)
        raise 'La cantidad de travesaños debe ser entera.' unless n==n.to_i
        n=n.to_i
        Planner.number(p,'plinth_front_overhang',0,300)
        Planner.number(p,'edge_thickness',0.1,3)
        raise 'No queda espacio entre travesaños: reducí su cantidad.' if (w-(n+2)*t)/(n+1)<50
        material=p['front_material'].to_s.strip
        raise 'Completá el material del zócalo (máximo 80 caracteres).' if material.empty? || material.length>80
        name=p['name'].to_s.strip
        raise 'El nombre debe tener entre 1 y 50 caracteres.' if name.empty? || name.length>50
        overrides=p['edge_overrides'];raise 'Configuración de cantos inválida.' unless overrides.is_a?(Hash)
        parts=[]
        add=lambda do |label,pos,size|
          edges=overrides.fetch(label,['z+'])
          raise "Cantos inválidos para #{label}." unless edges.is_a?(Array) && edges.all? { |e| Planner.allowed_edges(size).include?(e) }
          parts << {'name'=>label,'pos'=>pos,'size'=>size,'tag'=>'Zócalos','material'=>material,
                    'edges'=>edges.uniq,'default_edges'=>['z+'],'role'=>'panel'}
        end
        add.call('Zócalo lateral izquierdo',[0,0,0],[t,d,h])
        add.call('Zócalo lateral derecho',[w-t,0,0],[t,d,h])
        add.call('Zócalo delantero',[t,0,0],[w-2*t,t,h])
        add.call('Zócalo trasero',[t,d-t,0],[w-2*t,t,h])
        clear=(w-(n+2)*t)/(n+1)
        n.times { |i| add.call("Zócalo travesaño #{i+1}",[t+(i+1)*clear+i*t,t,0],[t,d-2*t,h]) }
        {'parameters'=>p,'parts'=>parts}
      end
    end
  end
end
