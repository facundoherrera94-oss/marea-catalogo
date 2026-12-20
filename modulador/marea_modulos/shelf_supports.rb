# encoding: UTF-8
module Marea::Modulos
 module ShelfSupports
  def self.apply(data)
   p=data['parameters'];parts=data['parts']
   t=p['thickness'].to_f
   data.fetch('regions',[]).each do |region|
    i=region['column'];j=region['space'];column=p['columns'].fetch(i)
    entry=j.nil? ? column : column.fetch('spaces').fetch(j)
    next unless %w[shelves mixed].include?(entry.fetch('kind','shelves'))
    count=Float(entry.fetch('shelf_supports',0))
    raise 'Elegí de 0 a 4 apoyos por estante.' unless (0..4).cover?(count) && count==count.to_i
    next if count.zero?
    prefix="C#{i+1}"+(j.nil? ? '' : " E#{j+1}")
    shelves=parts.select { |q| q['tag']=='Estantes' && q['name'].match?(/\A#{prefix} Estante \d+\z/) }.sort_by { |q| q['pos'][2] }
    next if shelves.empty?
    start=region['z']
    if entry['kind']=='mixed'
     separator=parts.find { |q| q['name']=="#{prefix} Separador sobre cajonera" }
     start=separator['pos'][2]+separator['size'][2]
    end
    width=region['width'];clear=(width-count*t)/(count+1)
    raise "#{prefix}: no hay ancho para esos apoyos." unless clear>0
    previous=nil
    shelves.each_with_index do |shelf,level|
     y=shelf['pos'][1];back=y+shelf['size'][1]
     if previous
      y=[y,previous['pos'][1]].max
      back=[back,previous['pos'][1]+previous['size'][1]].min
     end
     height=shelf['pos'][2]-start
     raise "#{prefix}: revisá la altura y profundidad de los estantes." unless height>0 && back>y
     count.to_i.times do |k|
      x=region['x']+clear*(k+1)+t*k
      unless [previous,shelf].compact.all? { |q| x>=q['pos'][0]-0.001 && x+t<=q['pos'][0]+q['size'][0]+0.001 }
       raise "#{prefix}: un estante desplazado queda fuera de su apoyo."
      end
      if previous.nil? && (start>0.001 || p['suspended'])
       bearing=parts.any? do |q|
        next false unless q['role']=='panel'
        u,v,z=q['pos'];w,d,h=q['size']
        (z+h-start).abs<0.001 && u<=x+0.001 && u+w>=x+t-0.001 && v<=y+0.001 && v+d>=back-0.001
       end
       raise "#{prefix}: falta un piso o separador bajo el apoyo vertical." unless bearing
      end
      name="#{prefix} Apoyo vertical #{k+1} · nivel #{level+1}"
      edges=p.fetch('edge_overrides',{}).fetch(name,['y-'])
      raise "#{name}: cantos inválidos." unless edges.is_a?(Array) && (edges-%w[y- y+ z- z+]).empty?
      support={'name'=>name,'pos'=>[x,y,start],'size'=>[t,back-y,height],'thickness_axis'=>0,
       'tag'=>'Apoyos de estantes','role'=>'panel','material'=>p['material'],'edges'=>edges,'default_edges'=>['y-']}
      if parts.any? { |q| q['tag']=='Barrales' && Manufacturing.overlap?(q,support) }
       raise "#{name}: el apoyo cruza un barral."
      end
      parts<<support
     end
     previous=shelf;start=shelf['pos'][2]+shelf['size'][2]
    end
   end
  end
 end
end
