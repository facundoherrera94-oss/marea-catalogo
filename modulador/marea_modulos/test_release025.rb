require_relative 'planner'
require_relative 'profiles'
require_relative 'shared_runs'
require_relative 'workshop'
require 'tmpdir'
module Marea::Modulos
 def self.assert25(value,message);raise message unless value;end
 base=Planner::DEFAULTS.merge('name'=>'Cocina','category'=>'kitchen','height'=>820,'top_mode'=>'rails_vertical','handle_style'=>'wood_gola','gola_span'=>'through','base_mode'=>'legs','columns'=>[{'kind'=>'drawers','shelves'=>0,'doors'=>0,'drawers'=>3}])
 data=Planner.plan(base)
 upper=data['parts'].select { |q| q['tag']=='Gola de melamina' }.max_by { |q| q['pos'][2]+q['size'][2] }
 assert25((upper['pos'][2]+upper['size'][2]-820).abs<0.01,'L llega al borde superior')
 side=data['parts'].find { |q| q['name']=='Lateral izquierdo' }
 spans=Manufacturing.solids(side);top=spans.max_by { |q| q['pos'][2]+q['size'][2] }
 assert25(top['pos'][1]>side['pos'][1],'Sin pestaña de lateral sobre el calado')
 assert25(data['manufacturing'].none? { |q| q['level']=='error' },'L y calados sin falso cruce')
 roof=Planner.plan(base.merge('top_mode'=>'panel'))
 top_l=roof['parts'].select { |q| q['tag']=='Gola de melamina' }.map { |q| q['pos'][2]+q['size'][2] }.max
 assert25(top_l==802,'Respeta techo de 18 mm')
 fronts=data['front_measures'].sort_by { |q| q['name'] }
 assert25(fronts.size==3 && fronts.count { |f| (f['above_gap'].to_f-25).abs<0.01 }==2,'Luces reales entre cajones')
 doors=Planner.plan({'columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>2,'drawers'=>3}]})['front_measures']
 assert25(doors.length==2 && doors.any? { |f| f['right_gap']==2 },'Luz horizontal de puertas')
 adjusted=Planner.plan('part_adjustments'=>{'C1 Estante 1'=>{'dz'=>-250}})
 assert25(adjusted['manufacturing'].any? { |q| q['code']=='collision' },'Detecta cruce de estante')
 begin;Manufacturing.ensure_valid!(adjusted);raise 'Aceptó cruce';rescue RuntimeError=>e;raise if e.message=='Aceptó cruce';end
 # Contorno con calado profundo y pestaña superior débil.
 weak={'name'=>'Lateral','role'=>'panel','tag'=>'Estructura','pos'=>[0,0,0],'size'=>[18,100,200],'outline'=>Gola.outline([18,100,200],[[100,195,60]])}
 checks=Manufacturing.inspect({'parameters'=>base,'parts'=>[weak]})
 assert25(checks.any? { |q| q['code']=='weak_side' } && checks.any? { |q| q['code']=='thin_bridge' },'Avisos por calado débil')
 low={'name'=>'C1 Cajón 1 Lateral I','role'=>'panel','tag'=>'Cajas de cajones','pos'=>[0,0,0],'size'=>[18,500,55]}
 slide={'name'=>'Corredera Euro 600 mm I','role'=>'hardware','tag'=>'Herrajes','pos'=>[0,20,0],'size'=>[13,600,12]}
 checks=Manufacturing.inspect({'parameters'=>base,'parts'=>[low,slide]})
 assert25(checks.any? { |q| q['code']=='low_drawer' } && checks.any? { |q| q['code']=='slide_depth' },'Caja baja y corredera')
 Dir.mktmpdir do |dir|
  config=base.merge('width'=>900,'edge_overrides'=>{'Lateral izquierdo'=>['y-']},'part_adjustments'=>{'Faja de canto trasera'=>{'dy'=>-5}})
  store=Profiles.new(dir);item=store.add('Completo',config);store.set_default(item['id']);got=Profiles.new(dir).initial
  config.each { |k,v| assert25(got[k]==v,"Perfil completo: #{k}") }
 end
 rows=[]
 make=lambda do |name,tag='Herrajes',size=[35,25,35]|
  Workshop.row('M1','ref',{'name'=>name,'role'=>'hardware','tag'=>tag,'material'=>name,'size'=>size},base)
 end
 4.times { rows<<make.call('Bisagra cazoleta Euro · esquemática') }
 %w[I D I D I D].each { |side| rows<<make.call("Corredera Euro 500 mm #{side} · esquemática",'Herrajes',[13,500,12]) }
 2.times do |i|
  rows<<make.call("C1 Puerta 1 · Pistón común Euro #{i+1} · esquemático",'Pistones',[14,80,200+i*20])
  rows<<make.call("C2 Puerta 1 · Pistón de fuerza inversa Euro #{i+1} · esquemático",'Pistones',[14,80,150+i*20])
 end
 rows<<make.call('Manija Euro Negro 128 × 25 horizontal · esquemática','Manijas',[128,25,10])
 rows<<make.call('Manija Euro Negro 128 × 25 vertical · esquemática','Manijas',[10,25,128])
 grouped=Workshop.hardware_rows(rows)
 assert25(grouped.find { |r| r[2].start_with?('Bisagra') }[5]==4,'Bisagras agrupadas')
 rail=grouped.find { |r| r[2].start_with?('Corredera') };assert25(rail[5]==3 && rail[16]=='par','Correderas por pares')
 assert25(grouped.count { |r| r[2].start_with?('Pistón') && r[5]==2 }==2,'Pistones separados por tipo')
 assert25(grouped.find { |r| r[2].start_with?('Manija') }[5]==2,'Misma manija en dos orientaciones')
 odd=Workshop.hardware_rows([make.call('Corredera Euro 500 mm I · esquemática','Herrajes',[13,500,12])])
 assert25(odd[0][16]=='unidad' && odd[0][15].include?('Falta'),'Corredera incompleta no se cuenta como par')
 html=Workshop.html(rows);assert25(html.include?('Herrajes agrupados para compra'),'Informe agrupado')
 puts 'Release 0.25: OK'
end
