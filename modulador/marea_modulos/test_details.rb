require_relative 'planner'
require_relative 'placement_math'
require_relative 'wall_snap'
require_relative 'templates'
module Marea
 module Modulos
  def self.check_details
   n=0;check=lambda { |s,ok| raise "FALLÓ: #{s}" unless ok;n+=1 }
   original=Planner.plan({})
   modified=Planner.plan({'part_adjustments'=>{'Lateral izquierdo'=>{'sz'=>100,'sy'=>50,'dz'=>-100}}})
   left=modified['parts'].find { |p| p['name']=='Lateral izquierdo' }
   check.call('lateral más largo',left['size']==[18,530,900] && left['pos']==[0,20,-100])
   check.call('derecho intacto',modified['parts'].find { |p| p['name']=='Lateral derecho' }==original['parts'].find { |p| p['name']=='Lateral derecho' })
   larger=Planner.plan(modified['parameters'].merge('height'=>1000));check.call('ajuste persistente',larger['parts'].find { |p| p['name']=='Lateral izquierdo' }['size'][2]==1100)
   raised=false;begin;Planner.plan({'part_adjustments'=>{'Lateral izquierdo'=>{'sx'=>10}}});rescue;raised=true;end
   check.call('espesor protegido',raised)
   %w[bar gola l].each do |style|
    data=Planner.plan({'handle_style'=>style});front=data['parts'].find { |p| p['tag']=='Puertas' }
    check.call('accesorios '+style,data['parts'].count { |p| %w[Manijas].include?(p['tag']) || p['tag']=='Perfiles de agarre' }==2)
    check.call('frente reserva '+style,front['size'][2]==(style=='bar' ? 796 : 761))
    if style=='bar'
     handles=data['parts'].select { |p| p['tag']=='Manijas' };check.call('manijas siguen puertas',handles.all? { |p| p.dig('motion','kind')=='door' })
    else
     check.call('perfiles fijos',data['parts'].select { |p| p['tag']=='Perfiles de agarre' }.none? { |p| p['motion'] })
    end
   end
   drawers={'height'=>900,'columns'=>[{'kind'=>'drawers','drawers'=>3,'doors'=>0,'shelves'=>0,'drawer_heights'=>'*; *; 150'}]}
   %w[top_and_between top_only between_only].zip([3,1,2]).each do |location,count|
    data=Planner.plan(drawers.merge('handle_style'=>'gola','profile_location'=>location))
    check.call('perfiles cajones '+location,data['parts'].count { |p| p['tag']=='Perfiles de agarre' }==count)
    check.call('grupos cajones',data['parts'].filter_map { |p| p.dig('motion','id') }.uniq.length==3)
    data['parts'].select { |p| p['tag']=='Cajas de cajones' }.each { |p| check.call('caja válida',p['size'][2]>=53) }
   end
   data=Planner.plan({'width'=>1800,'height'=>2200,'depth'=>600,'front_system'=>'euro_classic'})
   check.call('corredizas móviles',data['parts'].count { |p| p.dig('motion','kind')=='sliding' }==18)
   store=Templates.new('/tmp/template-details');p=modified['parameters'].merge('handle_style'=>'bar')
   check.call('plantilla conserva ajustes',store.parameters(p)['part_adjustments']==p['part_adjustments'])
   moving={'width'=>800,'depth'=>500,'height'=>800};extents=[0,0,800,500]
   [[0,-1],[1,0],[0,1],[-1,0],[Math.sqrt(0.5),Math.sqrt(0.5)]].each do |normal|
    4.times do |turn|
     pose=WallSnap.pose([1000,2000],normal,moving,extents,900,turn)
     distances=PlacementMath.corners(pose).map { |x,y| (x-1000)*normal[0]+(y-2000)*normal[1] }
     check.call('no atraviesa plano',distances.min.abs<0.001 && distances.all? { |v| v>=-0.001 })
     check.call('conserva altura',pose['origin'][2]==900)
    end
   end
   n
  end
 end
end
