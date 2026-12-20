# encoding: UTF-8
module Marea::Modulos
 module Corners
  TYPES=%w[none blind_left blind_right l diagonal].freeze
  def self.copy(p);Marshal.load(Marshal.dump(p));end
  def self.rotate(point,origin,angle)
   c=Math.cos(angle);s=Math.sin(angle);x,y,z=point
   [origin[0]+x*c-y*s,origin[1]+x*s+y*c,origin[2]+z]
  end
  def self.transform(part,origin,angle)
   part=copy(part);part['pos']=rotate(part['pos'],origin,angle);part['rotation_z']=angle if angle.abs>0.0001
   if part['motion']
    m=part['motion'];m['pivot']=rotate(m['pivot'],origin,angle) if m['pivot'];m['vector']=rotate(m['vector'],[0,0,0],angle) if m['vector']
   end
   part
  end
  def self.front(parts,p,width,height,origin,angle,index,swing='left')
   local=copy(p).merge('corner_type'=>'none','width'=>width,'height'=>height,'depth'=>[Float(p['corner_arm_depth']),350].max,'top_mode'=>'none','bottom_mode'=>'none','base_mode'=>'none','back_mode'=>'none','back'=>0,'left_side'=>false,'right_side'=>false,'suspended'=>false,'wall_brackets'=>false,'loft_mode'=>'none','front_system'=>'columns','columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>3,'door_fit'=>'inset','door_swing'=>swing}],'part_adjustments'=>{},'edge_overrides'=>{})
   d=Planner.plan(local)
   d['parts'].each do |q|
    name=q['name'];new_name=name.sub(/\AC1 /,"C#{index} ")
    q['name']=new_name
    if q['motion'];q['motion']['id']=q['motion']['id'].sub(/\AC1 /,"C#{index} ");end
    q['name']=q['name'].sub('Bisagra cazoleta','Bisagra angular para frente diagonal') if p['corner_type']=='diagonal' && q['name'].include?('Bisagra cazoleta')
    parts<<transform(q,origin,angle)
   end
  end
  def self.plan(input)
   p=copy(Planner::DEFAULTS).merge(copy(input));kind=p['corner_type']
   raise 'Tipo de esquinero inválido.' unless TYPES.include?(kind) && kind!='none'
   raise 'El esquinero usa base con patas o sin base.' unless %w[legs none].include?(p['base_mode'])
   raise 'Los esquineros admiten sin manija o manija exterior. Las golas se configuran en tramos rectos.' unless %w[none bar].include?(p['handle_style'])
   raise 'El esquinero no admite Classic, baulera ni montaje suspendido.' unless p['front_system']=='columns' && p['loft_mode']=='none' && !p['suspended']
   raise 'Las piezas corridas se generan sobre módulos rectos.' if p['plinth_shared'] || p['gola_generate']==false
   raise 'En esquineros, cambiá medidas desde sus campos; no se admiten ajustes individuales todavía.' unless p.fetch('part_adjustments',{}).values.all? { |v| v.values.all? { |n| Float(n)==0 } }
   w=Planner.number(p,'width',600,2400);d=Planner.number(p,'depth',350,1200);h=Planner.number(p,'height',400,1500);t=Planner.number(p,'thickness',12,30);g=Planner.number(p,'gap',1,8)
   n=Planner.number(p,'corner_shelves',0,5);raise 'La cantidad de estantes debe ser entera.' unless n==n.to_i
   p['category']='kitchen';p['module_type']='cabinet';base=p['base_mode']=='legs' ? Planner.number(p,'base_height',40,300) : 0
   raise 'No queda altura para el cuerpo.' if h-base<250
   if kind.start_with?('blind')
    blind=Planner.number(p,'corner_blind_width',200,w-200)
    cfg=copy(p).merge('corner_type'=>'none','handle_style'=>'none','wall_brackets'=>false,'columns'=>[{'kind'=>'shelves','shelves'=>n.to_i,'doors'=>1,'drawers'=>3}],'edge_overrides'=>{})
    data=Planner.plan(cfg);parts=data['parts'].reject { |q| q['tag']=='Puertas' || q['name'].include?('Bisagra cazoleta') }
    left=kind=='blind_left';x=left ? g : w-blind+g
    parts<<{'name'=>'Panel ciego '+(left ? 'izquierdo' : 'derecho'),'pos'=>[x,0,base+g],'size'=>[blind-2*g,t,h-base-2*g],'role'=>'panel','tag'=>'Estructura','material'=>p['front_material'],'edges'=>%w[x- x+ z- z+]}
    front(parts,p,w-blind,h-base,[left ? blind : 0,-g,base],0,1,left ? 'right' : 'left') if p['corner_doors']
    p['columns']=[{'kind'=>'shelves','shelves'=>n.to_i,'doors'=>p['corner_doors'] ? 1 : 0,'drawers'=>3,'door_swing'=>left ? 'right' : 'left'}]
    data={'parameters'=>p,'parts'=>parts,'regions'=>[]}
   else
    arm=Planner.number(p,'corner_arm_depth',350,800);qx=w-arm;qy=d-arm
    raise 'Cada brazo necesita una abertura de al menos 200 mm: aumentá ancho/profundidad total o reducí profundidad de brazo.' if [qx,qy].min<200
    b=p['back_mode']=='none' ? 0 : Planner.number(p,'back',3,30)
    raise 'Para L/diagonal usá fondo superpuesto o sin fondo.' unless %w[overlay none].include?(p['back_mode'])
    raise 'Para L/diagonal elegí fajas verticales o sin techo.' unless %w[rails_vertical none].include?(p['top_mode'])
    raise 'El esquinero necesita ambos laterales y piso entre laterales.' unless p['left_side'] && p['right_side'] && p['bottom_mode']=='between'
    rail=p['top_mode']=='rails_vertical' ? Planner.number(p,'rail_width',30,150) : 0
    raise 'Fajas demasiado altas para el cuerpo.' if h-base-rail-t<150
    parts=[]
    add=lambda do |name,pos,size,tag='Estructura',material=p['material'],edges=['y-']|
     raise "#{name}: dimensiones inválidas." unless size.all? { |v| v>0.5 }
     q={'name'=>name,'pos'=>pos,'size'=>size,'role'=>'panel','tag'=>tag,'material'=>material,'edges'=>edges,'default_edges'=>edges.dup};parts<<q;q
    end
    add.call('Lateral izquierdo',[0,qy,base],[t,d-b-qy,h-base])
    add.call('Lateral derecho',[qx,0,base],[w-b-qx,t,h-base],'Estructura',p['material'],['x-'])
    if b>0
     add.call('Fondo posterior',[0,d-b,base],[w-b,b,h-base],'Fondos',p['material'],[])
     add.call('Fondo retorno',[w-b,0,base],[b,d,h-base],'Fondos',p['material'],[])
    end
    shapes=lambda do |ret|
     kind=='l' ? [[t,qy+ret],[qx+ret,qy+ret],[qx+ret,t],[w-b,t],[w-b,d-b],[t,d-b]] : [[t,qy+ret],[qx+ret,t],[w-b,t],[w-b,d-b],[t,d-b]]
    end
    sheet=lambda do |name,z,ret,tag|
     poly=shapes.call(ret);q=add.call(name,[t,t,z],[w-b-t,d-b-t,t],tag,p['material'],[])
     q['footprint']=poly.map { |x,y| [x-t,y-t] }
     q['machining_note']='Corte de contorno '+kind+': vértices XY desde esquina de placa (mm): '+q['footprint'].map { |x,y| "(#{x.round(1)},#{y.round(1)})" }.join(' → ')+'. Cantos de contorno a definir en taller.'
    end
    sheet.call('Piso esquinero',base,0,'Estructura')
    setback=Planner.number(p,'shelf_setback',0,[100,arm-t-20].min)
    clear=h-base-t-rail
    raise 'Demasiados estantes: reducí su cantidad o aumentá la altura del cuerpo.' if (clear-n*t)/(n+1)<40
    n.to_i.times { |i| sheet.call("Estante esquinero #{i+1}",base+t+(i+1)*(clear-n*t)/(n+1)+i*t,setback,'Estantes') }
    if rail>0
     add.call('Faja posterior',[t,d-b-t,h-rail],[w-b-t,t,rail],'Fajas',p['material'],['z+'])
     add.call('Faja retorno',[w-b-t,t,h-rail],[t,d-b-2*t,rail],'Fajas',p['material'],['z+'])
    end
    if base>0 && p['hardware']
     [[60,qy+100],[qx+100,60],[w-b-60,60],[w-b-60,d-b-60],[60,d-b-60],[qx+100,qy+100]].uniq.each do |x,y|
      parts<<{'name'=>"Pata plástica regulable #{p['brand']} #{base} mm Negro · esquemática",'pos'=>[x-20,y-20,0],'size'=>[40,40,base],'role'=>'hardware','tag'=>'Patas','material'=>'Negro','edges'=>[]}
     end
    end
    if base>0 && p['leg_plinth']
     ret=Planner.number(p,'base_setback',20,100)
     if kind=='l'
      add.call('Zócalo brazo izquierdo',[0,qy+ret,0],[qx+ret,t,base],'Zócalos',p['front_material'],['z+'])
      add.call('Zócalo brazo derecho',[qx+ret,0,0],[t,qy+ret+t,base],'Zócalos',p['front_material'],['z+'])
     else
      angle=Math.atan2(-qy,qx);len=Math.hypot(qx,qy);origin=rotate([0,ret,0],[0,qy,0],angle)
      q=add.call('Zócalo diagonal',origin,[len,t,base],'Zócalos',p['front_material'],['z+']);q['rotation_z']=angle
     end
    end
    if p['corner_doors']
     if kind=='l'
      front(parts,p,qx-t-g,h-base,[0,qy-t-g,base],0,1,'left')
      front(parts,p,qy,h-base,[qx-t-g,qy,base],-Math::PI/2,2,'right')
     else
      angle=Math.atan2(-qy,qx);origin=rotate([0,-t-g,base],[0,qy,0],angle)
      front(parts,p,Math.hypot(qx,qy),h-base,origin,angle,1,'left')
     end
    end
    p['columns']=[{'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>3,'door_swing'=>'left'},{'kind'=>'shelves','shelves'=>0,'doors'=>1,'drawers'=>3,'door_swing'=>'right'}]
    data={'parameters'=>p,'parts'=>parts,'regions'=>[]}
   end
   data['parts'].each do |q|
    q['default_edges']||=q.fetch('edges',[]).dup
    defaults=q.fetch('edges',[]).select { |e| Planner.allowed_edges(q['size']).include?(e) }
    q['default_edges']=defaults
    chosen=p.fetch('edge_overrides',{}).fetch(q['name'],defaults)
    raise "#{q['name']}: los cantos del contorno se definen en taller." if q['footprint'] && !chosen.empty?
    raise "#{q['name']}: cantos inválidos." if p.fetch('edge_overrides',{}).key?(q['name']) && !chosen.all? { |e| Planner.allowed_edges(q['size']).include?(e) }
    q['edges']=chosen
   end
   data['corner_plan']={'type'=>kind,'width'=>w,'depth'=>d,'arm_depth'=>p['corner_arm_depth']}
   data['dimensions']=[];Manufacturing.attach(data)
   data['manufacturing']<<{'level'=>'warning','code'=>'corner_hardware','message'=>'Esquinero: verificar bisagras, encuentro de puertas y espacio de apertura con el módulo vecino. No incluye mecanismos extraíbles.'}
   data
  end
 end
end
