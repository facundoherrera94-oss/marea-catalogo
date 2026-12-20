# encoding: UTF-8
module Marea
 module Modulos
  module MelamineL
   def self.overlap?(a,b)
    3.times.all? { |i| [a['pos'][i]+a['size'][i],b['pos'][i]+b['size'][i]].min-[a['pos'][i],b['pos'][i]].max>0.01 }
   end
   def self.add(data,front,gap,bottom)
    p=data['parameters'];t=Float(p['thickness']);depth=Planner.number(p,'melamine_l_depth',10,100)
    raise 'La reserva libre de la L debe superar el espesor de la placa.' if gap<=t
    source=p.fetch('melamine_l_material','structure');raise 'Material de L inválido.' unless %w[structure front].include?(source)
    material=p[source=='front' ? 'front_material' : 'material']
    x,y,z=front['pos'];w,ft,h=front['size'];z=-z-h if bottom
    structures=data['parts'].select { |q| q['role']=='panel' && !['Puertas','Frentes de cajones','Cajas de cajones','Fondos de cajones','Gola de melamina'].include?(q['tag']) }.map do |q|
     a=Marshal.load(Marshal.dump(q));a['pos'][2]=-a['pos'][2]-a['size'][2] if bottom;a
    end
    start_y=y+ft;end_y=start_y+depth+t;top=z+h
    # La reserva libre empieza por debajo del techo/faja real, no dentro de él.
    structures.each do |q|
     a=q['pos'];s=q['size']
     next unless a[0]<x+w/2 && a[0]+s[0]>x+w/2 && a[1]<end_y && a[1]+s[1]>start_y
     top=[top,a[2]].min if a[2]<z+h && a[2]+s[2]>=z+h-2
    end
    grip=top-gap
    raise "#{front['name']}: no queda altura para la L de melamina y el frente." if grip-z<80
    left=x;right=x+w
    structures.each do |q|
     a=q['pos'];s=q['size'];next unless s.each_with_index.min[1]==0
     next unless a[2]<top && a[2]+s[2]>grip-t && a[1]<end_y && a[1]+s[1]>start_y
     left=[left,a[0]+s[0]].max if a[0]<=left && a[0]+s[0]>left
     right=[right,a[0]].min if a[0]<right && a[0]+s[0]>=right
    end
    raise "#{front['name']}: no queda ancho para la L entre los laterales." if right-left<=t
    front['size'][2]=grip-z
    front['pos'][2]=-grip if bottom
    prefix='Gola L · '+front['name']
    specs=[['Base horizontal',[left,start_y,grip-t],[right-left,depth+t,t],['y-']],['Faja posterior',[left,start_y+depth,grip],[right-left,t,gap],['z+']]]
    specs.each do |suffix,pos,size,edges|
     pos[2]=-pos[2]-size[2] if bottom
     edges=edges.map { |edge| edge=='z+' ? 'z-' : edge } if bottom
     name=prefix+' · '+suffix
     chosen=p.fetch('edge_overrides',{}).fetch(name,edges)
     raise "Cantos inválidos para #{name}." unless chosen.is_a?(Array) && chosen.all? { |e| Planner.allowed_edges(size).include?(e) }
     part={'name'=>name,'pos'=>pos,'size'=>size,'base_pos'=>pos.dup,'base_size'=>size.dup,'tag'=>'Gola de melamina','material'=>material,'role'=>'panel','edges'=>chosen,'default_edges'=>edges}
     adjustment=p.fetch('part_adjustments',{}).fetch(name,{})
     thin=size.each_with_index.min[1]
     3.times do |i|
      extra=Float(adjustment.fetch(%w[sx sy sz][i],0));delta=Float(adjustment.fetch(%w[dx dy dz][i],0))
      raise "#{name}: el espesor se configura en el módulo." if thin==i && extra!=0
      size[i]+=extra;pos[i]+=delta
     end
     raise "#{name}: dimensiones inválidas." unless size.each_with_index.all? { |v,i| v>0.5 && v<=8000 && (i==thin || v>size[thin]) }
     data['parts'] << part
    end
   end
   def self.validate(data)
    profiles=data['parts'].select { |q| q['tag']=='Gola de melamina' }
    profiles.each do |a|
     data['parts'].each do |b|
      next if a.equal?(b) || b['role']!='panel'
      raise "#{a['name']} se cruza con #{b['name']}. Revisá el retiro, las piezas o la profundidad de agarre." if overlap?(a,b)
     end
    end
   end
  end
 end
end
