# encoding: UTF-8
# Ejecutar con Ruby: ruby test_planner.rb (no necesita SketchUp).
require_relative 'planner'
P=Marea::Modulos::Planner
CHECKS=[]
def assert(label, condition)
  raise "FALLÓ: #{label}" unless condition
  CHECKS << label
end
def reject(label, input)
  begin
    P.plan(input)
  rescue StandardError
    CHECKS << label
    return
  end
  raise "FALLÓ: #{label}: se aceptó entrada inválida"
end
def columns(kind, n=1)
  Array.new(n) { {'kind'=>kind,'shelves'=>2,'doors'=>kind=='shelves' ? 2 : 0,'drawers'=>3} }
end
base=P.plan({})
pieces=base['parts']
assert('Ejemplo: 9 placas y 4 accesorios',pieces.count { |p| p['role']=='panel' }==9 && pieces.count { |p| p['role']=='hardware' }==4)
assert('Lateral incluye reserva de frente',pieces.find { |p| p['name']=='Lateral izquierdo' }['size']==[18.0,480.0,800.0])
assert('Puerta superpuesta 397 x 796',pieces.find { |p| p['name']=='C1 Puerta 1' }['size']==[397.0,18.0,796.0])
assert('Estante 764 x 442',pieces.find { |p| p['name']=='C1 Estante 1' }['size']==[764.0,442.0,18.0])
big=P.plan({'width'=>1000})['parts']
assert('Redimensionar mantiene espesor',big.find { |p| p['name']=='C1 Estante 1' }['size']==[964.0,442.0,18.0])
assert('Defaults no mutados',P::DEFAULTS['width']==800)
open_cols=columns('shelves');open_cols[0]['doors']=0
open_parts=P.plan({'columns'=>open_cols,'back'=>0})['parts']
assert('Sin fondo',open_parts.none? { |p| p['name']=='Fondo embutido' })
assert('Abierto ocupa toda la profundidad',open_parts.first['size'][1]==500)
drawers=P.plan({'columns'=>columns('drawers')})['parts']
assert('3 cajones = 6 correderas individuales',drawers.count { |p| p['name'].start_with?('Corredera') }==6)
assert('3 cajones = 18 piezas de cajones',drawers.count { |p| p['name'].start_with?('C1 Cajón') }==18)
assert('Hardware desactivable',P.plan({'hardware'=>false})['parts'].none? { |p| p['role']=='hardware' })
reject('Rechaza ancho insuficiente',{'width'=>200,'columns'=>columns('shelves',3)})
reject('Rechaza cajón más profundo que interior',{'depth'=>300,'columns'=>columns('drawers')})
reject('Rechaza cantidad fraccionaria',{'columns'=>[{'kind'=>'shelves','shelves'=>1.5,'doors'=>0,'drawers'=>3}]})
reject('Rechaza dimensiones no finitas',{'width'=>Float::NAN})
reject('Rechaza cajas sin espacio útil',{'height'=>200,'columns'=>columns('drawers')})
# Verifica que todos los paneles entren en el volumen exterior y no se solapen.
scenarios=[{}, {'width'=>1200,'height'=>2100,'depth'=>600,'columns'=>columns('shelves',3)}, {'columns'=>columns('drawers')}, {'width'=>1200,'columns'=>[columns('drawers')[0],columns('shelves')[0]]}, {'back'=>0,'columns'=>open_cols}]
scenarios.each_with_index do |input,i|
  plan=P.plan(input); p=plan['parameters']; panels=plan['parts'].select { |v| v['role']=='panel' }
  limits=%w[width depth height].map { |k| p[k].to_f }
  panels.each do |part|
    assert("Volumen #{i} #{part['name']}",(0..2).all? { |a| part['pos'][a]>=-0.001 && part['pos'][a]+part['size'][a]<=limits[a]+0.001 })
  end
  panels.combination(2).each do |a,b|
    overlap=(0..2).all? { |axis| [a['pos'][axis]+a['size'][axis],b['pos'][axis]+b['size'][axis]].min - [a['pos'][axis],b['pos'][axis]].max > 0.001 }
    assert("Sin intersección #{i} #{a['name']} / #{b['name']}",!overlap)
  end
