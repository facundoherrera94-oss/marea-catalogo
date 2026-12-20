require_relative 'test_planner'
def rod_input(extra={})
  Marshal.load(Marshal.dump(Marea::Modulos::Planner::DEFAULTS)).merge({
    'height'=>2200,'depth'=>600,'columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>0,'drawers'=>3,
      'rod_mode'=>'double','rod_discount'=>4,'rod_central'=>'no'}]}).merge(extra)
end
def rod_rejected(label,p)
  begin
    Marea::Modulos::Planner.plan(p)
  rescue StandardError
    CHECKS << label
    return
  end
  raise "No rechazado: #{label}"
end
%w[columns euro_classic].each do |front|
  p=rod_input('front_system'=>front)
  data=Marea::Modulos::Planner.plan(p)
  rods=data['parts'].select { |a| a['tag']=='Barrales' }
  assert('dos barrales',rods.length==2)
  assert('corte según vano',rods.all? { |a| a['size']==[760.0,14,31] })
  assert('cuatro laterales',data['parts'].count { |a| a['tag']=='Soportes barral' }==4)
  assert('sin penetrar frente Classic',front!='euro_classic' || rods.all? { |a| a['pos'][1]>72 })
  assert('altura desde suelo',rods.last['pos'][2]+15.5==2082)
  p['width']=1200
  assert('recalcula ancho',Marea::Modulos::Planner.plan(p)['parts'].find { |a| a['tag']=='Barrales' }['size'][0]==1160)
end
p=rod_input('width'=>1400);p['columns'][0]['rod_central']='auto'
data=Marea::Modulos::Planner.plan(p)
assert('dos centrales automáticos',data['parts'].count { |a| a['name'].start_with?('Euro SCO ') }==2)
p['hardware']=false
data=Marea::Modulos::Planner.plan(p)
assert('herrajes desactivados',data['parts'].none? { |a| ['Barrales','Soportes barral'].include?(a['tag']) })
assert('resumen sin geometría',data['rods'].length==2)
p=rod_input;p['columns'][0].delete('rod_discount');assert('descuento automático',Marea::Modulos::Planner.plan(p)['rods'].first.include?('760.00'))
p['columns'][0]['rod_discount']=18
assert('descuento fijo en módulos anteriores',Marea::Modulos::Planner.plan(p)['rods'].first.include?('760.00'))
p=rod_input('left_side'=>false);rod_rejected('sin apoyo lateral',p)
p=rod_input;p['columns'][0]['rod_upper']=2190;rod_rejected('sobre techo',p)
p=rod_input;p['columns'][0]['rod_depth']=590;rod_rejected('fuera del fondo',p)
p=rod_input;p['columns'][0].merge!('shelves'=>1,'rod_upper'=>1100);rod_rejected('cruce estante',p)
p=rod_input('width'=>3500);rod_rejected('supera barra comercial',p)
p=rod_input('width'=>1400,'top_mode'=>'none');p['columns'][0]['rod_central']='yes';rod_rejected('sin anclaje central',p)
p=rod_input('base_mode'=>'plinth','base_height'=>100)
p['columns'][0].merge!('rod_upper'=>1800,'rod_lower'=>900)
assert('ejes con zócalo',Marea::Modulos::Planner.plan(p)['parts'].select { |a| a['tag']=='Barrales' }.map { |a| a['pos'][2]+15.5 }==[900,1800])
