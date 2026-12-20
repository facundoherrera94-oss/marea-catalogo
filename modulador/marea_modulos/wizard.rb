# encoding: UTF-8
module Marea::Modulos
 module Wizard
  STEPS=%w[inicio medidas estructura interior frentes materiales revision].freeze
  def self.validate(step,input)
   raise 'Paso desconocido.' unless STEPS.include?(step)
   p=Marshal.load(Marshal.dump(Planner::DEFAULTS)).merge(Marshal.load(Marshal.dump(input)))
   raise 'Elegí Cocina, Placard o Libre.' unless %w[kitchen wardrobe free].include?(p['category'])
   raise 'Elegí un módulo o un zócalo independiente.' unless %w[cabinet plinth].include?(p['module_type'])
   return {'ok'=>true} if step=='inicio'
   name=p['name'].to_s.strip;raise 'Escribí un nombre de entre 1 y 50 caracteres para identificar este mueble.' if name.empty? || name.length>50
   Planner.number(p,'width',150,4000);Planner.number(p,'depth',150,1200)
   Planner.number(p,'height',p['module_type']=='plinth' ? 40 : 150,p['module_type']=='plinth' ? 300 : 3000)
   Planner.number(p,'thickness',12,30);Planner.number(p,'back',0,30)
   return {'ok'=>true} if step=='medidas'
   check=Marshal.load(Marshal.dump(p))
   unless %w[materiales revision].include?(step)
    check.merge!('material'=>'Blanco MDF','front_material'=>'Madera MDF','cap_material'=>'Blanco MDF','bands'=>false,'edge_overrides'=>{},'part_adjustments'=>{})
   end
   if %w[estructura interior].include?(step)
    check.merge!('handle_style'=>'none','gola_generate'=>true,'screws_enabled'=>false,'front_system'=>'columns','drawer_auto'=>true)
   end
   if step=='estructura'
    check.merge!('columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>0,'drawers'=>3}],'loft_mode'=>'none','corner_shelves'=>0,'corner_doors'=>false,'shelf_setback'=>0)
   end
   data=Planner.plan(check)
   Manufacturing.ensure_valid!(data)
   {'ok'=>true,'issues'=>data.fetch('manufacturing',[]),'front_measures'=>data.fetch('front_measures',[]),'drawer_lengths'=>data.fetch('drawer_lengths',[]),'parts_count'=>data['parts'].count { |q| q['role']=='panel' }}
  end
 end
end
