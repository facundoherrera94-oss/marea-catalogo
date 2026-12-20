# encoding: UTF-8
# Euro Classic: fórmulas del instructivo oficial INS_CLASSIC_01, apartados D-F.
# Placas y longitudes de corte calculadas; secciones y accesorios representativos.
module Marea
  module Modulos
    module Classic
      RESERVE=72.0 # manual 71.8 mm; reserva conservadora del espacio libre
      def self.dimensions(width,height,count)
        raise 'Classic admite dos o tres hojas en esta versión.' unless [2,3].include?(count)
        raise 'El vano Classic debe tener entre 400 y 4000 mm de ancho y entre 200 y 2600 mm de alto.' unless width.between?(400,4000) && height.between?(200,2600)
        {'panel_width'=>width/count-(count==3 ? 30.0 : 26.0),
         'panel_height'=>height-30.0,'handle_length'=>height-30.0,'rail_length'=>width-2.0,
         'kit'=>width<=1500 ? 'CL150' : width<=2000 ? 'CL200' : width<=3000 ? 'CL300' : 'CL400',
         'extra_leaf_kits'=>count-2,'leaves'=>count,'opening_width'=>width,'opening_height'=>height,
         'reserve'=>RESERVE}
      end
      def self.append_front(parts,p,measures,floor,ceiling)
        t=18.0;w=measures.fetch('opening_width')+2*t;count=measures.fetch('leaves')
        add=lambda do |name,pos,size,tag,material,role='hardware',edges=[],segments=nil|
          chosen=edges
          if role=='panel' && p['edge_overrides'].key?(name)
            chosen=p['edge_overrides'][name]
            raise "Cantos inválidos para #{name}." unless chosen.is_a?(Array) && chosen.all? { |code| Planner.allowed_edges(size).include?(code) }
          end
          part={'name'=>name,'pos'=>pos,'size'=>size,'tag'=>tag,'material'=>material,'role'=>role,'edges'=>chosen,'default_edges'=>edges}
          part['segments']=segments if segments
          parts << part
        end
        pw=measures['panel_width'];ph=measures['panel_height'];rl=measures['rail_length']
        # Proyección exterior aproximada del perfil MCL18: 18.4 mm por lado.
        extension=18.4; finished=pw+2*extension
        step=(measures['opening_width']-finished)/(count-1)
        panel_z=floor+15.0 # posición de presentación, requiere regulación de ruedas al instalar
        count.times do |i|
          track=count==2 ? (i==0 ? 1 : 0) : (i==1 ? 0 : 1)
          track=1-track if p['module_type']=='infill' && p['classic_track']=='reverse'
          leaf_x=t+i*step
          handle_y=2.0+track*35.9
          panel_y=handle_y+(30.7-t)/2
          panel_x=leaf_x+extension
          add.call("Classic Hoja #{i+1} — placa",[panel_x,panel_y,panel_z],[pw,t,ph],'Puertas corredizas',p['front_material'],'panel',%w[z- z+])
          next unless p['hardware']
          [leaf_x,panel_x+pw].each do |hx|
            add.call("Euro Classic MCL18 manija · corte #{format('%.2f',ph)} mm",[hx,handle_y,panel_z],[extension,30.7,ph],'Perfiles Classic','Aluminio')
            add.call("Euro Classic felpa incluida · largo #{format('%.2f',ph)} mm",[hx,handle_y+1,panel_z],[1,2,ph],'Herrajes Classic','Felpa')
          end
          [panel_x+30,panel_x+pw-50].each do |hx|
            add.call('Euro Classic rueda · esquemática',[hx,panel_y+t,floor+4],[20,8,25],'Herrajes Classic','Rueda')
            add.call('Euro Classic patín · esquemático',[hx,panel_y+5,panel_z+ph-8],[20,8,12],'Herrajes Classic','Patín')
          end
        end
        if p['hardware']
          upper=[[[0,0,27],[rl,71.8,1]],[[0,0,0],[rl,1,27]],[[0,35.4,0],[rl,1,27]],[[0,70.8,0],[rl,1,27]]]
          lower=[[[0,0,0],[rl,39,1]],[[0,0,1],[rl,1.5,4.4]],[[0,37.5,1],[rl,1.5,4.4]]]
          add.call("Euro Classic GSCL guía superior · corte #{format('%.2f',rl)} mm",[t+1,0,ceiling-28],[rl,71.8,28],'Perfiles Classic','Aluminio','hardware',[],upper)
          add.call("Euro Classic GICL guía inferior · corte #{format('%.2f',rl)} mm",[t+1,28,floor],[rl,39,5.4],'Perfiles Classic','Aluminio','hardware',[],lower)
          [t+50,w-t-70].each { |x| add.call('Euro Classic retén del kit base · esquemático',[x,30,floor+1],[20,30,1],'Herrajes Classic','Retén') }
        end
      end
      def self.plan(input)
        p=Marshal.load(Marshal.dump(Planner::DEFAULTS)).merge(Marshal.load(Marshal.dump(input)))
        raise 'Euro Classic: elegí placas de 18 mm.' unless Float(p['thickness'])==18
        raise 'Classic requiere techo completo, piso y ambos laterales para definir el vano.' unless p['top_mode']=='panel' && p['bottom_mode']!='none' && p['left_side'] && p['right_side']
        raise 'Para Classic desactivá Descontar espesor del canto: las placas usan la medida de corte del instructivo.' if p['edge_reduce']
        count=Float(p['sliding_leaves'])
        raise 'Classic admite dos o tres hojas.' unless [2,3].include?(count)
        count=count.to_i
        # Preservar la configuración batiente original para poder volver a ella.
        core=Marshal.load(Marshal.dump(p));core['front_system']='columns'
        core['_spaces_classic']=true
        core['columns'].each { |c| c['doors']=0 }
        data=Planner.plan_core(core)
        w=Float(p['width']);h=Float(p['height']);d=Float(p['depth']);t=18.0;g=Float(p['gap'])
        base=p['base_mode']=='none' ? 0.0 : Float(p['base_height'])
        floor=base+t; ceiling=h-t
        b=p['back_mode']=='none' ? 0.0 : Float(p['back'])
        measures=dimensions(w-2*t,ceiling-floor,count)
        has_drawers=p['columns'].any? { |c| %w[drawers mixed].include?(c['kind']) && c['drawer_fit']!='internal' }
        old_front=has_drawers ? t+g : 0.0
        raise 'No queda profundidad suficiente detrás del Classic.' if d-b-RESERVE-old_front-Float(p['shelf_setback'])<80
        if has_drawers && !p['drawer_auto']
          needed=RESERVE+old_front+g+Float(p['drawer_depth'])+Float(p['drawer_rear_gap'])
          raise 'El cajón/corredera es demasiado largo para la profundidad disponible detrás del Classic.' if needed>d-b
        end
        # Casco exterior y base: conservar su construcción. El interior se
        # calcula como un volumen abierto dentro del vano, detrás del sistema.
        parts=data['parts'].reject do |part|
          part['tag']=='Bauleras' || part['name'].match?(/\AC\d+ /) || part['name'].start_with?('División ') || part['name'].start_with?('Corredera ')
        end
        body_names=['Lateral izquierdo','Lateral derecho','Piso','Techo']
        parts.each do |part|
          if body_names.include?(part['name'])
            part['pos'][1]-=old_front;part['size'][1]+=old_front
          end
        end
        interior=Marshal.load(Marshal.dump(core))
        interior.merge!('width'=>w-2*t,'height'=>ceiling-floor,'depth'=>d-b-RESERVE,
          'left_side'=>false,'right_side'=>false,'top_mode'=>'none',
          'bottom_mode'=>'none','back_mode'=>'none','back'=>0,'base_mode'=>'none','wall_brackets'=>false)
        interior['_spaces_virtual_sides']=true
        interior['_spaces_virtual_top']=true
        raise 'Classic requiere al menos 150 mm de profundidad útil detrás del sistema y del fondo.' if interior['depth']<150
        interior['columns'].each do |c|
          c['drawer_zone']=Float(c.fetch('drawer_zone',600))-floor if c['kind']=='mixed'
        end
        inner_data=Planner.plan_core(interior)
        p['drawer_depth']=inner_data['parameters']['drawer_depth']
        inner_data['parts'].each do |part|
          part['pos'][0]+=t;part['pos'][1]+=RESERVE;part['pos'][2]+=floor
          parts << part
        end
        # Restituir retiro de patas respecto del nuevo frente del casco.
        feet=parts.select { |part| part['tag']=='Patas' }
        unless feet.empty?
          front_y=feet.map { |part| part['pos'][1] }.min
          desired=front_y-old_front
          desired=[desired,Float(p['base_setback'])+t+5].max if p['leg_plinth']
          feet.each { |part| part['pos'][1]=desired if part['pos'][1]==front_y }
        end
        append_front(parts,p,measures,floor,ceiling)
        measures['note']='Vano rectangular del módulo. Hojas enteras de melamina 18 mm. Perfiles y accesorios esquemáticos; sin perforaciones ni animación. Verificar acceso de cajones con hojas abiertas.'
        p['classic_summary']=measures
        {'parameters'=>p,'parts'=>parts,'classic'=>measures,'regions'=>inner_data.fetch('regions',[]).map { |r| r.merge('x'=>r['x']+t,'z'=>r['z']+floor) }}
      end
    end
  end
end
