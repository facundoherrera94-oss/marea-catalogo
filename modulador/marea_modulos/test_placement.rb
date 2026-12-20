require_relative 'placement_math'
module Marea
  module Modulos
    def self.check_placement_math
      m=PlacementMath;n=0
      check=lambda { |label,value| raise "FALLÓ: #{label}" unless value;n+=1 }
      target={'origin'=>[100,200,0],'angle'=>0.0,'width'=>800.0,'depth'=>500.0,'height'=>800.0}
      moving={'width'=>600.0,'depth'=>400.0,'height'=>700.0}
      snap=m.snap([905,205,0],moving,[target],30)
      check.call('encastre derecha',snap && snap['origin']==[900.0,200.0,0])
      check.call('contacto sin solape',!m.overlap?(snap,target))
      check.call('fuera de alcance',m.snap([1900,1900,0],moving,[target],30).nil?)
      check.call('alturas distintas',m.snap([905,205,500],moving,[target],30).nil?)
      occupied=moving.merge('origin'=>[900,200,0],'angle'=>0)
      check.call('no imantar sobre otro',m.snap([905,205,0],moving,[target,occupied],30).nil?)
      check.call('intersección real',m.overlap?(moving.merge('origin'=>[300,300,0],'angle'=>0),target))
      check.call('separación vertical',!m.overlap?(moving.merge('origin'=>[300,300,900],'angle'=>0),target))
      [0,Math::PI/2,Math::PI,Math::PI/6,-Math::PI/4].each do |a|
        t=target.merge('angle'=>a)
        4.times do |turn|
          relative=turn*Math::PI/2
          points=m.corners(moving.merge('origin'=>[0,0,0],'angle'=>relative))
          minx=points.map(&:first).min;maxx=points.map(&:first).max;miny=points.map(&:last).min;maxy=points.map(&:last).max
          [[800-minx,-miny],[-maxx,-miny],[-minx,-maxy],[-minx,500-miny]].each do |x,y|
            dx,dy=m.rotate(x,y,a);expected=[100+dx,200+dy,0]
            pose=m.snap([expected[0]+1,expected[1]+1,0],moving,[t],10,turn)
            check.call('rotación encastra',pose && pose['origin'].zip(expected).all? { |u,v| (u-v).abs<0.001 })
            check.call('rotación sin choque',!m.overlap?(pose,t))
          end
        end
      end
      n
    end
  end
end
