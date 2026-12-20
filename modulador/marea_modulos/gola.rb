# encoding: UTF-8
# GS 71.8 x 26 / GM 72.8 x 26: envolventes del esquema de Grupo Euro.
# Secciones simplificadas; no se reproducen radios, felpa ni tolerancias de fresado.
module Marea::Modulos
 module Gola
  def self.apply(data)
   p=data['parameters'];parts=data['parts'];wood=p['handle_style']=='wood_gola'
   generate=p.fetch('gola_generate',true)
   span=generate ? p.fetch('gola_span','between') : 'through';raise 'Recorrido de gola inválido.' unless %w[between through].include?(span)
   scope=p.fetch('handle_scope','both');location=p.fetch('profile_location','top_and_between')
   raise 'Aplicación de gola inválida.' unless %w[both doors drawers].include?(scope) && %w[top_and_between top_only between_only].include?(location)
   top_gap=Planner.number(p,wood ? 'melamine_gap' : 'profile_gap',15,100);t=Float(p['thickness'])
   raise 'La luz de la L debe superar el espesor de melamina.' if wood && top_gap<=t
   depth=wood ? Planner.number(p,'melamine_l_depth',10,100)+t : 26.0
   finish=p.fetch('handle_finish','Aluminio');raise 'Acabado inválido.' unless wood || %w[Aluminio Negro].include?(finish)
   source=p.fetch('melamine_l_material','structure');raise 'Material de L inválido.' unless %w[structure front].include?(source)
   fronts=parts.select { |q| (q['tag']=='Puertas' && scope!='drawers' && q['lift_grip']!='push') || (q['tag']=='Frentes de cajones' && !q['internal_drawer'] && scope!='doors') }
   parts.reject! { |q| q['tag']=='Fajas' && q['name'].include?('delantera') && q['name']!='Faja delantera para cepillar' } if wood && !fronts.empty?
   # Reubicar cajas automáticas bajo su frente antes de reservar golas intermedias.
   fronts.select { |f| f['tag']=='Frentes de cajones' }.each do |front|
    prefix=front['name'].sub(/ Frente\z/,'');boxes=parts.select { |q| q['name'].start_with?(prefix+' ') && q['tag']=='Cajas de cajones' }
    next if boxes.empty?
    old_z=boxes.map { |q| q['pos'][2] }.min;delta=[0,front['pos'][2]+2-old_z].max
    next if delta==0
    parts.select { |q| q['name'].start_with?(prefix+' ') && ['Cajas de cajones','Fondos de cajones'].include?(q['tag']) }.each do |q|
     q['pos'][2]+=delta;q['size'][2]-=delta if q['tag']=='Cajas de cajones'
    end
    parts.select { |q| q['name'].start_with?('Corredera ') && (q['pos'][2]-old_z-Float(p['drawer_bottom'])).abs<0.01 && q['pos'][0]>=front['pos'][0] && q['pos'][0]<=front['pos'][0]+front['size'][0] }.each { |q| q['pos'][2]+=delta }
   end
   rows=[]
   fronts.each do |front|
    drawer=front['tag']=='Frentes de cajones';bottom=!drawer && DoorHardware.swing(front['name'],p)=='up'
    prefix=front['name'].sub(/ Cajón \d+ Frente\z/,'')
    siblings=fronts.select { |q| q['tag']=='Frentes de cajones' && q['name'].sub(/ Cajón \d+ Frente\z/,'')==prefix }
    highest=!drawer || siblings.max_by { |q| q['pos'][2] }.equal?(front)
    next if drawer && (location=='top_only' && !highest || location=='between_only' && highest)
    edge=front['pos'][2]+(bottom ? 0 : front['size'][2]);y=front['pos'][1]+front['size'][1]
    row=rows.find { |r| r[:bottom]==bottom && r[:highest]==highest && (r[:edge]-edge).abs<0.01 && (r[:y]-y).abs<0.01 }
    row||=begin;v={bottom:bottom,highest:highest,edge:edge,y:y,fronts:[]};rows<<v;v;end
    row[:fronts]<<front
   end
   envelopes=[]
   if wood
    rows=rows.flat_map do |row|
     ordered=row[:fronts].sort_by { |front| front['pos'][0] }
     ordered.slice_when { |left,right| right['pos'][0]-left['pos'][0]-left['size'][0]>t+20 }.map { |run| row.merge(fronts:run) }
    end
   end
   rows.each_with_index do |row,index|
    fs=row[:fronts];bottom=row[:bottom];y=row[:y];edge=row[:edge]
    gap=top_gap
    unless row[:highest]
     visible=Planner.number(p,'gola_between_gap',15,30)
     # La separación pedida incluye la luz que ya existe entre los frentes.
     clearances=fs.map do |front|
      prefix=front['name'].sub(/ Cajón \d+ Frente\z/,'')
      above=fronts.select { |f| f['tag']=='Frentes de cajones' && f['name'].sub(/ Cajón \d+ Frente\z/,'')==prefix && f['pos'][2]>front['pos'][2] }.min_by { |f| f['pos'][2] }
      above ? above['pos'][2]-edge : Float(p['gap'])
     end
     raise 'Los frentes alineados requieren luces iguales para compartir gola.' if clearances.max-clearances.min>0.01
     gap=visible-clearances.first
     raise 'La separación entre frentes no deja agarre suficiente.' if gap<=0 || (wood && gap<=t)
    end
    x=fs.map { |f| f['pos'][0] }.min;right=fs.map { |f| f['pos'][0]+f['size'][0] }.max
    intervals=fs.map { |f| [f['pos'][0],f['pos'][0]+f['size'][0]] }.sort
    raise 'Para compartir gola, alineá los frentes sin columnas vacías intermedias.' if intervals.each_cons(2).any? { |a,b| b[0]-a[1]>t+20 }
    # La faja delantera se retira detrás de la gola manteniendo su sección y apoyo superior.
    parts.select { |q| q['tag']=='Fajas' && q['name'].match?(/delantera/) }.each do |q|
     next if q['name']=='Faja delantera para cepillar'
     next unless q['pos'][2]<edge && q['pos'][2]+q['size'][2]>edge-100
     q['pos'][1]=[q['pos'][1],y+depth].max
     rear=parts.find { |r| r['tag']=='Fajas' && r['name'].match?(/trasera/) }
     raise 'No queda profundidad entre las fajas y la gola.' if rear && q['pos'][1]+q['size'][1]>=rear['pos'][1]
    end
    # Respetar techo/piso/separador: apoyar la gola debajo/encima de la placa.
    parts.select { |q| q['role']=='panel' && !%w[Puertas].include?(q['tag']) && !q['tag'].include?('cajones') && q['size'].each_with_index.min[1]==2 }.each do |q|
     a=q['pos'];s=q['size'];next unless a[0]<right && a[0]+s[0]>x && a[1]<y+depth && a[1]+s[1]>y
     if !bottom && a[2]<edge && a[2]+s[2]>=edge-2;edge=[edge,a[2]].min
     elsif bottom && a[2]<=edge+2 && a[2]+s[2]>edge;edge=[edge,a[2]+s[2]].max;end
    end
    # La gola superior llega al borde real del casco. No usar la luz perimetral
    # del frente como remate: dejaría una pestaña de lateral sobre el calado.
    profile_edge=edge
    if wood && !bottom && row[:highest] && (Float(p['height'])-row[:edge]).abs<=Float(p['gap'])+0.1 && (edge-row[:edge]).abs<0.01
     profile_edge=Float(p['height'])
    end
    # Extremos interiores o calado de punta a punta.
    lt=p['left_side'] ? t : 0;rt=p['right_side'] ? t : 0;w=Float(p['width'])
    if span=='through' && (!wood || (x<=lt+20 && right>=w-rt-20))
     raise 'Gola de punta a punta: los frentes de esa fila deben cubrir todo el ancho del módulo.' unless x<=lt+20 && right>=w-rt-20
     x=0.0;right=w
    else
     x=[x,lt].max;right=[right,w-rt].min
     parts.select { |q| q['role']=='panel' && q['size'].each_with_index.min[1]==0 && q['tag']=='Estructura' }.each do |q|
      a=q['pos'];s=q['size'];next unless a[2]<edge && a[2]+s[2]>edge-100
      x=[x,a[0]+s[0]].max if a[0]<=x && a[0]+s[0]>x
      right=[right,a[0]].min if a[0]<right && a[0]+s[0]>=right
     end
     if wood && span=='through'
      x=0.0 if fs.first['pos'][0]<=lt+20
      right=w if fs.last['pos'][0]+fs.last['size'][0]>=w-rt-20
     end
    end
    length=right-x;raise 'La gola Euro supera la tira de 3000 mm; dividí el módulo.' if !wood && length>3000
    raise 'No queda ancho para la gola.' if length<40
    height=wood ? Planner.number(p,row[:highest] ? 'melamine_l_height' : 'melamine_l_between_height',30,200) : (row[:highest] ? 71.8 : 72.8)
    raise "La altura total de la L debe ser al menos #{(gap+t+(profile_edge-edge).abs).round(1)} mm para cubrir agarre, espesor y llegada al borde superior." if wood && height<gap+t+(profile_edge-edge).abs
    raise 'La luz de agarre debe ser menor que la altura del perfil Euro.' if !wood && gap>=height
    z=bottom ? edge : profile_edge-height
    env={'pos'=>[x,y,z],'size'=>[length,depth,height]};envelopes<<env
    fs.each do |front|
     if bottom
      top=front['pos'][2]+front['size'][2];front['pos'][2]=edge+gap;front['size'][2]=top-front['pos'][2]
     else;front['size'][2]=edge-gap-front['pos'][2];end
     raise "#{front['name']}: no queda altura de frente para la gola." if front['size'][2]<80
     next unless front['tag']=='Frentes de cajones'
     prefix=front['name'].sub(/ Frente\z/,'')
     limit=[front['pos'][2]+front['size'][2]-Float(p['drawer_top_gap']),z-2].min
     parts.select { |q| q['tag']=='Cajas de cajones' && q['name'].start_with?(prefix+' ') }.each do |box|
      box_limit=limit
      parts.select { |q| q['tag']=='Fajas' || (q['tag']=='Estructura' && q['size'].each_with_index.min[1]==2) }.each do |q|
       xy=2.times.all? { |i| box['pos'][i]<q['pos'][i]+q['size'][i] && box['pos'][i]+box['size'][i]>q['pos'][i] }
       box_limit=[box_limit,q['pos'][2]-2].min if xy && q['pos'][2]>box['pos'][2]
      end
      box['size'][2]=[box['size'][2],box_limit-box['pos'][2]].min
      raise "#{prefix}: la gola deja una caja demasiado baja. Aumentá altura del frente o reducí altura de gola / reserva superior." if box['size'][2]<Float(p['drawer_bottom'])+35
     end
    end
    if wood && generate
     material=p[source=='front' ? 'front_material' : 'material']
     specs=[['Base horizontal',[x,y,bottom ? edge+height-t : profile_edge-height],[length,depth,t],['y-']],['Faja posterior',[x,y+depth-t,bottom ? edge : profile_edge-height+t],[length,t,height-t],[bottom ? 'z-' : 'z+']]]
     specs.each do |suffix,pos,size,edges|
      name="Gola melamina L #{index+1} · #{suffix}"
      adjustment=p.fetch('part_adjustments',{}).fetch(name,{})
      raise "#{name}: ajustá la L desde Frentes y herrajes para conservar su encastre y calados." if adjustment.values.any? { |v| Float(v)!=0 }
      chosen=p.fetch('edge_overrides',{}).fetch(name,edges)
      raise "Cantos inválidos para #{name}." unless chosen.is_a?(Array) && chosen.all? { |e| Planner.allowed_edges(size).include?(e) }
      parts<<{'name'=>name,'pos'=>pos,'size'=>size,'base_pos'=>pos.dup,'base_size'=>size.dup,'role'=>'panel','tag'=>'Gola de melamina','material'=>material,'edges'=>chosen,'default_edges'=>edges}
     end
    elsif !wood && generate && p['hardware']
     wall=1.5
     segments=[[[0,depth-wall,0],[length,wall,height]],[[0,0,0],[length,depth-wall,wall]]]
     segments<<[[0,0,height-wall],[length,depth-wall,wall]] unless row[:highest]
     segments=segments.map { |pos,size| [[pos[0],pos[1],height-pos[2]-size[2]],size] } if bottom
     code=row[:highest] ? 'GS' : 'GM'
     parts<<{'name'=>"Grupo Euro Gola #{code} #{finish} · corte #{length.round(2)} mm · esquemática",'pos'=>[x,y,z],'size'=>[length,depth,height],'segments'=>segments,'role'=>'hardware','tag'=>'Perfiles de agarre','material'=>finish,'edges'=>[],'default_edges'=>[]}
    end
   end
   parts.select { |q| q['role']=='panel' && q['tag']!='Gola de melamina' }.each do |part|
    hits=envelopes.select { |e| MelamineL.overlap?(e,part) };next if hits.empty?
    unless part['tag']=='Estructura' && part['size'].each_with_index.min[1]==0
     raise "La gola cruza #{part['name']}. Ajustá ese estante, frente o separador antes de generar."
    end
    cuts=hits.map { |e| [e['pos'][2]-part['pos'][2],e['pos'][2]+e['size'][2]-part['pos'][2],e['pos'][1]+e['size'][1]-part['pos'][1]] }
    part['outline']=outline(part['size'],cuts)
    part['machining_note']='Calado frontal para gola; verificar tolerancia con el perfil real.'
   end
   # Las dos placas de cada L se tocan por sus cantos; verificar perfiles superpuestos.
   envelopes.combination(2) { |a,b| raise 'Las golas se superponen: revisá las alturas de los frentes.' if MelamineL.overlap?(a,b) }
  end
  def self.outline(size,cuts)
   _t,d,h=size
   cuts=cuts.map { |a,b,depth| [[0,a].max,[h,b].min,[0,depth].max] }.select { |a,b,depth| b>a && depth>0 }
   raise 'El calado de gola atraviesa toda la profundidad del lateral.' if cuts.any? { |a,b,depth| depth>=d }
   levels=([0.0,h]+cuts.flat_map { |a,b,_| [a,b] }).uniq.sort
   spans=levels.each_cons(2).map { |a,b| [a,b,cuts.select { |lo,hi,_| lo<(a+b)/2 && hi>(a+b)/2 }.map(&:last).max||0.0] }
   points=[];spans.each { |a,b,depth| points<<[depth,a] unless points.last==[depth,a];points<<[depth,b] }
   points<<[d,h];points<<[d,0.0]
   points
  end
 end
end
