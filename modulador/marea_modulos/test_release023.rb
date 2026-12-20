require_relative 'planner'
require_relative 'profiles'
require 'tmpdir'
module Marea::Modulos
 assert=lambda { |ok,msg| raise msg unless ok }
 cfg={'category'=>'kitchen','height'=>820,'top_mode'=>'rails_vertical','base_mode'=>'legs','leg_plinth'=>true,'handle_style'=>'wood_gola','columns'=>[{'kind'=>'drawers','shelves'=>0,'doors'=>0,'drawers'=>3}]}
 data=Planner.plan(cfg)
 parts=data['parts'];fronts=parts.select { |q| q['tag']=='Frentes de cajones' }.sort_by { |q| q['pos'][2] }
 assert.call(parts.none? { |q| q['tag']=='Fajas' && q['name'].include?('delantera') },'Faja delantera eliminada')
 fronts.each_cons(2) { |a,b| assert.call((b['pos'][2]-a['pos'][2]-a['size'][2]-25).abs<0.01,'Separación final 25 mm') }
 door=Planner.plan(cfg.merge('columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>2,'drawers'=>3}]))['parts'].find { |q| q['tag']=='Puertas' }
 top=fronts.last;assert.call((top['pos'][2]+top['size'][2]-door['pos'][2]-door['size'][2]).abs<0.01,'Alineación superior con puertas')
 profiles=parts.select { |q| q['tag']=='Gola de melamina' }
 assert.call(profiles.select { |q| q['name'].include?('posterior') }.map { |q| q['size'][2] }.sort==[25,25,62],'Alturas de L independientes')
 shared=Planner.plan(cfg.merge('gola_generate'=>false,'plinth_shared'=>true))['parts']
 assert.call(shared.none? { |q| q['tag']=='Gola de melamina' },'Sin piezas de gola')
 assert.call(shared.select { |q| q['name'].start_with?('Lateral ') }.all? { |q| q['outline'] },'Conservar calados')
 assert.call(shared.count { |q| q['tag']=='Patas' }==4,'Conservar patas')
 assert.call(shared.none? { |q| q['name']=='Frente de zócalo con patas' },'Sin frente zócalo')
 %w[wood_gola euro_gola].each do |style|
  [25,30].each do |gap|
   d=Planner.plan(cfg.merge('handle_style'=>style,'gola_between_gap'=>gap,'melamine_l_between_height'=>50))
   f=d['parts'].select { |q| q['tag']=='Frentes de cajones' }.sort_by { |q| q['pos'][2] }
   f.each_cons(2) { |a,b| assert.call((b['pos'][2]-a['pos'][2]-a['size'][2]-gap).abs<0.01,'Límite final de luz') }
  end
 end
 begin
  Planner.plan(cfg.merge('gola_between_gap'=>31));raise 'Aceptó más de 30 mm'
 rescue RuntimeError => e
  raise if e.message=='Aceptó más de 30 mm'
 end
 Dir.mktmpdir do |dir|
  store=Profiles.new(dir);item=store.add('Cocina L',cfg)
  store.set_default(item['id']);again=Profiles.new(dir)
  assert.call(again.initial['handle_style']=='wood_gola','Persistencia de predeterminado')
  assert.call(again.initial['height']==cfg['height'] && again.initial['columns']==cfg['columns'],'Perfil completo desde 0.25')
  copy=store.copy(item['id'],'Copia');assert.call(copy['id']!=item['id'],'Duplicación')
  assert.call(Templates.new(dir).list.empty?,'Separación de plantillas')
 end
 puts 'Release 0.23: OK'
end