end
puts "OK: #{CHECKS.length} verificaciones geométricas y de validación."

mix={'kind'=>'mixed','shelves'=>2,'doors'=>2,'drawers'=>3,'width'=>400,'drawer_zone'=>700,'drawer_heights'=>'180; 220; *'}
configs=[{'width'=>1200,'height'=>2000,'columns'=>[mix,columns('shelves')[0]]}, {'width'=>1000,'height'=>1600,'columns'=>[mix.merge('width'=>0,'doors'=>0,'drawer_zone'=>650)]}, {'height'=>1000,'columns'=>[columns('drawers')[0].merge('drawer_heights'=>'180; 300; *')]}]
configs.each_with_index do |cfg,i|
  result=P.plan(cfg); panels=result['parts'].select { |v| v['role']=='panel' }
  bounds=%w[width depth height].map { |k| result['parameters'][k].to_f }
  panels.each { |v| assert("Nuevo volumen #{i} #{v['name']}",(0..2).all? { |a| v['pos'][a]>=0 && v['pos'][a]+v['size'][a]<=bounds[a]+0.01 }) }
  panels.combination(2).each do |a,b|
    overlap=(0..2).all? { |k| [a['pos'][k]+a['size'][k],b['pos'][k]+b['size'][k]].min-[a['pos'][k],b['pos'][k]].max>0.001 }
    assert("Nuevo sin solape #{i} #{a['name']} #{b['name']}",!overlap)
  end
end
r=P.plan(configs[0])['parts']
assert('Ancho de columna 400',r.find { |v| v['name']=='C1 Estante 1' }['size'][0]==400)
assert('Resto automático 746',r.find { |v| v['name']=='C2 Estante 1' }['size'][0]==746)
assert('Primer frente 180',r.find { |v| v['name']=='C1 Cajón 1 Frente' }['size'][2]==180)
assert('Frente restante 293',r.find { |v| v['name']=='C1 Cajón 3 Frente' }['size'][2]==293)
assert('Puerta sobre separador',r.find { |v| v['name']=='C1 Puerta 1' }['pos'][2]==701)
reject('Anchos excedidos',{'columns'=>[columns('shelves')[0].merge('width'=>900)]})
reject('Alturas no suman',{'columns'=>[columns('drawers')[0].merge('drawer_heights'=>'100;100;100')]})

reject('Separador fuera de alto',{'columns'=>[mix.merge('drawer_zone'=>900)]})

def fronts(spec, options={})
  cfg={'columns'=>[columns('drawers')[0].merge('drawer_heights'=>spec)]}.merge(options)
  P.plan(cfg)['parts'].select { |p| p['tag']=='Frentes de cajones' }.map { |p| p['size'][2] }
end
assert('Cubiertero arriba, dos iguales abajo',fronts('*; *; 150')==[321.0,321.0,150.0])
assert('Estrellas en posiciones diferentes',fronts('*; 150; *')==[321.0,150.0,321.0])
assert('Tres estrellas iguales',fronts('*; *; *')==[264.0,264.0,264.0])
assert('Tres frentes distintos',fronts('180; 250; 362')==[180.0,250.0,362.0])
assert('Redimensionar conserva el cubiertero',fronts('*; *; 150',{'height'=>900})==[371.0,371.0,150.0])
reject('Sin resto para estrellas',{'columns'=>[columns('drawers')[0].merge('drawer_heights'=>'900;*;*')]})
reject('Número de entradas incorrecto',{'columns'=>[columns('drawers')[0].merge('drawer_heights'=>'*;150')]})
assert('Mixto con dos estrellas',fronts('',{'height'=>2000,'columns'=>[mix.merge('width'=>0,'drawer_heights'=>'*;*;150') ]})==[271.5,271.5,150.0])

# Construcción 0.3: dimensiones independientes conocidas y combinaciones.
def piece(cfg,name)
  P.plan(cfg)['parts'].find { |v| v['name']==name }
