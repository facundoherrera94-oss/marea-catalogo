# encoding: UTF-8
require_relative 'shelf_supports'
require 'digest'
module Marea::Modulos
 module Production
  SLIDES=[250,300,350,400,450,500].freeze
  def self.drawer_length(p,available)
   return Planner.number(p,'drawer_depth',100,1100) unless p['drawer_auto']
   value=SLIDES.select { |n| n<=available+0.001 }.max
   raise "No entra una corredera estándar de 250 mm: quedan #{available.round(1)} mm después del frente, fondo y reserva trasera. Aumentá profundidad o reducí la reserva." unless value
   value.to_f
  end
  def self.add_cap(data,p)
   thickness=Float(p['cap_thickness']);over=Planner.number(p,'cap_overhang',0,100)
   material=p['cap_material'].to_s.strip
   raise 'Completá el material de tapa (hasta 80 caracteres).' if material.empty? || material.length>80
   part={'name'=>'Tapa adicional','pos'=>[-over,-over,Float(p['height'])-thickness],
    'size'=>[Float(p['width'])+2*over,Float(p['depth'])+over,thickness],'tag'=>'Tapas','role'=>'panel','material'=>material,'edges'=>%w[x- x+ y-],'default_edges'=>%w[x- x+ y-],
    'machining_note'=>'Fijar desde abajo a través de las fajas horizontales. Cara superior sin tornillos visibles.'}
   data['parts']<<part
   data['parameters'].merge!(p.slice('cap_enabled','cap_thickness','cap_material','cap_overhang','height'))
   data
  end
  # Uniones ortogonales por contacto de caras. Solo placas del casco, fajas,
  # separadores, fondos y tapa; no herrajes, estantes regulables ni cajones.
  def self.screw_spec(p,thickness,tag)
   return ['Tornillo para fondo 3 × 16 mm',3,16] if tag=='Fondos' && thickness<=6
   ["Tornillo para melamina #{Float(p['screw_diameter']).round(1)} × #{Float(p['screw_length']).round} mm",Float(p['screw_diameter']),Float(p['screw_length'])]
  end
  def self.fasteners(data)
   p=data['parameters'];parts=data['parts'];parts.reject! { |q| q['tag']=='Tornillería' }
   return unless p['screws_enabled'] && p['module_type']=='cabinet'
   spacing=Planner.number(p,'screw_spacing',80,500);margin=Planner.number(p,'screw_edge_margin',20,100)
   Planner.number(p,'screw_length',30,70);Planner.number(p,'screw_diameter',3,7)
   structural=%w[Estructura Fajas Fondos Bauleras]+['Separadores de espacios','Cajas de cajones']
   panels=parts.select { |q| q['role']=='panel' && structural.include?(q['tag']) && !q['rotation_z'] && !q['footprint'] && !q['name'].start_with?('Panel ciego') }
   panels.combination(2) do |a,b|
    sizes=[a['size'],b['size']];thin=sizes.map { |v| v.each_with_index.min[1] };next if thin[0]==thin[1]
    axis=(0..2).find { |i| (a['pos'][i]+a['size'][i]-b['pos'][i]).abs<0.1 || (b['pos'][i]+b['size'][i]-a['pos'][i]).abs<0.1 };next unless axis
    plane=(0..2).to_a-[axis];lo=plane.map { |i| [a['pos'][i],b['pos'][i]].max };hi=plane.map { |i| [a['pos'][i]+a['size'][i],b['pos'][i]+b['size'][i]].min }
    overlap=hi.zip(lo).map { |h,l| h-l };next if overlap.min<2
    long=overlap.each_with_index.max[1];next if overlap[long]<30
    joint_margin=[margin,overlap[long]/4].min
    # Un panel recibe el canto del otro; evitar encuentros de dos cantos.
    receiver=thin[0]==axis ? a : thin[1]==axis ? b : nil;next unless receiver
    rt=receiver['size'][axis];name,diam,length=screw_spec(p,rt,receiver['tag'])
    if [a['tag'],b['tag']].include?('Tapas')
     cap=[a,b].find { |q| q['tag']=='Tapas' };rail=[a,b].find { |q| q['tag']=='Fajas' };next unless cap && rail
     length=[Float(p['screw_length']),rail['size'][2]+cap['size'][2]-4].min
     name="Tornillo fijación tapa desde abajo #{diam.round(1)} × #{length.floor} mm";length=length.floor
    end
    count=[((overlap[long]-2*joint_margin)/spacing).ceil+1,2].max
    count.times do |j|
     pos=[0.0,0.0,0.0];pos[axis]=[a['pos'][axis]+a['size'][axis],b['pos'][axis]+b['size'][axis]].min
     plane.each_with_index { |ax,k| pos[ax]=k==long ? lo[k]+joint_margin+(overlap[k]-2*joint_margin)*j/(count-1) : (lo[k]+hi[k])/2 }
     size=[diam,diam,diam];size[axis]=length
     direction=receiver.equal?(a) ? (a['pos'][axis]<b['pos'][axis] ? 1 : -1) : (b['pos'][axis]<a['pos'][axis] ? 1 : -1)
     # La tapa se atornilla desde la faja, nunca desde su cara superior.
     direction=1 if receiver['tag']=='Tapas'
     pos[axis]-=direction==1 ? rt : length-rt
     plane.each { |ax| pos[ax]-=diam/2 }
     parts<<{'name'=>name,'pos'=>pos,'size'=>size,'role'=>'hardware','tag'=>'Tornillería','material'=>name,'edges'=>[],
      'machining_note'=>"Estimación de unión: #{a['name']} / #{b['name']}. Sin perforación automática.",'purchase_unit'=>'unidad','motion'=>a['motion'] || b['motion']}
    end
   end
   # Fijación de tapa a las fajas por su cara inferior: ambas son horizontales.
   cap=parts.find { |q| q['tag']=='Tapas' }
   if cap
    parts.select { |q| q['tag']=='Fajas' && q['size'][2]<q['size'][1] }.each do |rail|
     maxlen=rail['size'][2]+cap['size'][2]-4
     len=[16,20,25,30,35,40,45,50,60].select { |n| n<=maxlen }.max
     raise 'La tapa es demasiado fina para fijarla con tornillos desde las fajas.' unless len && len>=rail['size'][2]+8
     count=[((rail['size'][0]-2*margin)/spacing).ceil+1,2].max
     count.times do |i|
      pos=[rail['pos'][0]+margin+(rail['size'][0]-2*margin)*i/(count-1)-2,rail['pos'][1]+rail['size'][1]/2-2,rail['pos'][2]]
      name="Tornillo fijación tapa desde abajo 4 × #{len} mm"
      parts<<{'name'=>name,'pos'=>pos,'size'=>[4,4,len],'role'=>'hardware','tag'=>'Tornillería','material'=>name,'edges'=>[],'machining_note'=>'Fijar desde abajo; no atravesar la tapa.','purchase_unit'=>'unidad'}
     end
    end
   end
   parts.select { |q| q['tag']=='Frentes de cajones' }.each do |front|
    prefix=front['name'].sub(/ Frente\z/,'');back=parts.find { |q| q['name']==prefix+' Contrafrente' };next unless back
    maxlen=back['pos'][1]+back['size'][1]-front['pos'][1]-4
    len=[20,25,30,35,40,45,50].select { |n| n<=maxlen }.max
    next unless len && len>back['size'][1]+5
    [0.25,0.75].product([0.25,0.75]).each do |fx,fz|
     name="Tornillo fijación frente de cajón 4 × #{len} mm"
     parts<<{'name'=>name,'pos'=>[back['pos'][0]+back['size'][0]*fx-2,back['pos'][1]+back['size'][1]-len,back['pos'][2]+back['size'][2]*fz-2],'size'=>[4,len,4],'role'=>'hardware','tag'=>'Tornillería','material'=>name,'edges'=>[],'motion'=>front['motion'],'purchase_unit'=>'unidad','machining_note'=>'Fijar desde el interior del cajón; comprobar longitud para no atravesar el frente.'}
    end
   end
  end
  def self.finish(data)
   PortableWardrobe.split_tall_panels(data) if data['parameters']['wardrobe_component']=='tower'
   ShelfSupports.apply(data)
   fasteners(data)
   SideCover.apply(data)
   SideCover.add_fillers(data)
   data['drawer_lengths']=data['parts'].select { |q| q['tag']=='Cajas de cajones' && q['name'].end_with?('Lateral I') }.map { |q| {'name'=>q['name'].sub(' Lateral I',''),'length'=>q['size'][1]} }
   Manufacturing.attach(data)
   if data['parameters']['screws_enabled']
    data['manufacturing']<<{'level'=>'warning','code'=>'screw_estimate','message'=>'Tornillería estimada para uniones ortogonales del casco, fondos y tapa. Incluye cajas y frentes de cajones; no fondos finos de cajón, estantes regulables, piezas con contorno ni fijaciones de herrajes. Revisá el método de unión y la longitud antes de fabricar.'}
   end
   data
  end
  # Conserva dos representaciones laterales, una compra por par en OpenCutList.
  def self.purchase(part)
   name=part['name'].sub(/ · esquemátic[oa]\z/,'')
   if name.start_with?('Corredera ')
    [name.sub(/ [ID]\z/,'')+' · par',2]
   else
    [name,1]
   end
  end
  def self.assembly_parts(data)
   parts=Marshal.load(Marshal.dump(data['parts']));summary=data['classic'] || data['parameters']['classic_summary']
   return parts unless summary
   kit_parts=parts.select { |q| ['Perfiles Classic','Herrajes Classic'].include?(q['tag']) }
   return parts if kit_parts.empty?
   parts-=kit_parts
   # Un conjunto completo por módulo. Para tres hojas la referencia explicita CLH.
   name="Kit Euro Classic #{summary['kit']} completo"+(summary['extra_leaf_kits'].to_i>0 ? " + #{summary['extra_leaf_kits']} CLH" : '')
   name+=" · #{data['parameters']['classic_finish']}" if data['parameters']['module_type']=='infill'
   maxima=3.times.map { |a| kit_parts.map { |q| q['pos'][a]+q['size'][a] }.max }
   parts<<{'name'=>name,'pos'=>[0,0,0],'size'=>maxima,'role'=>'hardware','tag'=>'Kits corredizos','material'=>name,'edges'=>[],
    'assembly'=>kit_parts,'purchase_unit'=>'kit','machining_note'=>"Incluye guías, manijas, felpas, ruedas, patines y retenes representados. Guías: #{summary['rail_length']} mm; manijas: #{summary['handle_length']} mm. Verificar contenido comercial al comprar."}
   parts
  end
 end
end
