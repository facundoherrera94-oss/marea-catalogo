# encoding: UTF-8
module Marea::Modulos
 module PortableWardrobe
  extend self
  def front_plan(p)
   widths=p.fetch('front_sections').map { |v| Float(v) }
   w=Float(p.fetch('width'));h=Float(p.fetch('height'));t=18.0
   raise 'Las tres secciones deben completar el ancho del frente.' unless widths.size==3 && widths.all? { |v| v>2*t } && (widths.sum-w).abs<0.01
   measures=Classic.dimensions(w-2*t,h-2*t,3)
   parts=[]
   panel=lambda do |name,pos,size|
    parts<<{'name'=>name,'pos'=>pos,'size'=>size,'tag'=>'Estructura','material'=>p['material'],'role'=>'panel','edges'=>['y-'],'default_edges'=>['y-']}
   end
   x=0
   widths.each_with_index do |width,i|
    [0,h-t].each { |z| panel.call("Base de guía #{z.zero? ? 'inferior' : 'superior'} #{i+1}",[x,0,z],[width,Classic::RESERVE,t]) }
    x+=width
   end
   [0,w-t].each { |u| panel.call("Jamba #{u.zero? ? 'izquierda' : 'derecha'}",[u,0,t],[t,Classic::RESERVE,h-2*t]) }
   Classic.append_front(parts,p,measures,t,h-t)
   p['classic_summary']=measures
   data={'parameters'=>p,'parts'=>parts,'classic'=>measures,'regions'=>[]}
   Details.motions(data)
   Manufacturing.attach(data)
  end

  def self.split_tall_panels(data)
   parts=data['parts']
   loft=parts.find { |part| part['tag']=='Bauleras' }
   return unless loft
   seam=loft['pos'][2]+loft['size'][2]/2
   data['parts']=parts.flat_map do |part|
    next [part] unless part['size'][2]>BoardLength::LIMIT && (part['name'].start_with?('Lateral ') || part['tag']=='Fondos')
    z=part['pos'][2];top=z+part['size'][2]
    next [part] unless seam.between?(z+18,top-18)
    [[z,seam,'inferior'],[seam,top,'superior']].map do |lo,hi,label|
     piece=Marshal.load(Marshal.dump(part))
     piece['name']+=" · tramo "+label
     piece['pos'][2]=lo;piece['size'][2]=hi-lo
     piece['base_pos']=piece['pos'].dup;piece['base_size']=piece['size'].dup
     inner_edge=(label=='inferior' ? 'z+' : 'z-')
     %w[edges default_edges].each { |k| piece[k]=Array(piece[k])-[inner_edge] }
     piece['machining_note']='Empalme a nivel de la baulera. Definir la unión de montaje antes del corte.'
     piece
    end
   end
  end

  def layout(width,height,depth,left,right,loft,split,material,finish)
   middle=width-left-right
   widths=[left,middle,right]
   raise 'Revisá los anchos de las torres y el vano central.' unless widths.all? { |v| v.between?(200,2600) }
   raise 'Ingresá una baulera de al menos 236 mm y dejá 1200 mm o más al cuerpo inferior.' unless loft>=236 && height-loft>=1200
   raise 'Ingresá material para el interior y para las hojas.' if [material,finish].any? { |m| m.to_s.strip.empty? }
   body_depth=depth-Classic::RESERVE
   common={'category'=>'wardrobe','depth'=>body_depth,'material'=>material,'front_material'=>finish,'hardware'=>true}
   shelf={'kind'=>'shelves','shelves'=>0,'doors'=>0,'drawers'=>3}
   shelf_space=lambda { |entries| shelf.merge('kind'=>'spaces','spaces'=>entries) }
   drawers=shelf_space.call([shelf.merge('kind'=>'drawers','height'=>600,'drawers'=>3),shelf.merge('height'=>'*','shelves'=>3)])
   hanging=shelf_space.call([shelf.merge('height'=>360,'shelves'=>1,'shelf_supports'=>1),shelf.merge('height'=>'*','rod_mode'=>'single')])
   bottom=height-loft
   # The shelf's underside is level with the bottom of the loft front.
   common.merge!('height'=>height,'loft_mode'=>'continuous','loft_clear_height'=>loft-36)
   entries=[
    [common.merge('name'=>'Torre izquierda','wardrobe_component'=>'tower','width'=>left,'columns'=>[drawers]),[0,Classic::RESERVE,0]],
    [common.merge('name'=>'Torre derecha','wardrobe_component'=>'tower','width'=>right,'columns'=>[shelf.merge('shelves'=>5)]),[width-right,Classic::RESERVE,0]],
    [common.merge('name'=>'Uniones centrales y barral','wardrobe_component'=>'bridge','width'=>middle,
      'left_side'=>false,'right_side'=>false,'back_mode'=>'none','back'=>0,'columns'=>[hanging]),[left,Classic::RESERVE,0]]
   ]
   (split ? [[0,bottom],[bottom,loft]] : [[0,height]]).each do |z,h|
    entries<<[common.merge('loft_mode'=>'none','module_type'=>'wardrobe_front','depth'=>Classic::RESERVE,'width'=>width,'height'=>h,'front_sections'=>widths,'name'=>z.zero? ? 'Frente principal' : 'Frente de baulera'),[0,0,z]]
   end
   plans=entries.map { |params,_| Manufacturing.ensure_valid!(Planner.plan(params)) }
   front=plans[3]['parts'].select { |q| q['tag']=='Puertas corredizas' }.first
   # Left profile of the left leaf when parked in front of the middle leaf.
   clear_to=front['pos'][0]-18.4+front['motion']['vector'][0]
   plans.first['parts'].select { |q| q['tag']=='Frentes de cajones' }.each do |q|
    raise 'La hoja abierta o la jamba tapa la cajonera. Reducí el ancho izquierdo.' unless q['pos'][0]>=18 && q['pos'][0]+q['size'][0]<clear_to
   end
   entries
  end
 end
end
