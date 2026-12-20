# encoding: UTF-8
module Marea
  module Modulos
    module WallSnap
      def self.pose(hit,normal,moving,extents,elevation,turns)
        nx,ny=normal;length=Math.hypot(nx,ny);return nil if length<0.001
        nx/=length;ny/=length
        # Y local apunta al muro; X local recorre su cara.
        angle=Math.atan2(nx,-ny)+turns*Math::PI/2
        xmin,ymin,xmax,ymax=extents
        points=[[xmin,ymin],[xmax,ymin],[xmax,ymax],[xmin,ymax]].map { |x,y| PlacementMath.rotate(x,y,angle) }
        tx=-ny;ty=nx
        minimum=points.map { |x,y| x*nx+y*ny }.min
        along=points.map { |x,y| x*tx+y*ty }.sum/4
        moving.merge('origin'=>[hit[0]-nx*minimum-tx*along,hit[1]-ny*minimum-ty*along,elevation],
          'angle'=>angle,'wall'=>true,'label'=>'Cara vertical · pared/componente')
      end
      def self.pick(model,ray,moving,parts,elevation,turns,item=nil)
        hit=model.raytest(ray,true);return nil unless hit
        point,path=hit;return nil if path.include?(item)
        return nil if path.any? { |e| e.get_attribute(DICT,'module',false) }
        face=path.last;return nil unless face.is_a?(Sketchup::Face)
        tr=Geom::Transformation.new
        path[0...-1].each { |e| tr=tr*e.transformation if e.respond_to?(:transformation) }
        vertices=face.outer_loop.vertices.map { |v| v.position.transform(tr) }
        normal=nil
        vertices.drop(1).each_cons(2) do |a,b|
          candidate=(a-vertices[0]).cross(b-vertices[0])
          if candidate.length>0.000001;normal=candidate;break;end
        end
        return nil unless normal
        normal.normalize!
        return nil if normal.z.abs>0.01
        normal.reverse! if normal.dot(ray[1])>0
        extents=[parts.map { |p| p['pos'][0] }.min,parts.map { |p| p['pos'][1] }.min,
          parts.map { |p| p['pos'][0]+p['size'][0] }.max,parts.map { |p| p['pos'][1]+p['size'][1] }.max]
        pose(point.to_a.map(&:to_mm),normal.to_a.take(2),moving,extents,elevation,turns)
      end
    end
  end
end
