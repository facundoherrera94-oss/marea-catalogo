# encoding: UTF-8
require_relative 'board_length'
module Marea::Modulos
 module Manufacturing
  EPS=0.1
  def self.triangles(poly)
   area=poly.each_with_index.sum { |a,i| b=poly[(i+1)%poly.length];a[0]*b[1]-b[0]*a[1] }
   vertices=area<0 ? poly.reverse : poly.dup;out=[]
   cross=lambda { |a,b,c| (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]) }
   while vertices.length>3
    found=false
    vertices.each_index do |i|
     a=vertices[(i-1)%vertices.length];b=vertices[i];c=vertices[(i+1)%vertices.length]
     next if cross.call(a,b,c)<=0.00001
     inside=vertices.reject { |v| [a,b,c].include?(v) }.any? { |v| cross.call(a,b,v)>=-0.00001 && cross.call(b,c,v)>=-0.00001 && cross.call(c,a,v)>=-0.00001 }
     next if inside
     out<<[a,b,c];vertices.delete_at(i);found=true;break
    end
    raise 'Contorno de pieza inválido.' unless found
   end
   out<<vertices;out
  end
  def self.polygons(q)
   x,y,_=q['pos'];w,d,_=q['size'];angle=q.fetch('rotation_z',0);c=Math.cos(angle);s=Math.sin(angle)
   points=q.fetch('footprint',[[0,0],[w,0],[w,d],[0,d]]).map { |a,b| [x+a*c-b*s,y+a*s+b*c] }
   q['footprint'] ? triangles(points) : [points]
  end
  def self.convex_overlap?(a,b)
   [a,b].all? do |poly|
    poly.each_with_index.all? do |v,i|
     n=poly[(i+1)%poly.length];dx=n[0]-v[0];dy=n[1]-v[1];length=Math.hypot(dx,dy)
     next true if length<0.00001
     axis=[-dy/length,dx/length];pa=a.map { |p| p[0]*axis[0]+p[1]*axis[1] };pb=b.map { |p| p[0]*axis[0]+p[1]*axis[1] }
     [pa.max,pb.max].min-[pa.min,pb.min].max>EPS
    end
   end
  end
  def self.overlap?(a,b)
   return false unless [a['pos'][2]+a['size'][2],b['pos'][2]+b['size'][2]].min-[a['pos'][2],b['pos'][2]].max>EPS
   if a['footprint'] || b['footprint'] || a['rotation_z'] || b['rotation_z']
    polygons(a).any? { |x| polygons(b).any? { |y| convex_overlap?(x,y) } }
   else
    2.times.all? { |i| [a['pos'][i]+a['size'][i],b['pos'][i]+b['size'][i]].min-[a['pos'][i],b['pos'][i]].max>EPS }
   end
  end
  # Descomponer contornos YZ en bandas rectangulares: el vacío del calado no es material.
  def self.solids(part)
   return [part] unless part['outline']
   poly=part['outline'];levels=poly.map(&:last).uniq.sort;result=[]
   levels.each_cons(2) do |lo,hi|
    mid=(lo+hi)/2.0;ys=[]
    poly.each_with_index do |(y1,z1),i|
     y2,z2=poly[(i+1)%poly.length]
     next unless (z1<=mid && z2>mid)||(z2<=mid && z1>mid)
     ys<<y1+(y2-y1)*(mid-z1)/(z2-z1)
    end
    ys.sort.each_slice(2) do |a,b|
     next unless b && b-a>EPS
     result<<{'pos'=>[part['pos'][0],part['pos'][1]+a,part['pos'][2]+lo],'size'=>[part['size'][0],b-a,hi-lo]}
    end
   end
   result
  end
  def self.inspect(data)
   p=data['parameters'];parts=data['parts'];issues=[]
   add=lambda { |level,code,text| issues<<{'level'=>level,'code'=>code,'message'=>text} }
   panels=parts.select { |q| q['role']=='panel' };solid_map=panels.map { |q| solids(q) }
   panels.each do |part|
    message=BoardLength.issue(part)
    add.call('error','board_length',message) if message
   end
   panels.each_with_index do |a,i|
    ((i+1)...panels.length).each do |j|
     b=panels[j];next unless overlap?(a,b)
     next unless solid_map[i].any? { |x| solid_map[j].any? { |y| overlap?(x,y) } }
     add.call('error','collision',"#{a['name']} cruza #{b['name']}. Corregí posición, tamaño o retiro en Piezas / Interior.")
    end
   end
   panels.select { |q| q['tag']=='Cajas de cajones' }.group_by { |q| q['name'].sub(/ (Lateral [ID]|Contrafrente|Trasera)\z/,'') }.each do |name,boxes|
    usable=boxes.map { |q| q['size'][2] }.min-Float(p['drawer_bottom'])
    if usable<60
     add.call(usable<35 ? 'error' : 'warning','low_drawer',"#{name}: altura útil aproximada #{usable.round(1)} mm. Revisá el alto del frente, la altura de la gola y la reserva superior; el umbral de revisión es 60 mm.")
    end
   end
   parts.select { |q| q['role']=='hardware' && q['name'].start_with?('Corredera ') }.each do |q|
    back=Float(p['depth'])-(p['back_mode']=='none' ? 0 : Float(p['back']))
    if q['pos'][1]+q['size'][1]>back+EPS
     add.call('error','slide_depth',"#{q['name']}: supera el fondo interior. Elegí una corredera más corta o aumentá la profundidad / reducí la reserva trasera.")
    end
   end
   panels.select { |q| q['outline'] }.each do |q|
    spans=solids(q);remain=spans.map { |s| s['size'][1] }.min;threshold=[3*Float(p['thickness']),60].max
    if remain && remain<threshold
     add.call('warning','weak_side',"#{q['name']}: quedan #{remain.round(1)} mm detrás del calado (umbral de revisión #{threshold.round(1)} mm). Reducí profundidad de gola/calado o revisá un refuerzo.")
    end
    cut_spans=spans.select { |s| s['pos'][1]>q['pos'][1]+EPS }
    full=spans.reject { |s| cut_spans.include?(s) }
    full.each do |s|
     next if cut_spans.empty? || s['size'][2]>=2*Float(p['thickness'])
     add.call('warning','thin_bridge',"#{q['name']}: queda una franja de #{s['size'][2].round(1)} mm entre el calado y otro calado o borde. Revisá altura/posición de la gola para evitar una pestaña débil.")
    end
   end
   issues.uniq { |q| q['message'] }
  end
  def self.fronts(data)
   fs=data['parts'].select { |q| ['Puertas','Frentes de cajones','Puertas corredizas'].include?(q['tag']) }
   fs.map do |a|
    x,y,z=a['pos'];w,_,h=a['size'];same=fs.reject { |b| b.equal?(a) }.select { |b| (b['pos'][1]-y).abs<EPS }
    same=[] if a['rotation_z']
    same=same.reject { |b| b['rotation_z'] }
    right=same.select { |b| b['pos'][0]+b['size'][0]/2.0>x+w/2.0 && [z+h,b['pos'][2]+b['size'][2]].min-[z,b['pos'][2]].max>EPS }.min_by { |b| b['pos'][0] }
    above=same.select { |b| b['pos'][2]+b['size'][2]/2.0>z+h/2.0 && [x+w,b['pos'][0]+b['size'][0]].min-[x,b['pos'][0]].max>EPS }.min_by { |b| b['pos'][2] }
    {'name'=>a['name'],'width'=>w,'height'=>h,'right_gap'=>right ? right['pos'][0]-x-w : nil,'right_name'=>right && right['name'],'above_gap'=>above ? above['pos'][2]-z-h : nil,'above_name'=>above && above['name'],'note'=>a['tag']=='Puertas corredizas' ? 'Hojas en planos distintos: solape, no luz entre frentes.' : ''}
   end
  end
  def self.attach(data)
   data['manufacturing']=inspect(data);data['front_measures']=fronts(data);data
  end
  def self.ensure_valid!(data)
   errors=(data['manufacturing'] || inspect(data)).select { |q| q['level']=='error' }
   raise errors.map { |q| q['message'] }.join("\n") unless errors.empty?
   data
  end
 end
end
