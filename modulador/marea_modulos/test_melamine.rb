require_relative 'planner'
module Marea::Modulos
 checks=0
 assert=lambda { |ok,message| raise message unless ok;checks+=1 }
 [25,30,27.5].each do |gap|
  %w[top_only between_only top_and_between].each do |location|
   base={'height'=>900,'columns'=>[{'kind'=>'drawers','drawers'=>3,'shelves'=>0,'doors'=>0,'drawer_heights'=>'*; *; 150'}]}
   [base,{'module_type'=>'infill','height'=>900,'infill_kind'=>'drawers','infill_heights'=>'*; *; 150'}].each do |config|
    original=Planner.plan(config);data=Planner.plan(config.merge('handle_style'=>'melamine','melamine_gap'=>gap,'profile_location'=>location,'hardware'=>false,'handle_length'=>'','profile_depth'=>''))
    fronts=data['parts'].select { |q| q['tag']=='Frentes de cajones' }
    fronts.each_with_index do |front,i|
     old=original['parts'].find { |q| q['name']==front['name'] };affected=location=='top_and_between'||(location=='top_only'&&i==2)||(location=='between_only'&&i<2)
     assert.call((old['size'][2]-front['size'][2]-(affected ? gap : 0)).abs<0.00001,'Wrong front height')
    end
    assert.call(data['parts'].none? { |q| q['tag']=='Perfiles de agarre' || q['tag']=='Manijas' },'Unexpected accessory')
    assert.call(data['parts'].count { |q| q['role']=='panel' }==original['parts'].count { |q| q['role']=='panel' },'Unexpected melamine part')
   end
  end
  %w[left up down].each do |direction|
   config={'columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>0,'door_swing'=>direction}]}
   original=Planner.plan(config)['parts'].find { |q| q['tag']=='Puertas' }
   data=Planner.plan(config.merge('handle_style'=>'melamine','melamine_gap'=>gap));front=data['parts'].find { |q| q['tag']=='Puertas' }
   assert.call(original['size'][2]-front['size'][2]==gap,'Door gap')
   assert.call(front['pos'][2]-original['pos'][2]==(direction=='up' ? gap : 0),'Wrong grip edge')
  end
 end
 puts "Melamine: #{checks} checks OK"
end