end
assert('Base incluida en alto total',piece({'height'=>850,'base_mode'=>'plinth'},'Lateral izquierdo')['size'][2]==750)
assert('Piso elevado 100',piece({'base_mode'=>'plinth'},'Piso')['pos'][2]==100)
assert('Fondo sobrepuesto de ancho total',piece({'back_mode'=>'overlay'},'Fondo sobrepuesto')['size']==[800.0,18.0,800.0])
assert('Sobrepuesto acorta profundidad del casco',piece({'back_mode'=>'overlay'},'Lateral izquierdo')['size']==[18.0,462.0,800.0])
assert('Techo cubriendo ancho total',piece({'top_fit'=>'over'},'Techo')['size'][0]==800)
assert('Techo cubriendo acorta lateral',piece({'top_fit'=>'over'},'Lateral izquierdo')['size'][2]==782)
assert('Piso debajo de laterales',piece({'bottom_mode'=>'over'},'Lateral izquierdo')['pos'][2]==18)
assert('Sin lateral libera 18 mm',piece({'left_side'=>false},'C1 Estante 1')['size'][0]==782)
assert('Sin techo libera alto del fondo',piece({'top_mode'=>'none'},'Fondo embutido')['size'][2]==782)
assert('Dos fajas y no techo',P.plan({'top_mode'=>'rails'})['parts'].count { |v| v['tag']=='Fajas' }==2 && piece({'top_mode'=>'rails'},'Techo').nil?)
assert('Zócalo cuatro placas',P.plan({'base_mode'=>'plinth'})['parts'].count { |v| v['tag']=='Zócalos' }==4)
[4,6,8].each do |n|
  parts=P.plan({'base_mode'=>'legs','leg_count'=>n})['parts']
  assert("Cuenta #{n} patas",parts.count { |v| v['tag']=='Patas' }==n)
  assert('Patas son accesorios',parts.select { |v| v['tag']=='Patas' }.all? { |v| v['role']=='hardware' })
end
assert('Patas sin accesorios omitidas',P.plan({'base_mode'=>'legs','hardware'=>false})['parts'].none? { |v| v['tag']=='Patas' })
reject('Base exige piso',{'base_mode'=>'plinth','bottom_mode'=>'none'})
reject('Rechaza fajas superpuestas',{'depth'=>180,'top_mode'=>'rails','rail_width'=>80})
reject('Rechaza cantidad de patas impar',{'base_mode'=>'legs','leg_count'=>5})
reject('Rechaza patas fuera del casco',{'base_mode'=>'legs','leg_setback'=>260})
reject('Rechaza zócalo sin espacio',{'base_mode'=>'plinth','base_setback'=>460})
# Todas las combinaciones de unión y fondo, más omisiones, base y columna mixta.
configurations=[]
%w[inset overlay none].product(%w[panel rails none],%w[between over],%w[between over]).each do |back,top,fit,bottom|
  configurations << {'back_mode'=>back,'top_mode'=>top,'top_fit'=>fit,'bottom_mode'=>bottom}
end
[false,true].product([false,true]).each do |left,right|
  configurations << {'left_side'=>left,'right_side'=>right,'top_mode'=>'none','bottom_mode'=>'none','columns'=>[columns('shelves')[0].merge('doors'=>0)]}
end
%w[plinth legs].product(%w[inset overlay none]).each do |base,back|
  configurations << {'base_mode'=>base,'leg_plinth'=>true,'back_mode'=>back,'top_mode'=>'rails','height'=>2000,'width'=>1200,'columns'=>[mix.merge('width'=>400,'drawer_heights'=>'*;*;150'),columns('shelves')[0]]}
end
configurations.each_with_index do |cfg,i|
  data=P.plan(cfg)
  # Include feet to check the front cover never intersects them.
  shapes=data['parts'].select { |v| v['role']=='panel' || v['tag']=='Patas' }
  limits=%w[width depth height].map { |k| data['parameters'][k].to_f }
  shapes.each do |v|
    assert("Construcción volumen #{i} #{v['name']}",(0..2).all? { |k| v['pos'][k]>=-0.001 && v['pos'][k]+v['size'][k]<=limits[k]+0.001 })
  end
  shapes.combination(2).each do |a,b|
    overlap=(0..2).all? { |k| [a['pos'][k]+a['size'][k],b['pos'][k]+b['size'][k]].min-[a['pos'][k],b['pos'][k]].max>0.001 }
    assert("Construcción sin solape #{i} #{a['name']} / #{b['name']}",!overlap)
  end
