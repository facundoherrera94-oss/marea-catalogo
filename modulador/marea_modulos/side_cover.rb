# encoding: UTF-8
module Marea::Modulos
 module SideCover
  def self.extensions(p)
   side=p['side_cover']
   over=p['cap_enabled'] ? p['cap_overhang'].to_f : 0
   %w[left right].map do |s|
    cover=[s,'both'].include?(side) ? p['side_cover_thickness'].to_f : 0
    filler=[s,'both'].include?(p['filler_side']) ? p["filler_#{s}_width"].to_f : 0
    [over,cover+filler].max
   end
  end
  def self.add_fillers(data)
   p=data['parameters']
   selected=p.fetch('filler_side','none')
   return if selected=='none'
   raise 'Elegí un lado para el doble espesor.' unless %w[left right both].include?(selected)
   raise 'El doble espesor requiere un módulo recto.' unless p['module_type']=='cabinet' && p['corner_type']=='none'
   t=p['thickness'].to_f
   base=p['base_mode']=='none' ? 0 : p['base_height'].to_f
   parts=data['parts']
   fronts=parts.select { |q| ['Puertas','Puertas corredizas','Frentes de cajones'].include?(q['tag']) && q['role']=='panel' }
   %w[left right].each do |s|
    next unless [s,'both'].include?(selected)
    left=s=='left'
    label=left ? 'izquierdo' : 'derecho'
    side=parts.find { |q| q['name']=="Lateral #{label}" }
    raise "El doble espesor necesita el lateral #{label} del casco." unless side
    width=Planner.number(p,"filler_#{s}_width",1,3000)
    depth=Planner.number(p,"filler_#{s}_depth",1,p['depth'].to_f)
    cover=[s,'both'].include?(p['side_cover']) ? p['side_cover_thickness'].to_f : 0
    outer=left ? -cover-width : p['width'].to_f+cover
    front=fronts.map { |q| q['pos'][1] }.min || side['pos'][1]
    raise "La profundidad del listón #{label} supera el fondo disponible." if front+depth>p['depth'].to_f+0.001
    height=p['height'].to_f-base
    height-=p['cap_thickness'].to_f if p['cap_enabled'] && p['cap_overhang'].to_f>cover
    add=lambda do |suffix,x,y,w,d,axis,edges|
     name="Doble espesor #{label}"+suffix
     chosen=p.fetch('edge_overrides',{}).fetch(name,edges)
     allowed=Planner.allowed_edges([w,d,height],axis)
     raise "Cantos inválidos para #{name}." unless chosen.is_a?(Array) && (chosen-allowed).empty?
     parts<<{'name'=>name,'pos'=>[x,y,base],'size'=>[w,d,height],
             'thickness_axis'=>axis,'role'=>'panel','tag'=>'Dobles espesores','material'=>p['front_material'],
             'edges'=>chosen,'default_edges'=>edges.dup,'machining_note'=>'Listón frontal de compensación por encima del zócalo.'}
    end
    if width==t
     add.call('',outer,front,width,depth,0,%w[y-])
    elsif depth==t
     add.call('',outer,front,width,depth,1,[left ? 'x+' : 'x-'])
    else
     raise "Para una sola tira usá #{t} mm de ancho o de profundidad. Para armar en L, ambas medidas deben superar ese espesor." unless width>t && depth>t
     add.call(' · frente',outer,front,width,t,1,[left ? 'x+' : 'x-'])
     add.call(' · retorno',left ? outer+width-t : outer,front+t,t,depth-t,0,[])
    end
   end
  end
  def self.apply(data)
   p=data['parameters'];side=p.fetch('side_cover','none')
   return if side=='none'
   raise 'La tapa lateral requiere un módulo recto.' unless p['module_type']=='cabinet' && p['corner_type']=='none'
   sides={'left'=>['left'],'right'=>['right'],'both'=>%w[left right]}.fetch(side)
   thickness=Planner.number(p,'side_cover_thickness',12,36)
   floor=p['base_mode']=='none' ? 0 : p['base_height'].to_f
   top=p['height'].to_f
   top-=p['cap_thickness'].to_f if p['cap_enabled'] && p['cap_overhang'].to_f>0
   sides.each do |s|
    raise 'Para fijar la tapa desde adentro se necesita el lateral del casco en ese lado.' unless p[s+'_side']
    left=s=='left';name='Tapa lateral '+(left ? 'izquierda' : 'derecha')
    bottom=p['cover_'+s+'_bottom']=='floor' ? 0 : floor
    body=data['parts'].find { |q| q['name']==(left ? 'Lateral izquierdo' : 'Lateral derecho') }
    front=case p['cover_'+s+'_front']
    when 'body' then body.fetch('pos')[1]
    when 'front'
     fronts=data['parts'].select { |q| ['Puertas','Puertas corredizas','Frentes de cajones'].include?(q['tag']) && q['role']=='panel' }
     fronts.map { |q| q['pos'][1] }.min || body.fetch('pos')[1]
    else 0
    end
    data['parts']<<{'name'=>name,'pos'=>[left ? -thickness : p['width'].to_f,front,bottom],
     'size'=>[thickness,p['depth'].to_f-front,top-bottom],'role'=>'panel','tag'=>'Tapas','material'=>p['front_material'],
     'edges'=>%w[y- z+ z-],'default_edges'=>%w[y- z+ z-],
     'machining_note'=>'Panel exterior. Fijar desde el interior del lateral del casco. Cara vista sin perforaciones.'}
   end
  end
 end
end
