require_relative 'planner'
module Marea::Modulos
  p=Planner
  d=p.plan(p::DEFAULTS)
  raise 'Ancho libre incorrecto' unless d['regions'][0]['width']==764
  raise 'Altura libre incorrecta' unless d['regions'][0]['height']==764
  q=Marshal.load(Marshal.dump(p::DEFAULTS))
  q['height']=1800
  q['columns']=[{'kind'=>'spaces','spaces'=>[
    {'kind'=>'shelves','height'=>400,'shelves'=>1},
    {'kind'=>'shelves','height'=>'*','shelves'=>2}]}]
  d=p.plan(q)
  raise 'Separación de espacios incorrecta' unless d['regions'].length==2 && d['regions'][1]['z']==436
  q['front_system']='euro_classic'
  d=p.plan(q)
  raise 'Origen Classic incorrecto' unless d['regions'].length==2 && d['regions'][0]['x']==18 && d['regions'][0]['z']==18
end
