require_relative 'planner'
require_relative 'workshop'
require_relative 'templates'
require_relative 'profiles'
require 'tmpdir'
module Marea::Modulos
 def self.assert26(v,message);raise message unless v;end
 double={'category'=>'kitchen','width'=>800,'height'=>800,'depth'=>350,'suspended'=>true,'wall_brackets'=>true,'columns'=>[{'kind'=>'spaces','spaces'=>Array.new(2) { {'height'=>'*','kind'=>'shelves','shelves'=>0,'doors'=>1,'door_swing'=>'up','pistons'=>2,'door_fit'=>'overlay'} }}]}
 d=Planner.plan(double);doors=d['parts'].select { |q| q['tag']=='Puertas' }
 assert26(d['front_measures'].any? { |f| f['above_gap']==2 },'Luz de 2 mm entre frentes superpuestos')
 assert26(doors.length==2 && doors.all? { |q| q['size'][0]>q['size'][2] },'Dos puertas horizontales')
 assert26(doors.all? { |q| q['motion']['axis']==[1,0,0] && q['motion']['angle']==-90.0 } && doors.map { |q| q['motion']['id'] }.uniq.length==2,'Aperturas independientes hacia arriba')
 assert26(d['parts'].count { |q| q['tag']=='Pistones' && !q['motion']['inverse'] }==4,'Cuatro pistones comunes')
 assert26(d['manufacturing'].none? { |q| q['level']=='error' },'Alacena sin cruces')
 double['columns'][0]['spaces'][0]['height']=300;d=Planner.plan(double)
 assert26(d['parts'].select { |q| q['tag']=='Puertas' }.map { |q| q['size'][2] }.uniq.length==2,'Alturas diferentes')
 %w[blind_left blind_right l diagonal].product([false,true],['none','bar']).each do |kind,plinth,handle|
  p={'corner_type'=>kind,'width'=>kind.start_with?('blind') ? 1100 : 1000,'depth'=>kind.start_with?('blind') ? 580 : 1000,'height'=>820,'base_mode'=>'legs','top_mode'=>'rails_vertical','leg_plinth'=>plinth,'handle_style'=>handle}
  d=Planner.plan(p);errors=d['manufacturing'].select { |q| q['level']=='error' }
  assert26(errors.empty?,"#{kind} cruces: #{errors.inspect}")
  doors=d['parts'].select { |q| q['tag']=='Puertas' };assert26(doors.length==(kind=='l' ? 2 : 1),"#{kind}: puertas")
  assert26(d['parts'].select { |q| q['role']=='panel' }.all? { |q| q['size'].all? { |v| v>0 } },'Piezas positivas')
  rows=d['parts'].map.with_index { |q,i| Workshop.row(kind,i,q,d['parameters']) };assert26(Workshop.html(rows).include?('Despiece'),'Exportación')
  if %w[l diagonal].include?(kind)
   assert26(d['parts'].count { |q| q['footprint'] }==2,'Piso y estante con contorno')
   assert26(d['parts'].any? { |q| q['tag']=='Puertas' && q['rotation_z'] },'Frente girado')
  end
  Dir.mktmpdir do |dir|
   store=Profiles.new(dir);item=store.add(kind,d['parameters']);assert26(store.options(item['id'])['corner_type']==kind,'Perfil esquinero persistente')
  end
 end
 # Detectar una placa en el vacío de la L como espacio libre, y dentro del brazo como cruce.
 shape={'pos'=>[0,0,0],'size'=>[100,100,18],'footprint'=>[[0,40],[40,40],[40,0],[100,0],[100,100],[0,100]]}
 free={'pos'=>[5,5,0],'size'=>[20,20,18]};hit={'pos'=>[50,5,0],'size'=>[20,20,18]}
 assert26(!Manufacturing.overlap?(shape,free) && Manufacturing.overlap?(shape,hit),'Colisiones con vacío de L')
 puts 'Release 0.26: OK'
end