end

# 0.4: puertas y persistencia de cantos por identidad semántica.
inset_col=columns('shelves')[0].merge('door_fit'=>'inset')
inset_cfg={'columns'=>[inset_col]}
door=piece(inset_cfg,'C1 Puerta 1')
assert('Embutida respeta vano y luces',door['pos']==[20.0,0,20.0] && door['size']==[379.0,18.0,760.0])
assert('Embutida amplía casco sin cambiar profundidad total',piece(inset_cfg,'Lateral izquierdo')['size'][1]==500)
assert('Estante no atraviesa puerta embutida',piece(inset_cfg.merge('shelf_setback'=>0),'C1 Estante 1')['pos'][1]==20)
single=columns('shelves')[0].merge('doors'=>1,'door_swing'=>'right')
hinges=P.plan({'columns'=>[single]})['parts'].select { |v| v['name'].start_with?('Bisagra') }
assert('Bisagras de hoja única a la derecha',hinges.all? { |v| v['pos'][0]>700 })
custom=columns('shelves')[0].merge('door_gap_left'=>3,'door_gap_right'=>4,'door_gap_top'=>5,'door_gap_bottom'=>6,'door_gap_between'=>7)
a=piece({'columns'=>[custom]},'C1 Puerta 1'); b=piece({'columns'=>[custom]},'C1 Puerta 2')
assert('Luces independientes',a['pos']==[3.0,0,6.0] && a['size']==[393.0,18.0,789.0] && b['pos'][0]==403)
edge_cfg={'edge_overrides'=>{'C1 Estante 1'=>['x-','x+','y+'],'C1 Puerta 1'=>[]}}
assert('Cantos elegidos',piece(edge_cfg,'C1 Estante 1')['edges']==['x-','x+','y+'])
assert('Sin canto explícito',piece(edge_cfg,'C1 Puerta 1')['edges']==[])
assert('Cantos conservados al redimensionar',piece(edge_cfg.merge('width'=>1000,'height'=>1000,'depth'=>600),'C1 Estante 1')['edges']==['x-','x+','y+'])
assert('Automáticos disponibles para restaurar',piece(edge_cfg,'C1 Estante 1')['default_edges']==['y-'])
assert('Cantos antiguos no afectan otras piezas',piece(edge_cfg,'C1 Estante 2')['edges']==['y-'])
reject('Rechaza material de canto en cara ancha',{'edge_overrides'=>{'C1 Estante 1'=>['z+']}})
reject('Rechaza luces negativas',{'columns'=>[custom.merge('door_gap_left'=>-1)]})
reject('Rechaza puerta demasiado pequeña',{'width'=>150,'columns'=>[custom.merge('door_fit'=>'inset')]})
assert('Las opciones se guardan en parámetros',P.plan(edge_cfg)['parameters']['edge_overrides']==edge_cfg['edge_overrides'])
front_configs=[]
%w[overlay inset].product(%w[left right],%w[none legs],%w[panel rails none]).each do |fit,swing,base,top|
  front_configs << {'height'=>1800,'base_mode'=>base,'top_mode'=>top,'columns'=>[inset_col.merge('doors'=>1,'door_fit'=>fit,'door_swing'=>swing)]}
end
front_configs << {'width'=>1200,'height'=>2000,'columns'=>[mix.merge('door_fit'=>'inset'),columns('shelves')[0]]}
front_configs << {'width'=>1200,'height'=>2000,'columns'=>[inset_col,inset_col.merge('door_gap_left'=>7,'door_gap_top'=>8)]}
front_configs.each_with_index do |cfg,i|
  data=P.plan(cfg); panels=data['parts'].select { |v| v['role']=='panel' }
  bounds=%w[width depth height].map { |k| data['parameters'][k].to_f }
  panels.each { |v| assert("Puertas volumen #{i} #{v['name']}",(0..2).all? { |k| v['pos'][k]>=-0.001 && v['pos'][k]+v['size'][k]<=bounds[k]+0.001 }) }
  panels.combination(2).each do |a,b|
    hit=(0..2).all? { |k| [a['pos'][k]+a['size'][k],b['pos'][k]+b['size'][k]].min-[a['pos'][k],b['pos'][k]].max>0.001 }
    assert("Puertas sin solape #{i} #{a['name']} / #{b['name']}",!hit)
  end
