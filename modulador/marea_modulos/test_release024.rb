require_relative 'shared_runs'
require_relative 'workshop'
module Marea::Modulos
  def self.assert_run(value,message);raise message unless value;end
  base=Planner::DEFAULTS.merge('category'=>'kitchen','height'=>820,'base_mode'=>'legs','leg_plinth'=>true,'top_mode'=>'rails_vertical','handle_style'=>'wood_gola','columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>2,'drawers'=>3}])
  drawers=base.merge('columns'=>[{'kind'=>'drawers','shelves'=>0,'doors'=>0,'drawers'=>3}])
  records=[{'x'=>0,'parameters'=>base.merge('name'=>'M1')},{'x'=>800,'parameters'=>drawers.merge('name'=>'M2')},{'x'=>1600,'parameters'=>base.merge('name'=>'M3')}]
  d=SharedRuns.plan(records,'both');parts=d['parts']
  assert_run(parts.length==7,'Dos L superiores, cuatro L intermedias y un zócalo')
  assert_run(parts.count { |q| q['size'][0]==2400 }==3,'Tres piezas continuas de 2400')
  assert_run(parts.count { |q| q['size'][0]==800 }==4,'Intermedias limitadas a cajonera')
  d['modules'].each do |m|
    assert_run(m['parts'].none? { |q| ['Gola de melamina','Perfiles de agarre'].include?(q['tag']) || q['name']=='Frente de zócalo con patas' },'Sin piezas duplicadas')
    assert_run(m['parts'].count { |q| q['tag']=='Patas' }==4,'Conservar patas')
    assert_run(m['parts'].select { |q| q['name'].start_with?('Lateral ') }.all? { |q| q['outline'] },'Calados')
  end
  second=SharedRuns.plan(d['records'].zip(d['modules']).map { |r,m| r.merge('parameters'=>m['parameters']) },'both')
  assert_run(second['parts'].map { |p| p.values_at('pos','size') }==parts.map { |p| p.values_at('pos','size') },'Regeneración idempotente')
  long=4.times.map { |i| {'x'=>i*800,'parameters'=>base.merge('name'=>"M#{i}")} }
  split=SharedRuns.plan(long,'both')['parts']
  assert_run(split.length==6 && split.all? { |q| q['size'][0]<=2600 },'División por placa')
  assert_run(split.map { |q| q['size'][0] }.sort==[800,800,800,2400,2400,2400],'Uniones en límite de módulo')
  euro=SharedRuns.plan(long.map { |r| r.merge('parameters'=>r['parameters'].merge('handle_style'=>'euro_gola')) },'gola')['parts']
  assert_run(euro.length==2 && euro.all? { |q| q['segments'].all? { |s| s[1][0]==q['size'][0] } },'Segmentos Euro cortados')
  begin
    SharedRuns.plan([records[0],records[2]],'both');raise 'Aceptó hueco'
  rescue RuntimeError=>e;raise if e.message=='Aceptó hueco';end
  board={'name'=>'=Pieza <prueba>','size'=>[800,18,100],'role'=>'panel','material'=>'Blanco','tag'=>'Zócalos','edges'=>['z+'],'outline'=>[[0,0]],'machining_note'=>'Calado'}
  row=Workshop.row('M1','1',board,base)
  assert_run(row.values_at(6,7,8,13)==[800.0,100.0,18.0,0.8],'Despiece medidas y canto')
  csv=Workshop.csv([row]);assert_run(csv.include?("'=Pieza"),'CSV evita fórmulas')
  html=Workshop.html([row],['<Advertencia>']);assert_run(html.include?('&lt;Advertencia&gt;') && html.include?('&lt;prueba&gt;'),'HTML escapado')
  puts 'Release 0.24: OK'
end
