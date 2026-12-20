# encoding: UTF-8
module Marea
 module Modulos
  module DockMath
   MODES=%w[auto left right front back plinth floor ground ceiling wall].freeze
   def self.rotate(p,a)
    c=Math.cos(a);s=Math.sin(a);[p[0]*c-p[1]*s,p[0]*s+p[1]*c,p[2]]
   end
   def self.corners(box)
    lo,hi=box
    [lo[2],hi[2]].flat_map { |z| [[lo[0],lo[1],z],[hi[0],lo[1],z],[hi[0],hi[1],z],[lo[0],hi[1],z]] }
   end
   def self.bounds(points);[3.times.map { |i| points.map { |p| p[i] }.min },3.times.map { |i| points.map { |p| p[i] }.max }];end
   def self.contact(parts)
    selected=parts.select { |p| p['role']=='panel' || p['tag']=='Patas' }
    raise 'El módulo no contiene piezas para calcular el apoyo.' if selected.empty?
    bounds(selected.flat_map { |p| corners([p['pos'],p['pos'].zip(p['size']).map { |a,b| a+b }]) })
   end
   def self.options(input)
    p={'mode'=>'right','align'=>'start','vertical'=>'base','orientation'=>'target','gap'=>0,'along'=>0,'height_offset'=>0,'turns'=>0,'scope'=>'whole'}.merge(input)
    raise 'Modo de imán inválido.' unless MODES.include?(p['mode'])
    raise 'Alineación inválida.' unless %w[start center end].include?(p['align']) && %w[base center top].include?(p['vertical']) && %w[target keep].include?(p['orientation']) && %w[whole inner].include?(p['scope'])
    %w[gap along height_offset turns].each { |key| p[key]=Float(p[key]);raise "#{key}: ingresá un número válido." unless p[key].finite? && p[key].abs<=1_000_000 }
    raise 'La separación no puede ser negativa.' if p['gap']<0
    p
   end
   def self.align(a,b,axis,key)
    case key;when 'start','base';a[0][axis]-b[0][axis];when 'end','top';a[1][axis]-b[1][axis];else;(a[0][axis]+a[1][axis]-b[0][axis]-b[1][axis])/2;end
   end
   def self.auto_mode(target)
    normal=target['normal']
    raise 'Apuntá a una cara horizontal o vertical del destino.' unless normal
    return normal[2]>0 ? 'floor' : 'ceiling' if normal[2].abs>0.999
    raise 'La cara está inclinada. Elegí otra cara horizontal o vertical.' unless normal[2].abs<0.001
    if target['points'] && target['angle']
     n=rotate(normal,-target['angle'])
     return n[0]>0 ? 'right' : 'left' if n[0].abs>0.999
     return n[1]>0 ? 'back' : 'front' if n[1].abs>0.999
    end
    'wall'
   end
   def self.pose(moving,target,input)
    p=options(input);mode=p['mode'];gap=p['gap'];hit=target['hit'];normal=target['normal']
    mode=auto_mode(target) if mode=='auto'
    angle=(p['orientation']=='target' ? target.fetch('angle',moving['angle']) : moving['angle'])+p['turns']*Math::PI/2
    if mode=='wall'
     raise 'Apuntá a una cara vertical de la pared o componente.' unless normal && normal[2].abs<0.001
     nx,ny=normal.take(2);length=Math.hypot(nx,ny);nx/=length;ny/=length
     angle=Math.atan2(nx,-ny)+p['turns']*Math::PI/2 if p['orientation']=='target'
     points=corners(moving['box']).map { |q| rotate(q,angle) };tx=-ny;ty=nx
     minimum=points.map { |q| q[0]*nx+q[1]*ny }.min
     along=points.map { |q| q[0]*tx+q[1]*ty }.sum/points.length
     origin=[hit[0]+nx*(gap-minimum)+tx*(p['along']-along),hit[1]+ny*(gap-minimum)+ty*(p['along']-along),moving['origin'][2]+p['height_offset']]
    elsif %w[floor ground ceiling].include?(mode)
     raise 'Apuntá a una cara horizontal del piso o techo.' unless normal && normal[2].abs>0.999
     box=bounds(corners(moving['box']).map { |q| rotate(q,angle) })
     origin=[hit[0]-(box[0][0]+box[1][0])/2+p['along'],hit[1]-(box[0][1]+box[1][1])/2,mode=='ceiling' ? hit[2]-gap-box[1][2] : hit[2]+gap-box[0][2]]
    else
     raise 'Elegí un grupo o componente como destino.' unless target['points'] && target['angle']
     ta=target['angle'];a=bounds(target['points'].map { |q| rotate(q,-ta) });b=bounds(corners(moving['box']).map { |q| rotate(q,angle-ta) });hp=rotate(hit,-ta)
     origin=[0,0,align(a,b,2,p['vertical'])+p['height_offset']]
     case mode
     when 'left','right'
      origin[0]=mode=='left' ? a[0][0]-gap-b[1][0] : a[1][0]+gap-b[0][0]
      origin[1]=align(a,b,1,p['align'])+p['along']
     when 'front','back'
      origin[1]=mode=='front' ? a[0][1]-gap-b[1][1] : a[1][1]+gap-b[0][1]
      origin[0]=align(a,b,0,p['align'])+p['along']
     when 'plinth'
      origin[0]=hp[0]-(b[0][0]+b[1][0])/2+p['along']
      origin[1]=align(a,b,1,p['align']);origin[2]=a[1][2]+gap-b[0][2]
     end
     origin=rotate(origin,ta)
    end
    {'origin'=>origin,'angle'=>angle}
   end
  end
 end
end
