# encoding: UTF-8
module Marea
 module Modulos
  module DoorHardware
   def self.config(name,p)
    m=name.match(/\AC(\d+)(?: E(\d+))? Puerta/);return {} unless m
    c=p.fetch('columns',[])[m[1].to_i-1] || {}
    m[2] ? c.fetch('spaces',[])[m[2].to_i-1] || {} : c
   end
   def self.swing(name,p)
    c=config(name,p);s=c.fetch('door_swing','left')
    %w[up down].include?(s) ? s : (c.fetch('doors',0).to_i==2 ? (name.end_with?('Puerta 1') ? 'left' : 'right') : s)
   end
   def self.rotation(point,pivot,angle)
    a=angle*Math::PI/180;y=point[1]-pivot[1];z=point[2]-pivot[2]
    [point[0],pivot[1]+y*Math.cos(a)-z*Math.sin(a),pivot[2]+y*Math.sin(a)+z*Math.cos(a)]
   end
   def self.piston_primitives(motion,percentage=0)
    a=motion['fixed'];b=rotation(motion['moving'],motion['pivot'],motion['angle']*Float(percentage)/100)
    # Longitud gráfica: cuerpo y vástago se unen manteniendo diámetros constantes.
    body_length=motion['body_length'];length=Math.sqrt(a.zip(b).sum { |x,y| (x-y)**2 })
    split=a.each_with_index.map { |v,i| v+(b[i]-v)*[body_length/length,0.8].min }
    shapes=[{'kind'=>'cylinder','a'=>a,'b'=>split,'radius'=>7,'color'=>motion['inverse'] ? '#59545f' : '#939ba0'},
     {'kind'=>'cylinder','a'=>split,'b'=>b,'radius'=>3,'color'=>'#d7dde0'},
     {'kind'=>'cylinder','a'=>[a[0]-5,a[1],a[2]],'b'=>[a[0]+5,a[1],a[2]],'radius'=>7,'color'=>'#454b50'},
     {'kind'=>'cylinder','a'=>[b[0]-5,b[1],b[2]],'b'=>[b[0]+5,b[1],b[2]],'radius'=>7,'color'=>'#454b50'}]
    origin=motion.fetch('origin',[0,0,0])
    shapes.each { |q| %w[a b].each { |key| q[key]=q[key].each_with_index.map { |v,i| v-origin[i] } } }
    shapes
   end
   def self.apply(data)
    p=data['parameters'];parts=data['parts'];doors=parts.select { |q| q['tag']=='Puertas' }
    hinges=parts.select { |q| q['name'].include?('Bisagra cazoleta') }
    doors.each do |door|
     direction=swing(door['name'],p);x,y,z=door['pos'];w,t,h=door['size']
     mine=hinges.select { |q| q['pos'][0].between?(x-1,x+w+1) && (q['pos'][1]-y-t).abs<1 && q['pos'][2].between?(z-1,z+h+1) }
     mine.each_with_index do |hinge,i|
      if %w[up down].include?(direction)
       margin=[70.0,w/4].min
       hinge['pos']=[x+margin+(w-2*margin)*i/[mine.length-1,1].max-17.5,y+t,z+(direction=='up' ? h-40 : 5)]
      else
       hinge['pos'][2]=[hinge['pos'][2],z+h-35].min
      end
     end
     next unless %w[up down].include?(direction) && p['hardware']
     c=config(door['name'],p);n=Float(c.fetch('pistons',2))
     raise 'Elegí uno o dos pistones por puerta.' unless [1,2].include?(n)
     raise 'El pistón necesita una puerta de al menos 120 × 150 mm.' if w<120 || h<150
     pivot=[x,y,direction=='up' ? z+h : z];angle=direction=='up' ? -90.0 : 90.0
     setback=[Float(p['depth'])*0.2,100.0].min
     [35,w-35].take(n.to_i).each_with_index do |offset,i|
      anchor=[x+offset,y+t+setback,direction=='up' ? z+h*0.75 : z+h*0.25]
      endp=[x+offset,y+t,direction=='up' ? z+h*0.4 : z+h*0.6]
      length=Math.sqrt(anchor.zip(endp).sum { |a,b| (a-b)**2 })
      motion={'kind'=>'piston','id'=>door['name'],'fixed'=>anchor,'moving'=>endp,'pivot'=>pivot,'angle'=>angle,'body_length'=>length*0.65,'inverse'=>direction=='down'}
      origin=3.times.map { |axis| [anchor[axis],endp[axis]].min-7 }
      size=3.times.map { |axis| (anchor[axis]-endp[axis]).abs+14 }
      motion['origin']=origin
      primitives=piston_primitives(motion)
      name="#{door['name']} · Pistón #{direction=='up' ? 'común' : 'de fuerza inversa'} #{p['brand']} #{i+1} · esquemático"
      parts << {'name'=>name,'pos'=>origin,'size'=>size,'tag'=>'Pistones','material'=>direction=='up' ? 'Pistón común' : 'Pistón de fuerza inversa','role'=>'hardware','edges'=>[],'default_edges'=>[],'primitives'=>primitives,'motion'=>motion}
     end
    end
    parts.each do |q|
     if q['name'].include?('Bisagra cazoleta')
      q['size']=[35,25,35]
      q['primitives']=[{'kind'=>'tube','a'=>[17.5,0,17.5],'b'=>[17.5,5,17.5],'radius'=>17.5,'inner'=>13,'color'=>'#aab1b5'},
       {'kind'=>'cylinder','a'=>[17.5,4,17.5],'b'=>[17.5,5,17.5],'radius'=>13,'color'=>'#707b83'},
       {'kind'=>'box','pos'=>[12.5,5,13.5],'size'=>[10,17,8],'color'=>'#7a838a'},
       {'kind'=>'box','pos'=>[5,22,8],'size'=>[25,3,19],'color'=>'#aab1b5'}]
     elsif q['name'].include?('Corredera') && q['role']=='hardware'
      w,d,h=q['size'];q['primitives']=[{'kind'=>'box','pos'=>[0,0,0],'size'=>[w*0.3,d,h],'color'=>'#77818a'},
       {'kind'=>'box','pos'=>[w*0.3,3,h*0.16],'size'=>[w*0.35,d-6,h*0.68],'color'=>'#c2c7cb'},
       {'kind'=>'box','pos'=>[w*0.65,7,h*0.3],'size'=>[w*0.35,d-14,h*0.4],'color'=>'#66717a'}]
     end
    end
   end
  end
 end
end
