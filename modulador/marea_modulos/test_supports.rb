require_relative 'planner'
require_relative 'placement_math'
require_relative 'templates'
p=Marea::Modulos::Planner;m=Marea::Modulos::PlacementMath
checks=0
verify=lambda { |label,ok| raise "FALLÓ: #{label}" unless ok;checks+=1 }
base={'module_type'=>'plinth','width'=>2400,'height'=>100,'depth'=>500,'plinth_cross_count'=>2,'category'=>'kitchen'}
data=p.plan(base)
verify.call('zócalo sin casco',data['parts'].length==6 && data['parts'].all? { |q| q['tag']=='Zócalos' })
[40,100,300].each do |height|
 [0,1,2,8,12].each do |n|
  parts=p.plan(base.merge('height'=>height,'plinth_cross_count'=>n))['parts']
  verify.call('cantidad',parts.length==4+n)
  parts.each { |q| verify.call('dentro de volumen',(0..2).all? { |i| q['pos'][i]>=0 && q['pos'][i]+q['size'][i]<=[2400,500,height][i]+0.001 }) }
  parts.combination(2).each do |a,b|
   verify.call('sin solapes',!(0..2).all? { |i| [a['pos'][i]+a['size'][i],b['pos'][i]+b['size'][i]].min-[a['pos'][i],b['pos'][i]].max>0.001 })
  end
 end
end
target={'width'=>2400,'height'=>100,'depth'=>500,'origin'=>[0,0,0],'angle'=>0,'parameters'=>data['parameters']}
moving={'width'=>800,'height'=>720,'depth'=>560,'parameters'=>{'module_type'=>'cabinet','base_mode'=>'none'}}
first=m.snap([2,-58,0],moving,[target],30)
verify.call('primer módulo apoyado',first && first['origin']==[0.0,-60.0,100])
second=m.snap([807,-58,0],moving,[target,first],30)
verify.call('segundo módulo contiguo',second && second['origin']==[800.0,-60.0,100])
verify.call('sin solape entre módulos',!m.overlap?(first,second))
verify.call('rechaza lugar ocupado',m.snap([350,-60,0],moving,[target,first],30).nil?)
verify.call('demasiado ancho',m.snap([0,-60,0],moving.merge('width'=>2500),[target],30).nil?)
verify.call('profundidad insuficiente',m.snap([0,-60,0],moving.merge('depth'=>500),[target],30).nil?)
[Math::PI/2,Math::PI/6].each do |angle|
 t=target.merge('angle'=>angle);xy=m.rotate(1,-59,angle)
 s=m.snap([*xy,0],moving,[t],30)
 expected=m.rotate(0,-60,angle)
 verify.call('base girada',s && s['origin'].take(2).zip(expected).all? { |a,b| (a-b).abs<0.001 } && s['origin'][2]==100)
end
leg=p.plan({'base_mode'=>'legs','leg_plinth'=>true,'leg_plinth_left'=>true,'leg_plinth_right'=>true})
verify.call('cierres laterales patas',leg['parts'].count { |q| q['tag']=='Zócalos' }==3)
legacy=p.plan({})
%w[free kitchen wardrobe].each { |c| verify.call('categoría conserva geometría',p.plan({'category'=>c})['parts']==legacy['parts']) }
store=Marea::Modulos::Templates.new('/tmp/support_templates')
stored=store.parameters(base)
verify.call('plantilla independiente',stored['module_type']=='plinth' && stored['category']=='kitchen' && p.plan(stored)['parts']==data['parts'])
verify.call('plantilla anterior',store.parameters({})['category']=='free')
puts "Supports checks: #{checks}"
