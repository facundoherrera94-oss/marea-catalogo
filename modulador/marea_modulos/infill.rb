# encoding: UTF-8
module Marea
 module Modulos
  module Infill
   def self.num(p,key,min,max);Planner.number(p,key,min,max);end
   def self.count(p,key,min,max)
    value=num(p,key,min,max);raise "#{key}: usá una cantidad entera." unless value==value.to_i;value.to_i
   end
   def self.frame(points)
    origin=points[0];right=points[1]
    raise 'Los dos puntos inferiores deben estar a la misma altura.' if (right[2]-origin[2]).abs>2
    dx=right[0]-origin[0];dy=right[1]-origin[1];width=Math.hypot(dx,dy)
    raise 'El vano debe tener al menos 100 mm de ancho.' if width<100
    xaxis=[dx/width,dy/width,0.0];yaxis=[-dy/width,dx/width,0.0]
    result={'origin'=>origin,'xaxis'=>xaxis,'yaxis'=>yaxis,'width'=>width}
    if points.length>=3
     height=points[2][2]-origin[2]
     distance=points[2].zip(origin).each_with_index.sum { |(a,b),i| (a-b)*yaxis[i] }
     raise 'Elegí el borde superior en el mismo plano frontal.' if distance.abs>2
     raise 'El alto libre debe ser al menos 80 mm.' if height<80
     result['height']=height
    end
    if points.length>=4
     depth=points[3].zip(origin).each_with_index.sum { |(a,b),i| (a-b)*yaxis[i] }
     raise 'Indicá el límite posterior, hacia adentro del mueble (mínimo 30 mm).' if depth<30
     result['depth']=depth
    end
    result
   end
   def self.sliding(p,w,h,d)
    raise 'Classic utiliza melamina de 18 mm.' unless Float(p['thickness'])==18
    setback=num(p,'classic_setback',0,1200)
    raise 'El vano necesita 72 mm libres además del retiro frontal.' if setback+Classic::RESERVE>d
    raise 'Terminación de aluminio inválida.' unless %w[Aluminio Negro].include?(p['classic_finish'])
    raise 'Orden de hojas inválido.' unless %w[standard reverse].include?(p['classic_track'])
    n=count(p,'sliding_leaves',2,3)
    sizes=Classic.dimensions(w,h,n)
    p.merge!('front_system'=>'euro_classic','brand'=>'Euro','handle_style'=>'none',
      'edge_reduce'=>false,'classic_summary'=>sizes,'columns'=>[])
    parts=[]
    Classic.append_front(parts,p,sizes,0.0,h)
    # El origen de Completar espacio es la cara interna del lateral izquierdo.
    parts.each do |part|
      part['pos'][0]-=18.0
      part['pos'][1]+=setback
      if part['tag']=='Perfiles Classic'
        part['material']=p['classic_finish']
        part['name']+=" · #{p['classic_finish']}"
      end
    end
    kit=sizes['kit']+(n==3 ? ' + CLH' : '')
    summary=["Euro Classic · #{n} hojas de 18 mm · #{kit}",
      "Placas: #{sizes['panel_width'].round(2)} × #{sizes['panel_height'].round(2)} mm.",
      "Guías superior e inferior: #{sizes['rail_length'].round(2)} mm cada una.",
      "#{2*n} perfiles manija de #{sizes['handle_length'].round(2)} mm · #{p['classic_finish']}.",
      "Reserva desde el frente: #{setback+Classic::RESERVE} mm. Interior disponible: #{(d-setback-Classic::RESERVE).round(2)} mm.",
      "Comprobá el recorrido frente a los cajones y los apoyos de las guías en el vano."]
    summary << 'Vista y despiece solo de placas: herrajes desactivados.' unless p['hardware']
    labels=parts.select { |part| part['tag']=='Puertas corredizas' }.map do |leaf|
      {'pos'=>[leaf['pos'][0]+leaf['size'][0]/2,setback-10,h/2],'text'=>leaf['name']}
    end
    Details.apply({'parameters'=>p,'parts'=>parts,'classic'=>sizes,'annotations'=>labels,'infill_summary'=>summary})
   end
   def self.plan(input)
    p=Marshal.load(Marshal.dump(Planner::DEFAULTS)).merge(Marshal.load(Marshal.dump(input)))
    p['module_type']='infill';p['base_mode']='none';p['suspended']=false
    w=num(p,'width',100,4000);h=num(p,'height',80,3000);d=num(p,'depth',30,1200)
    t=num(p,'thickness',12,30);g=num(p,'gap',0.5,20);num(p,'edge_thickness',0.1,3)
    raise 'Completá un nombre de 1 a 50 caracteres.' if p['name'].to_s.strip.empty? || p['name'].to_s.length>50
    mat=p['material'].to_s.strip;front=p['front_material'].to_s.strip
    raise 'Completá los materiales (máximo 80 caracteres).' if [mat,front].any? { |s| s.empty? || s.length>80 }
    parts=[];annotations=[];summary=[]
    add=lambda do |name,pos,size,tag,material,edges=[],role='panel'|
     raise "#{name}: no queda espacio para la pieza." unless size.all? { |v| v.finite? && v>0.5 }
     defaults=edges.dup
     if role=='panel'
      overrides=p['edge_overrides'];raise 'Cantos inválidos.' unless overrides.is_a?(Hash)
      edges=overrides.fetch(name,edges)
      raise "Cantos inválidos: #{name}." unless edges.is_a?(Array) && edges.all? { |e| Planner.allowed_edges(size).include?(e) }
     end
     parts << {'name'=>name,'pos'=>pos,'size'=>size,'tag'=>tag,'material'=>material,'edges'=>edges,'default_edges'=>defaults,'role'=>role}
    end
    kind=p['infill_kind']
    return sliding(p,w,h,d) if kind=='sliding'
    p.delete('classic_summary')
    p['front_system']='columns'
    raise 'Contenido de vano inválido.' unless %w[doors drawers divisions].include?(kind)
    if kind=='divisions'
     nx=count(p,'infill_vertical',0,12);nz=count(p,'infill_horizontal',0,15)
     raise 'Indicá al menos una división vertical u horizontal.' if nx+nz==0
     cw=(w-nx*t)/(nx+1);ch=(h-nz*t)/(nz+1)
     fit=num(p,'infill_fit_gap',0,3);front_ret=num(p,'infill_front_setback',0,600);rear=num(p,'infill_rear_setback',0,600)
     depth=d-front_ret-rear
     raise 'Los vanos libres deben tener al menos 40 mm y las piezas al menos 40 mm de profundidad.' if [cw-2*fit,ch,depth].min<40
     nx.times { |i| add.call("División vertical #{i+1}",[(i+1)*cw+i*t,front_ret,fit],[t,depth,h-2*fit],'Divisiones de vano',mat,['y-']) }
     (nx+1).times do |i|
      nz.times { |j| add.call("V#{i+1} División horizontal #{j+1}",[i*(cw+t)+fit,front_ret,(j+1)*ch+j*t],[cw-2*fit,depth,t],'Divisiones de vano',mat,['y-']) }
     end
     summary << "#{nx+1} columnas de #{cw.round(2)} mm libres × #{nz+1} filas de #{ch.round(2)} mm libres."
     summary << "Profundidad de piezas: #{depth.round(2)} mm. #{parts.length} piezas; espesor #{t} mm."
     (nx+1).times { |i| annotations << {'pos'=>[i*(cw+t)+cw/2,-15,0],'text'=>"#{cw.round(1)} mm"} }
     (nz+1).times { |j| annotations << {'pos'=>[-20,-15,j*(ch+t)+ch/2],'text'=>"#{ch.round(1)} mm"} }
    else
     fit=p['infill_fit'];raise 'Montaje inválido.' unless %w[inset overlay].include?(fit)
     gaps=%w[left right bottom top].map { |side| num(p,'infill_gap_'+side,0.5,20) }
     covers=%w[left right bottom top].map { |side| fit=='overlay' ? num(p,'infill_cover_'+side,0,100) : 0.0 }
     left=-covers[0]+gaps[0];right=w+covers[1]-gaps[1];bottom=-covers[2]+gaps[2];top=h+covers[3]-gaps[3]
     front_y=fit=='overlay' ? -(t+g) : 0.0
     if kind=='doors'
      count_doors=count(p,'infill_doors',1,2);dw=(right-left-(count_doors-1)*g)/count_doors;dh=top-bottom
      raise 'No queda espacio para las puertas (mínimo 60 × 80 mm).' if dw<60 || dh<80
      swing=p['infill_swing'];raise 'Apertura inválida.' unless %w[left right up down].include?(swing)
      p['columns']=[{'kind'=>'shelves','shelves'=>0,'doors'=>count_doors,'drawers'=>0,'door_swing'=>swing,'pistons'=>p.fetch('infill_pistons',2)}]
      nh=count(p,'hinges',2,6)
      count_doors.times do |i|
       x=left+i*(dw+g)
       add.call("C1 Puerta #{i+1}",[x,front_y,bottom],[dw,t,dh],'Puertas',front,%w[x- x+ z- z+])
       next unless p['hardware']
       hinge_left=count_doors==2 ? i==0 : swing=='left'
       margin=[70.0,dh/4].min;mx=[18.0,(dw-35)/2].min
       nh.times do |j|
        add.call("Bisagra cazoleta #{p['brand']} #{fit=='inset' ? 'para embutida ' : ''}· esquemática",[hinge_left ? x+mx : x+dw-mx-35,front_y+t,bottom+margin+(dh-2*margin)*j/(nh-1)],[35,25,12],'Herrajes','Bisagra cazoleta',[],'hardware')
       end
      end
     else
      n=count(p,'infill_drawers',1,12);side=num(p,'drawer_side_gap',5,30);dd=num(p,'drawer_depth',100,1100);rear=num(p,'drawer_rear_gap',5,100)
      bt=num(p,'drawer_bottom',3,30);topgap=num(p,'drawer_top_gap',15,100)
      by=fit=='inset' ? t+g : g;bw=w-2*side
      raise 'La corredera/caja no entra: elegí una corredera más corta, aumentá profundidad o reducí reserva trasera.' if by+dd+rear>d
      raise 'No queda ancho para las cajas.' if bw-2*t<40 || dd-2*t<40
      total=top-bottom-(n-1)*g;raw=p['infill_heights'].to_s.strip
      heights=raw.empty? ? Array.new(n,nil) : raw.split(/[;,\s]+/).map { |v| v=='*' ? nil : Float(v) }
      raise "Ingresá #{n} alturas de frente, de abajo hacia arriba." unless heights.length==n
      if heights.include?(nil)
       share=(total-heights.compact.sum)/heights.count(nil);heights.map! { |v| v.nil? ? share : v }
      end
      raise "Las alturas deben ser positivas y sumar #{total.round(2)} mm, descontando luces." unless heights.all? { |v| v.finite? && v>0 } && (heights.sum-total).abs<0.01
      p['columns']=[{'kind'=>'drawers','shelves'=>0,'doors'=>0,'drawers'=>n,'drawer_heights'=>raw,'cutlery'=>p.fetch('infill_cutlery',{})}]
      heights.each_with_index do |dh,i|
       z=bottom+heights.take(i).sum+i*g;bz=[0.0,z].max+g;boxh=[h,z+dh].min-bz-topgap
       raise "Cajón #{i+1}: no queda altura para la caja." if boxh<bt+35
       label="C1 Cajón #{i+1}"
       add.call(label+' Frente',[left,front_y,z],[right-left,t,dh],'Frentes de cajones',front,%w[x- x+ z- z+])
       add.call(label+' Lateral I',[side,by,bz],[t,dd,boxh],'Cajas de cajones',mat,['z+'])
       add.call(label+' Lateral D',[side+bw-t,by,bz],[t,dd,boxh],'Cajas de cajones',mat,['z+'])
       add.call(label+' Contrafrente',[side+t,by,bz],[bw-2*t,t,boxh],'Cajas de cajones',mat,['z+'])
       add.call(label+' Trasera',[side+t,by+dd-t,bz],[bw-2*t,t,boxh],'Cajas de cajones',mat,['z+'])
       add.call(label+' Fondo embutido',[side+t,by+t,bz],[bw-2*t,dd-2*t,bt],'Fondos de cajones',mat)
       if p['hardware']
        [0,w-side].each_with_index { |x,j| add.call("Corredera #{p['brand']} #{dd.to_i} mm #{j==0 ? 'I' : 'D'} · esquemática",[x,by,bz+bt],[side,dd,12],'Herrajes','Corredera',[],'hardware') }
       end
      end
     end
     summary << "Montaje #{fit=='inset' ? 'embutido' : 'superpuesto'}. Vano libre: #{w} × #{h} × #{d} mm."
    end
    data=Details.apply({'parameters'=>p,'parts'=>parts})
    if kind!='divisions'
     data['parts'].select { |q| ['Puertas','Frentes de cajones'].include?(q['tag']) }.each do |q|
      text="#{q['size'][0].round(1)} × #{q['size'][2].round(1)} mm"
      summary << q['name']+': '+text
      annotations << {'pos'=>[q['pos'][0]+q['size'][0]/2,q['pos'][1]-10,q['pos'][2]+q['size'][2]/2],'text'=>text}
     end
    end
    data['infill_summary']=summary;data['annotations']=annotations;data
   end
  end
 end
end
