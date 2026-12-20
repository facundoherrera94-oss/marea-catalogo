require_relative 'planner'
module Marea::Modulos
 checks=0;assert=lambda { |ok,msg| raise msg unless ok;checks+=1 }
 [60,80,100].each do |rail|
  d=Planner.plan({'top_mode'=>'rails_vertical','rail_width'=>rail})
  f=d['parts'].select { |q| q['tag']=='Fajas' }
  assert.call(f.length==2,'Two rails');assert.call(f.all? { |q| q['size']==[764,18,rail] && q['pos'][2]==800-rail },'On edge dimensions')
  assert.call(f[0]['pos'][1]==20 && f[1]['pos'][1]==464,'Front and back')
  d['parts'].select { |q| q['name'].include?('Estante') }.each { |q| assert.call(q['pos'][2]+q['size'][2]<=800-rail,'Shelf crosses rail') }
 end
 %w[panel rails rails_vertical none].each do |top|
  [25,30].each do |gap|
   config={'top_mode'=>top,'handle_style'=>'melamine_l','melamine_gap'=>gap,'columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>2,'drawers'=>0}]}
   data=Planner.plan(config);profiles=data['parts'].select { |q| q['tag']=='Gola de melamina' }
   assert.call(profiles.length==4,'Two pieces per door');assert.call(profiles.all? { |q| q['role']=='panel' && q['size'].min==18 && !q['motion'] },'Fixed board components')
   MelamineL.validate(data)
  end
 end
 %w[top_and_between top_only between_only].each do |loc|
  d=Planner.plan({'height'=>900,'handle_style'=>'melamine_l','profile_location'=>loc,'columns'=>[{'kind'=>'drawers','drawers'=>3,'doors'=>0,'shelves'=>0,'drawer_heights'=>'*; *; 150'}]})
  assert.call(d['parts'].count { |q| q['tag']=='Gola de melamina' }=={'top_only'=>2,'between_only'=>4,'top_and_between'=>6}[loc],'Drawer L count')
 end
 %w[up down].each do |direction|
  d=Planner.plan({'handle_style'=>'melamine_l','columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>0,'door_swing'=>direction}]});MelamineL.validate(d)
 end
 puts "L and rails: #{checks} checks OK"
end
