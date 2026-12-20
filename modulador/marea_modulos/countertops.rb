# encoding: UTF-8
require_relative 'board_length'
require 'json'
module Marea::Modulos
 module Countertops
  DEFAULTS={'thickness'=>30,'front_overhang'=>20,'side_overhang'=>0,'material'=>'Mesada','backsplash'=>true,'backsplash_height'=>60,'backsplash_thickness'=>20,
   'toe_kick'=>false,'sink_enabled'=>false,'sink_width'=>560,'sink_depth'=>450,'sink_height'=>200,'cut_width'=>520,'cut_depth'=>410,'cut_radius'=>10,'sink_x'=>400,'sink_y'=>300,'sink_turn'=>0,'min_margin'=>40}.freeze
  def self.num(p,k,min,max);Planner.number(p,k,min,max);end
  def self.rotate(x,y,record)
   a=record.fetch('angle',0)*Math::PI/180;c=Math.cos(a).round(8);s=Math.sin(a).round(8)
   [(record['x']+x*c-y*s).round(4),(record['y']+x*s+y*c).round(4)]
  end
  def self.rect(x1,y1,x2,y2,r)
   pts=[[x1,y1],[x2,y1],[x2,y2],[x1,y2]].map { |x,y| rotate(x,y,r) }
   [pts.map(&:first).min,pts.map(&:last).min,pts.map(&:first).max,pts.map(&:last).max]
  end
  def self.area(poly);poly.each_with_index.sum { |p,i| q=poly[(i+1)%poly.length];p[0]*q[1]-q[0]*p[1] }/2.0;end
  def self.union(rects)
   xs=rects.flat_map { |r| [r[0],r[2]] }.uniq.sort;ys=rects.flat_map { |r| [r[1],r[3]] }.uniq.sort
   filled={}
   (xs.length-1).times { |i| (ys.length-1).times { |j| x=(xs[i]+xs[i+1])/2;y=(ys[j]+ys[j+1])/2;filled[[i,j]]=true if rects.any? { |r| x>r[0] && x<r[2] && y>r[1] && y<r[3] } } }
   edges=[]
   filled.each_key do |i,j|
    a=[xs[i],ys[j]];b=[xs[i+1],ys[j]];c=[xs[i+1],ys[j+1]];d=[xs[i],ys[j+1]]
    edges<<[a,b] unless filled[[i,j-1]];edges<<[b,c] unless filled[[i+1,j]];edges<<[c,d] unless filled[[i,j+1]];edges<<[d,a] unless filled[[i-1,j]]
   end
   loops=[]
   until edges.empty?
    start,last=edges.shift;loop_points=[start]
    until last==start
     loop_points<<last;matches=edges.each_index.select { |i| edges[i][0]==last }
     raise 'Los módulos se tocan solo en una esquina. Ajustá su posición para compartir un borde.' unless matches.length==1
     _,last=edges.delete_at(matches.first)
    end
    simple=loop_points.each_with_index.reject { |p,i| a=loop_points[i-1];b=loop_points[(i+1)%loop_points.length];((p[0]-a[0])*(b[1]-p[1])-(p[1]-a[1])*(b[0]-p[0])).abs<0.0001 }.map(&:first)
    loops<<simple
   end
   raise 'Seleccioná un conjunto continuo sin islas ni huecos cerrados. Para tramos separados creá mesadas independientes.' unless loops.length==1 && area(loops[0])>0
   loops[0]
  end
  def self.inside?(p,poly)
   x,y=p;hit=false
   poly.each_with_index do |a,i|
    b=poly[(i+1)%poly.length]
    hit=!hit if (a[1]>y)!=(b[1]>y) && x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0]
   end
   hit
  end
  def self.distance(p,a,b)
   dx=b[0]-a[0];dy=b[1]-a[1];v=((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy);v=[[v,0].max,1].min
   Math.hypot(p[0]-a[0]-v*dx,p[1]-a[1]-v*dy)
  end
  def self.rounded(cx,cy,w,d,r)
   [[cx+w/2-r,cy+d/2-r,0],[cx-w/2+r,cy+d/2-r,90],[cx-w/2+r,cy-d/2+r,180],[cx+w/2-r,cy-d/2+r,270]].flat_map do |x,y,start|
    9.times.map { |j| a=(start+j*90.0/8)*Math::PI/180;[x+r*Math.cos(a),y+r*Math.sin(a)] }
   end
  end
  def self.panel(name,pos,size,tag,material)
   {'name'=>name,'pos'=>pos,'size'=>size,'role'=>'panel','tag'=>tag,'material'=>material,'edges'=>[],'default_edges'=>[]}
  end
  def self.plan(records,options={})
   raise 'Seleccioná entre 1 y 40 módulos.' unless records.is_a?(Array) && (1..40).include?(records.length)
   p=DEFAULTS.merge(options);t=num(p,'thickness',12,80);over=num(p,'front_overhang',0,100);side=num(p,'side_overhang',0,100)
   material=p['material'].to_s.strip;raise 'Completá material de mesada (máximo 80 caracteres).' if material.empty? || material.length>80
   tops=records.map { |r| Float(r.fetch('z',0))+Float(r['parameters']['height']) }
   raise 'Los módulos deben tener su cara superior a la misma altura.' if tops.max-tops.min>0.1
   z=tops.max;rects=[];backs=[];toes=[]
   records.each do |r|
    q=r['parameters'];w=Float(q['width']);d=Float(q['depth']);angle=Float(r.fetch('angle',0))
    raise 'La mesada admite módulos a 0°, 90°, 180° o 270° entre sí.' if (angle/90-angle.div(90)).abs>0.001
    raise 'Seleccioná módulos de cocina, sin suspensión ni tapa individual.' unless q.fetch('module_type','cabinet')=='cabinet' && !q['suspended'] && !q['cap_enabled']
    kind=q.fetch('corner_type','none')
    if kind=='l'
     arm=Float(q['corner_arm_depth']);rects<<rect(-side,d-arm-over,w+side,d,r);rects<<rect(w-arm-over,-over,w+side,d-arm-over,r)
    elsif kind=='diagonal'
     raise 'La mesada automática sobre esquinero diagonal aún no está disponible. Usá un esquinero en L o tramos rectos.'
    else
     rects<<rect(-side,-over,w+side,d,r)
    end
    backs<<[rotate(-side,d,r),rotate(w+side,d,r)]
    backs<<[rotate(w,d-arm,r),rotate(w,0,r)] if kind=='l'
    if p['toe_kick']
     raise 'El zócalo inferior de conjunto requiere patas en todos los módulos.' unless q['base_mode']=='legs'
     # No duplicar zócalos ya incluidos en el mueble.
     unless q['leg_plinth'] && !q['plinth_shared']
      raise 'En esquineros activá su zócalo individual antes de agregar la mesada.' if %w[l diagonal].include?(kind)
      a=rotate(0,Float(q['base_setback']),r);b=rotate(w,Float(q['base_setback']),r)
      toes<<[a,b,Float(q['thickness']),Float(q['base_height']),q['front_material'],Float(r.fetch('z',0))]
     end
    end
   end
   poly=union(rects);minx=poly.map(&:first).min;maxx=poly.map(&:first).max;miny=poly.map(&:last).min;maxy=poly.map(&:last).max
   raise 'Mesada demasiado grande (máximo 8 m por eje).' if [maxx-minx,maxy-miny].max>8000
   slab=panel('Mesada de conjunto',[minx,miny,z],[maxx-minx,maxy-miny,t],'Mesadas',material)
   slab['footprint']=poly.map { |x,y| [x-minx,y-miny] };slab['holes']=[]
   slab['machining_note']='Contorno XY desde esquina de envolvente (mm): '+slab['footprint'].map { |v| v.map { |x| x.round(1) }.join(',') }.join(' / ')+'. Despiece de envolvente: definir juntas y acabado con el proveedor.'
   parts=[slab];warnings=[]
   if p['backsplash']
    ht=num(p,'backsplash_height',20,300);bt=num(p,'backsplash_thickness',10,60)
    # Unificar tramos colineales contiguos, conservando solo bordes exteriores.
    exterior=poly.each_with_index.map { |a,i| [a,poly[(i+1)%poly.length]] }
    selected=exterior.each_index.select { |i| a,b=exterior[i];backs.any? { |c,d| distance(c,a,b)<0.1 && distance(d,a,b)<0.1 } }
    exterior.each_with_index do |(a,b),i|
     next unless selected.include?(i)
     dx=b[0]-a[0];dy=b[1]-a[1];len=Math.hypot(dx,dy);len-=bt if selected.include?((i+1)%exterior.length);next if len<bt*2
     # El interior queda a la izquierda del contorno antihorario.
     part=panel("Alzada posterior #{i+1}",[a[0],a[1],z+t],[len,bt,ht],'Alzadas de mesada',material);part['rotation_z']=Math.atan2(dy,dx);parts<<part
    end
   end
   toes.each_with_index do |(a,b,th,ht,mat,bottom),i|
    part=panel("Zócalo inferior conjunto #{i+1}",[a[0],a[1],bottom],[Math.hypot(b[0]-a[0],b[1]-a[1]),th,ht],'Zócalos',mat);part['rotation_z']=Math.atan2(b[1]-a[1],b[0]-a[0]);parts<<part
   end
   if p['sink_enabled']
    sx=num(p,'sink_x',-8000,8000);sy=num(p,'sink_y',-8000,8000);sw=num(p,'sink_width',200,1500);sd=num(p,'sink_depth',200,1000);sh=num(p,'sink_height',60,400)
    cw=num(p,'cut_width',150,1450);cd=num(p,'cut_depth',150,950);radius=num(p,'cut_radius',1,[cw,cd].min/2);margin=num(p,'min_margin',10,150)
    turn=num(p,'sink_turn',0,90);raise 'Giro de bacha: elegí 0° o 90°.' unless [0,90].include?(turn)
    raise 'El hueco debe ser menor que la bacha, dejando al menos 5 mm de apoyo por lado.' if cw>sw-10 || cd>sd-10
    sw,sd=sd,sw if turn==90;cw,cd=cd,cw if turn==90
    hole=rounded(sx,sy,cw,cd,radius)
    # Control de todos los bordes del hueco, no solo su centro.
    samples=hole.each_with_index.flat_map { |a,i| b=hole[(i+1)%hole.length];steps=[(Math.hypot(b[0]-a[0],b[1]-a[1])/5).ceil,1].max;(0..steps).map { |j| [a[0]+(b[0]-a[0])*j/steps,a[1]+(b[1]-a[1])*j/steps] } }
    edges=poly.each_with_index.map { |a,i| [a,poly[(i+1)%poly.length]] }
    raise 'El calado sale de la mesada o queda muy cerca del borde. Mové la bacha o reducí el hueco; revisá el margen mínimo.' unless samples.all? { |v| inside?(v,poly) && edges.all? { |a,b| distance(v,a,b)>=margin-0.1 } }
    rim=[[sx-sw/2,sy-sd/2],[sx+sw/2,sy-sd/2],[sx+sw/2,sy+sd/2],[sx-sw/2,sy+sd/2]]
    raise 'El borde exterior de la bacha sale de la mesada.' unless rim.all? { |v| inside?(v,poly) }
    parts.select { |q| q['tag']=='Alzadas de mesada' }.each do |q|
     test={'pos'=>[sx-sw/2,sy-sd/2,z+t],'size'=>[sw,sd,3]}
     raise 'La bacha toca una alzada. Alejala de la pared.' if Manufacturing.overlap?(q,test)
    end
    slab['holes']=[hole.map { |x,y| [x-minx,y-miny] }]
    slab['machining_note']+=" Calado bacha #{cw} × #{cd} mm, radio #{radius} mm; centro local #{(sx-minx).round(1)}, #{(sy-miny).round(1)} mm. Confirmar plantilla del fabricante."
    # Bacha esquemática abierta: aro y cuba; sin grifería ni desagüe.
    bw=(sw-cw)/2;bd=(sd-cd)/2;wall=2.0
    seg=[[[0,0,sh],[sw,bd,2]],[[0,sd-bd,sh],[sw,bd,2]],[[0,bd,sh],[bw,cd,2]],[[sw-bw,bd,sh],[bw,cd,2]],
      [[bw,bd,0],[cw,cd,wall]],[[bw,bd,wall],[wall,cd,sh-wall]],[[sw-bw-wall,bd,wall],[wall,cd,sh-wall]],[[bw,bd,wall],[cw,wall,sh-wall]],[[bw,sd-bd-wall,wall],[cw,wall,sh-wall]]]
    parts<<{'name'=>'Bacha esquemática','pos'=>[sx-sw/2,sy-sd/2,z+t-sh],'size'=>[sw,sd,sh+2],'role'=>'hardware','tag'=>'Bachas','material'=>'Acero inoxidable','edges'=>[],'segments'=>seg}
    cavity={'pos'=>[sx-cw/2,sy-cd/2,z+t-sh],'size'=>[cw,cd,sh-t]}
    conflicts=[]
    records.each do |record|
     Planner.plan(record['parameters'])['parts'].select { |q| q['role']=='panel' }.each do |part|
      world=Marshal.load(Marshal.dump(part));xy=rotate(*world['pos'].take(2),record);world['pos']=[*xy,world['pos'][2]+Float(record.fetch('z',0))];world['rotation_z']=world.fetch('rotation_z',0)+record.fetch('angle',0)*Math::PI/180
      conflicts<<"#{record['parameters']['name']} · #{part['name']}" if Manufacturing.overlap?(world,cavity)
     end
    end
    warnings<<'La cuba ocupa el espacio de: '+conflicts.uniq.join(', ')+'. Corregí esos módulos antes de fabricar.' unless conflicts.empty?
    warnings<<'Bacha esquemática: usar el calado del fabricante. Verificar cuba y desagüe contra fajas, divisiones, cajones y herrajes; no se recortan los cascos automáticamente.'
   end
   parts.each { |q| BoardLength.check!(q) }
   {'parts'=>parts,'options'=>p,'outline'=>poly,'parameters'=>Planner::DEFAULTS.merge('name'=>'Mesada','thickness'=>t,'material'=>material,'bands'=>false),'warnings'=>warnings}
  end
 end
end
