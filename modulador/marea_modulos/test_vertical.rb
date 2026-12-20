require_relative 'planner'
require_relative 'hardware_geometry'
module Marea::Modulos
 n=0;check=lambda { |ok| raise "Vertical assertion #{n} failed" unless ok;n+=1 }
 %w[up down].each do |swing|
  [1,2].each do |leaves|
   [1,2].each do |count|
    %w[none bar gola l].each do |handle|
     c={'kind'=>'shelves','shelves'=>0,'doors'=>leaves,'drawers'=>0,'door_swing'=>swing,'pistons'=>count}
     [{ 'columns'=>[c]}, {'columns'=>[{'kind'=>'spaces','spaces'=>[c.merge('height'=>'*')]}]}, {'module_type'=>'infill','infill_swing'=>swing,'infill_doors'=>leaves,'infill_pistons'=>count}].each do |params|
      data=Planner.plan(params.merge('handle_style'=>handle));doors=data['parts'].select { |q| q['tag']=='Puertas' };pistons=data['parts'].select { |q| q['tag']=='Pistones' }
      check.call(pistons.length==leaves*count)
      doors.each do |d|
       m=d['motion'];check.call(m['axis']==[1,0,0]);check.call(m['angle']==(swing=='up' ? -90 : 90))
       free=[d['pos'][0],d['pos'][1],d['pos'][2]+(swing=='up' ? 0 : d['size'][2])]
       point=DoorHardware.rotation(free,m['pivot'],m['angle']);check.call(point[1]<free[1]);check.call((point[2]-m['pivot'][2]).abs<0.001)
      end
      pistons.each do |q|
       m=q['motion'];check.call(m['inverse']==(swing=='down'));check.call(m['id']==doors.find { |d| d['name']==m['id'] }['name'])
       [0,25,50,75,100].each do |percent|
        primitives=DoorHardware.piston_primitives(m,percent);check.call(primitives[0]['a'].each_with_index.all? { |v,i| (v+m['origin'][i]-m['fixed'][i]).abs<0.0001 });check.call(primitives[0]['b']==primitives[1]['a'])
        faces=HardwareGeometry.faces(primitives);check.call(faces.length==72);check.call(faces.flatten.all?(&:finite?))
       end
       check.call(DoorHardware.piston_primitives(m,0)==q['primitives'])
      end
      hinges=data['parts'].select { |q| q['name'].include?('Bisagra cazoleta') };check.call(hinges.length==leaves*2);check.call(hinges.all? { |q| q['primitives'][0]['kind']=='tube' })
      nohardware=Planner.plan(params.merge('hardware'=>false));check.call(nohardware['parts'].none? { |q| q['tag']=='Pistones' })
     end
    end
   end
  end
 end
 puts "Vertical doors: #{n} assertions OK"
end