end

# Classic: ejemplo numérico del manual y posición de piezas del módulo.
CL=Marea::Modulos::Classic
manual=CL.dimensions(2700.0,2100.0,2)
assert('Ejemplo oficial: placa 1324 x 2070',manual['panel_width']==1324 && manual['panel_height']==2070)
assert('Tres hojas: descuento de 30 mm',CL.dimensions(2700.0,2100.0,3)['panel_width']==870)
classic={'front_system'=>'euro_classic','width'=>1536,'height'=>2136,'depth'=>600}
result=P.plan(classic)
assert('Kit CL150 por vano 1500',result['classic']['kit']=='CL150')
assert('Placa Classic 724 x 2070',result['parts'].find { |v| v['name']=='Classic Hoja 1 — placa' }['size']==[724.0,18.0,2070.0])
assert('Guías largo vano menos 2',result['classic']['rail_length']==1498)
assert('Se reemplazan batientes, no se borran opciones',result['parts'].none? { |v| v['name'].start_with?('Bisagra') } && result['parameters']['columns'][0]['doors']==2)
assert('Cuatro manijas para dos hojas',result['parts'].count { |v| v['name'].include?('MCL18 manija') }==4)
assert('Cuatro ruedas para dos hojas',result['parts'].count { |v| v['name']=='Euro Classic rueda · esquemática' }==4)
assert('Retenes base dos',result['parts'].count { |v| v['name'].start_with?('Euro Classic retén') }==2)
three=P.plan(classic.merge('sliding_leaves'=>3))
assert('Tres hojas suman CLH',three['classic']['extra_leaf_kits']==1)
assert('Seis patines para tres hojas',three['parts'].count { |v| v['name']=='Euro Classic patín · esquemático' }==6)
assert('Guías conservan largo con tres hojas',three['classic']['rail_length']==1498)
assert('Cantos editables en hojas Classic',P.plan(classic.merge('edge_overrides'=>{'Classic Hoja 1 — placa'=>[]}))['parts'].find { |v| v['name']=='Classic Hoja 1 — placa' }['edges']==[])
reject('Classic sin techo no admitido',classic.merge('top_mode'=>'none'))
reject('Classic solo placa 18',classic.merge('thickness'=>16))
reject('Classic cuatro hojas no admitido',classic.merge('sliding_leaves'=>4))
reject('Classic altura de vano excedida',classic.merge('height'=>2800))
reject('Classic cajón demasiado largo',classic.merge('depth'=>480,'columns'=>columns('drawers')))
reject('Classic evita doble descuento de canto',classic.merge('edge_reduce'=>true))
[2,3].product(%w[inset overlay none],%w[none legs plinth]).each do |n,back,base|
  [columns('shelves',2),[mix.merge('width'=>0,'drawer_heights'=>'*;*;150'),columns('shelves')[0]]].each do |cols|
    cfg=classic.merge('sliding_leaves'=>n,'back_mode'=>back,'base_mode'=>base,'columns'=>cols)
    data=P.plan(cfg); shapes=data['parts'].select { |v| v['role']=='panel' }
    limits=%w[width depth height].map { |k| data['parameters'][k].to_f }
    shapes.each { |v| assert("Classic volumen #{n} #{back} #{base} #{v['name']}",(0..2).all? { |k| v['pos'][k]>=-0.001 && v['pos'][k]+v['size'][k]<=limits[k]+0.001 }) }
    shapes.combination(2).each do |a,b|
      hit=(0..2).all? { |k| [a['pos'][k]+a['size'][k],b['pos'][k]+b['size'][k]].min-[a['pos'][k],b['pos'][k]].max>0.001 }
      assert("Classic sin solape #{a['name']} / #{b['name']}",!hit)
    end
  end
end
