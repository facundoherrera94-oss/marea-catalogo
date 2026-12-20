require_relative 'planner'
module Marea::Modulos
 p=Planner
 assert=lambda { |ok,msg| raise msg unless ok }
 assert.call(p::DEFAULTS.values_at('back','back_mode','drawer_depth','drawer_bottom')==[3,'overlay',500,3],'Defaults')
 [600,800,801,1200].each do |width|
  d=p.plan('width'=>width,'base_mode'=>'legs','leg_auto'=>true,'base_height'=>105)
  legs=d['parts'].select { |q| q['tag']=='Patas' }
  assert.call(legs.length==(width<=800 ? 4 : 6) && legs.all? { |q| q['size'][2]==105 },'Auto legs')
 end
 d=p.plan('height'=>700,'depth'=>350,'back_mode'=>'inset','wall_brackets'=>true,'wall_bracket_count'=>2,'suspended'=>true)
 assert.call(d['parts'].count { |q| q['tag']=='Escuadras de colgado' && q['role']=='hardware' }==2,'Brackets')
 assert.call(d['parts'].find { |q| q['tag']=='Fondos' }['size'][1]==3,'Wall back')
 ['euro_gola','wood_gola'].each do |style|
  ['between','through'].each do |span|
   ['panel','rails_vertical'].each do |top|
    ['shelves','drawers'].each do |kind|
     cfg={'depth'=>600,'height'=>900,'handle_style'=>style,'gola_span'=>span,'top_mode'=>top,'columns'=>[{'kind'=>kind,'shelves'=>0,'doors'=>2,'drawers'=>3}]}
     d=p.plan(cfg);profiles=d['parts'].select { |q| ['Gola de melamina','Perfiles de agarre'].include?(q['tag']) }
     assert.call(profiles.length==(kind=='drawers' ? 3 : 1)*(style=='wood_gola' ? 2 : 1),'Grouped profile count')
     assert.call(profiles.all? { |q| q['size'][0]==(span=='through' ? 800 : 764) },'Profile length')
     sides=d['parts'].select { |q| q['name'].start_with?('Lateral ') }
     assert.call(sides.all? { |q| !!q['outline']==(span=='through') },'Side notches')
     sides.select { |q| q['outline'] }.each do |q|
      poly=q['outline'];area=poly.each_with_index.sum { |v,i| n=poly[(i+1)%poly.size];v[0]*n[1]-n[0]*v[1] }.abs/2
      assert.call(area>0 && area<q['size'][1]*q['size'][2],'Notch area')
     end
     if kind=='drawers'
      fronts=d['dimensions'].select { |m| m['kind']=='drawer' }
      assert.call(fronts.length==3 && fronts.all? { |m| m['height']>80 },'Drawer actual dimensions')
     end
    end
   end
  end
 end
 %w[euro_gola wood_gola none].each do |style|
  d=p.plan('handle_style'=>style,'height'=>820,'base_mode'=>'legs','base_height'=>105,'top_mode'=>'rails_vertical','columns'=>[{'kind'=>'drawers','drawers'=>3,'doors'=>0,'shelves'=>0,'drawer_heights'=>'*; *; 150'}])
  boxes=d['parts'].select { |q| q['tag']=='Cajas de cajones' }
  rails=d['parts'].select { |q| q['tag']=='Fajas' }
  assert.call(boxes.all? { |q| rails.none? { |r| MelamineL.overlap?(q,r) } },'Cubiertero y fajas sin cruces')
 end
 d=p.plan('height'=>900,'handle_style'=>'wood_gola','gola_span'=>'through','columns'=>Array.new(2) { {'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>3} })
 assert.call(d['parts'].find { |q| q['name']=='División 1' }['outline'],'Internal notch')
 d=p.plan({});assert.call(d['dimensions'].count { |q| q['kind']=='clear' }==3,'Shelf gap count')
 assert.call((d['dimensions'].sum { |q| q['height'] }+36-764).abs<0.01,'Shelf gap sum')
 d=p.plan('part_adjustments'=>{'C1 Estante 1'=>{'dz'=>10}})
 gaps=d['dimensions'].select { |q| q['kind']=='clear' }
 assert.call((gaps[0]['height']-gaps[1]['height']-20).abs<0.01,'Moved shelf clearances')
 d=p.plan('front_system'=>'euro_classic','category'=>'wardrobe','depth'=>650)
 assert.call(d['parts'].count { |q| q['tag']=='Puertas corredizas' }==2,'Classic')
end
