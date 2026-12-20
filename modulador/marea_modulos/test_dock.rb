require_relative 'dock_math'
module Marea::Modulos
 n=0;check=lambda { |condition,message| raise message unless condition;n+=1 }
 box=[[-10,-20,-100],[810,520,800]]
 [0,Math::PI/4,Math::PI/2,Math::PI,Math::PI*1.7].each do |ta|
  [0,Math::PI/3].each do |ma|
   %w[target keep].each do |orientation|
    [0,1,2,3].each do |turn|
     %w[start center end].each do |align|
      %w[base center top].each do |vertical|
       [0,3,25].each do |gap|
        moving={'box'=>box,'angle'=>ma,'origin'=>[55,66,77]}
        tb=[[1000,2000,300],[1800,2600,1200]]
        target={'angle'=>ta,'points'=>DockMath.corners(tb).map { |q| DockMath.rotate(q,ta) },'hit'=>DockMath.rotate([1400,2200,1200],ta),'normal'=>[0,0,1]}
        %w[left right front back plinth floor ceiling ground].each do |mode|
         p={'mode'=>mode,'orientation'=>orientation,'turns'=>turn,'align'=>align,'vertical'=>vertical,'gap'=>gap}
         pose=DockMath.pose(moving,target,p)
         points=DockMath.corners(box).map { |q| DockMath.rotate(q,pose['angle']).zip(pose['origin']).map { |a,b| a+b } }
         bb=DockMath.bounds(points.map { |q| DockMath.rotate(q,-ta) })
         actual=case mode
          when 'left';tb[0][0]-bb[1][0]
          when 'right';bb[0][0]-tb[1][0]
          when 'front';tb[0][1]-bb[1][1]
          when 'back';bb[0][1]-tb[1][1]
          when 'plinth','floor','ground';bb[0][2]-1200
          when 'ceiling';1200-bb[1][2]
         end
         check.call((actual-gap).abs<0.00001,"Wrong contact #{mode} rotation #{ta}")
         if %w[left right front back].include?(mode)
          check.call(DockMath.align(tb,bb,2,vertical).abs<0.00001,'Vertical alignment')
          axis=%w[left right].include?(mode) ? 1 : 0
          check.call(DockMath.align(tb,bb,axis,align).abs<0.00001,'Parallel alignment')
         end
        end
       end
      end
     end
    end
   end
  end
 end
 16.times do |i|
  a=i*Math::PI/8;normal=[Math.cos(a),Math.sin(a),0];target={'hit'=>[1234,2345,300],'normal'=>normal}
  %w[target keep].each do |orientation|
   moving={'box'=>box,'angle'=>0.7,'origin'=>[0,0,25]}
   pose=DockMath.pose(moving,target,{'mode'=>'wall','gap'=>7,'orientation'=>orientation})
   distances=DockMath.corners(box).map { |q| point=DockMath.rotate(q,pose['angle']).zip(pose['origin']).map { |a,b| a+b };point.zip(target['hit']).each_with_index.sum { |(v,h),j| (v-h)*normal[j] } }
   check.call((distances.min-7).abs<0.00001,'Wall penetration')
  end
 end
 puts "Dock: #{n} contact and alignment checks OK"
end
