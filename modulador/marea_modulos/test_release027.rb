require_relative 'planner'
require_relative 'countertops'
require_relative 'workshop'
module Marea::Modulos
 def self.assert27(v,msg);raise msg unless v;end
 def self.reject27(msg)
  begin;yield;rescue StandardError;return;end
  raise msg
 end
 drawers={'kind'=>'drawers','drawers'=>3,'doors'=>0,'shelves'=>0}
 [350,400,450,500,550,580].zip([250,300,350,400,450,500]).each do |depth,expected|
  data=Planner.plan('depth'=>depth,'columns'=>[drawers])
  assert27(data['drawer_lengths'].map { |q| q['length'] }.uniq==[expected],'Selección automática')
  assert27(data['manufacturing'].none? { |q| q['level']=='error' },'Cajones sin cruces')
  assert27(data['parts'].select { |q| q['tag']=='Frentes de cajones' }.all? { |q| q['motion']['vector'][1]==-expected*0.8 },'Recorrido según longitud real')
 end
 data=Planner.plan('depth'=>500,'drawer_rear_gap'=>20,'columns'=>[drawers])
 assert27(data['drawer_lengths'].all? { |q| q['length']==450 },'500 total con 20 atrás admite 450')
 reject27('No rechaza si ni 250 entra') { Planner.plan('depth'=>300,'columns'=>[drawers]) }
 reject27('No valida modo manual') { Planner.plan('depth'=>500,'drawer_auto'=>false,'drawer_depth'=>500,'columns'=>[drawers]) }
 d=Planner.plan('depth'=>700,'front_system'=>'euro_classic','width'=>1800,'columns'=>[drawers])
 kit=Production.assembly_parts(d).select { |q| q['tag']=='Kits corredizos' }
 assert27(kit.length==1 && kit[0]['assembly'].length>10,'Classic agrupado en kit')
 assert27(Production.assembly_parts(d).none? { |q| ['Perfiles Classic','Herrajes Classic'].include?(q['tag']) },'No duplica kit e individuales')
 row=Workshop.row('M1','1',kit[0],d['parameters']);assert27(Workshop.hardware_rows([row])[0][16]=='kit','Unidad kit exportada')
 slide=data['parts'].find { |q| q['name'].start_with?('Corredera ') }
 assert27(Production.purchase(slide)==['Corredera Euro 450 mm · par',2],'Embalaje OCL par')
 cap=Planner.plan('height'=>800,'top_mode'=>'rails','cap_enabled'=>true)
 assert27(cap['parameters']['height']==800 && cap['parts'].find { |q| q['name']=='Lateral izquierdo' }['size'][2]==782,'Tapa dentro de altura total')
 screws=cap['parts'].select { |q| q['name'].start_with?('Tornillo fijación tapa') }
 assert27(screws.length>=4 && screws.all? { |q| q['pos'][2]+q['size'][2]<=796 },'Fijación inferior sin atravesar tapa')
 assert27(cap['manufacturing'].none? { |q| q['level']=='error' },'Tapa sin cruces')
 reject27('Tapa sobre otro tipo de techo') { Planner.plan('cap_enabled'=>true) }
 off=Planner.plan('screws_enabled'=>false);assert27(off['parts'].none? { |q| q['tag']=='Tornillería' },'Desactivar tornillería')
 assert27(data['parts'].any? { |q| q['tag']=='Tornillería' && q['motion'] },'Tornillos de cajón acompañan apertura')
 q=Planner.plan('width'=>800,'height'=>820,'depth'=>580,'base_mode'=>'legs','top_mode'=>'rails_vertical')['parameters']
 records=[{'x'=>0,'y'=>0,'z'=>0,'angle'=>0,'parameters'=>q}]
 counter=Countertops.plan(records,'sink_enabled'=>true)
 assert27(counter['parts'][0]['holes'].length==1,'Mesada calada')
 moved=Countertops.plan(records,'sink_enabled'=>true,'sink_x'=>420)
 assert27(moved['parts'][0]['holes'].length==1 && moved['parts'][0]['holes']!=counter['parts'][0]['holes'],'Mover reemplaza único hueco')
 reject27('Calado al borde aceptado') { Countertops.plan(records,'sink_enabled'=>true,'sink_x'=>200) }
 assert27(Countertops.plan(records,'sink_enabled'=>false)['parts'][0]['holes'].empty?,'Quitar bacha cierra hueco')
 assert27(Countertops.plan(records,'toe_kick'=>true)['parts'].any? { |q| q['tag']=='Zócalos' },'Zócalo faltante')
 existing=Marshal.load(Marshal.dump(records));existing[0]['parameters']['leg_plinth']=true
 assert27(Countertops.plan(existing,'toe_kick'=>true)['parts'].none? { |q| q['tag']=='Zócalos' },'No duplicar zócalo individual')
 # Planta U: fondo de 2400 y dos laterales de 1500, rotados hacia el vacío.
 back=q.merge('width'=>2400);leg=q.merge('width'=>1500)
 u=[{'x'=>0,'y'=>0,'angle'=>0,'parameters'=>back},{'x'=>0,'y'=>0,'angle'=>-90,'parameters'=>leg},{'x'=>2400,'y'=>-1500,'angle'=>90,'parameters'=>leg}]
 ud=Countertops.plan(u)
 assert27(ud['outline'].length>=8 && !Countertops.inside?([1200,-800],ud['outline']),'U no rellena vacío')
 reject27('Islas separadas') { Countertops.plan(records+[records[0].merge('x'=>2000)]) }
 reject27('Distinto nivel') { Countertops.plan(records+[records[0].merge('x'=>800,'z'=>10)]) }
 reject27('Giro arbitrario') { Countertops.plan([records[0].merge('angle'=>45)]) }
 puts 'Release 0.27: correderas, kits, tapa, tornillos, mesadas U, calado y movimiento OK'
end
