# encoding: UTF-8
module Marea
 module Modulos
  module HardwareGeometry
   def self.faces(primitives)
    primitives.flat_map do |p|
     if p['kind']=='box'
      x,y,z=p['pos'];w,d,h=p['size']
      pts=[[x,y,z],[x+w,y,z],[x+w,y+d,z],[x,y+d,z],[x,y,z+h],[x+w,y,z+h],[x+w,y+d,z+h],[x,y+d,z+h]]
      [[3,2,1,0],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]].map { |ix| ix.map { |i| pts[i] } }
     else
      a=p['a'];b=p['b'];v=b.zip(a).map { |x,y| x-y };length=Math.sqrt(v.sum { |x| x*x })
      raise 'Herraje de longitud nula.' if length<0.001
      v=v.map { |x| x/length };helper=v[2].abs<0.9 ? [0,0,1] : [0,1,0]
      u=[v[1]*helper[2]-v[2]*helper[1],v[2]*helper[0]-v[0]*helper[2],v[0]*helper[1]-v[1]*helper[0]]
      length=Math.sqrt(u.sum { |x| x*x });u=u.map { |x| x/length }
      t=[v[1]*u[2]-v[2]*u[1],v[2]*u[0]-v[0]*u[2],v[0]*u[1]-v[1]*u[0]]
      ring=lambda { |c,r| 16.times.map { |j| angle=2*Math::PI*j/16;c.each_with_index.map { |x,i| x+r*(u[i]*Math.cos(angle)+t[i]*Math.sin(angle)) } } }
      ra=ring.call(a,p['radius']);rb=ring.call(b,p['radius'])
      faces=16.times.map { |j| k=(j+1)%16;[ra[j],ra[k],rb[k],rb[j]] }
      if p['kind']=='tube'
       ia=ring.call(a,p['inner']);ib=ring.call(b,p['inner'])
       16.times { |j| k=(j+1)%16;faces << [ia[k],ia[j],ib[j],ib[k]];faces << [ra[k],ra[j],ia[j],ia[k]];faces << [rb[j],rb[k],ib[k],ib[j]] }
      else;faces << ra.reverse;faces << rb;end
      faces
     end
    end
   end
  end
  def self.hardware_primitives(entities,primitives,model)
   HardwareGeometry.faces(primitives).each do |polygon|
    face=entities.add_face(polygon.map { |q| Geom::Point3d.new(q.map(&:mm)) })
    raise 'No se pudo dibujar el herraje.' unless face
   end
   entities.each { |e| e.layer=model.layers[0] if e.respond_to?(:layer=) }
  end
 end
end
