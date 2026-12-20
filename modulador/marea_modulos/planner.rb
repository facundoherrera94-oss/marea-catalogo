# encoding: UTF-8
require_relative 'classic'
require_relative 'portable_wardrobe'
require_relative 'rods'
require_relative 'spaces'
require_relative 'plinth'
require_relative 'details'
require_relative 'infill'
require_relative 'wall_brackets'
require_relative 'corners'
require_relative 'production'
require_relative 'side_cover'
# Motor independiente de SketchUp. Todas las medidas están en mm.
module Marea
  module Modulos
    module Planner
      DEFAULTS = {
        'filler_side'=>'none','filler_left_width'=>18,'filler_right_width'=>18,'filler_left_depth'=>50,'filler_right_depth'=>50,
        'width_mode'=>'body','side_cover'=>'none','cover_right_front'=>'nominal','cover_right_bottom'=>'base','cover_left_front'=>'nominal','cover_left_bottom'=>'base','side_cover_thickness'=>18,'drawer_auto'=>true,'cap_enabled'=>false,'cap_thickness'=>18,'cap_material'=>'Blanco MDF','cap_overhang'=>0,
        'screws_enabled'=>false,'screw_spacing'=>200,'screw_edge_margin'=>50,'screw_length'=>50,'screw_diameter'=>4,
        'corner_type'=>'none','corner_arm_depth'=>580,'corner_blind_width'=>600,'corner_shelves'=>1,'corner_doors'=>true,
        'classic_setback'=>0, 'classic_finish'=>'Aluminio', 'classic_track'=>'standard',
        'infill_cutlery'=>{}, 'infill_pistons'=>2, 'infill_kind'=>'doors', 'infill_fit'=>'inset', 'infill_doors'=>2,
        'infill_swing'=>'left', 'infill_drawers'=>3, 'infill_heights'=>'',
        'infill_vertical'=>1, 'infill_horizontal'=>0, 'infill_fit_gap'=>0,
        'infill_front_setback'=>0, 'infill_rear_setback'=>0,
        'infill_gap_left'=>2, 'infill_gap_right'=>2, 'infill_gap_top'=>2, 'infill_gap_bottom'=>2,
        'infill_cover_left'=>18, 'infill_cover_right'=>18, 'infill_cover_top'=>18, 'infill_cover_bottom'=>18,
        'gola_generate'=>true, 'melamine_l_height'=>80, 'melamine_l_between_height'=>43,
        'gola_between_gap'=>25, 'plinth_shared'=>false,
        'part_adjustments'=>{}, 'handle_style'=>'none', 'handle_scope'=>'both',
        'melamine_l_depth'=>15, 'melamine_l_material'=>'structure', 'melamine_gap'=>25, 'handle_length'=>128, 'handle_projection'=>25, 'handle_margin'=>35,
        'handle_finish'=>'Aluminio', 'profile_gap'=>35, 'profile_depth'=>16,
        'profile_location'=>'top_and_between',
        'category'=>'free', 'module_type'=>'cabinet', 'suspended'=>false,
        'plinth_cross_count'=>2, 'plinth_front_overhang'=>60,
        'leg_plinth_left'=>false, 'leg_plinth_right'=>false,
        'loft_mode'=>'none', 'loft_clear_height'=>400,
        'front_system'=>'columns', 'sliding_leaves'=>2,
        'name'=>'M01', 'width'=>800, 'height'=>800, 'depth'=>580,
        'thickness'=>18, 'back'=>3, 'gap'=>2, 'shelf_setback'=>20,
        'drawer_side_gap'=>13, 'drawer_depth'=>500, 'drawer_rear_gap'=>30,
        'drawer_bottom'=>3, 'drawer_top_gap'=>35, 'hinges'=>2,
        'brand'=>'Euro', 'edge_thickness'=>0.4, 'edge_reduce'=>false,
        'material'=>'Blanco MDF', 'front_material'=>'Madera MDF',
        'hardware'=>true, 'bands'=>true, 'edge_overrides'=>{},
        'back_mode'=>'overlay', 'top_mode'=>'panel', 'top_fit'=>'between',
        'lift_setback'=>10, 'scribe_rail'=>false, 'scribe_lift'=>5, 'bottom_mode'=>'between', 'left_side'=>true, 'right_side'=>true,
        'rail_width'=>80, 'base_mode'=>'none', 'base_height'=>105,
        'base_setback'=>60, 'base_side_setback'=>0, 'leg_count'=>4, 'leg_auto'=>false, 'wall_brackets'=>false, 'wall_bracket_count'=>2, 'gola_span'=>'between',
        'leg_setback'=>50, 'leg_plinth'=>false,
        'columns'=>[{'kind'=>'shelves', 'shelves'=>2, 'doors'=>2, 'drawers'=>3}]
      }.freeze
      def self.number(p, key, min, max)
        n = Float(p.fetch(key))
        raise "#{key}: debe estar entre #{min} y #{max} mm/unidades." unless n.finite? && n >= min && n <= max
        n
      rescue ArgumentError, TypeError
        raise "#{key}: ingresá un número válido."
      end
      EDGE_LABELS={'x-'=>'Izquierda','x+'=>'Derecha','y-'=>'Frente','y+'=>'Atrás','z-'=>'Abajo','z+'=>'Arriba'}.freeze
      def self.allowed_edges(size,thin=nil)
        thin ||= size.each_with_index.min[1]
        EDGE_LABELS.keys.reject { |code| code.start_with?(%w[x y z][thin]) }
      end
      def self.door_gap(column,key,fallback)
        value=column[key]
        value=fallback if value.nil? || value.to_s.strip.empty?
        number({'v'=>value},'v',0.5,20)
      end
      def self.plan(input)
        p=Marshal.load(Marshal.dump(DEFAULTS)).merge(Marshal.load(Marshal.dump(input)))
        p['_spaces_virtual_sides']=true if p['wardrobe_component']=='bridge'
        return PortableWardrobe.front_plan(p) if p['module_type']=='wardrobe_front'
        p['drawer_auto']=false if input.key?('drawer_depth') && !input.key?('drawer_auto')
        if p['cap_enabled']
          raise 'La tapa adicional se aplica a módulos rectos con fajas horizontales.' unless p['module_type']=='cabinet' && p['corner_type']=='none' && p['top_mode']=='rails'
          thick=number(p,'cap_thickness',12,60);total=number(p,'height',150,3000)
          data=plan_unfinished(p.merge('cap_enabled'=>false,'height'=>total-thick))
          Production.add_cap(data,p)
        else
          data=plan_unfinished(p)
        end
        Production.finish(data)
      end
      def self.plan_unfinished(input)
        raise 'Categoría inválida.' unless %w[free kitchen wardrobe].include?(input.fetch('category','free'))
        raise 'Tipo de módulo inválido.' unless %w[cabinet plinth infill].include?(input.fetch('module_type','cabinet'))
        return Corners.plan(input) if input.fetch('corner_type','none')!='none' && input.fetch('module_type','cabinet')=='cabinet'
        return Infill.plan(input) if input['module_type']=='infill'
        return Details.apply(Plinth.plan(input)) if input['module_type']=='plinth'
        raise 'Un módulo suspendido debe usar Sin base adicional.' if input['suspended'] && input.fetch('base_mode','none')!='none'
        data=plan_core(input)
        Details.apply(Rods.apply(data))
      end
      def self.plan_core(input)
        return Classic.plan(input) if input['front_system']=='euro_classic'
        p = Marshal.load(Marshal.dump(DEFAULTS)).merge(input)
        w=number(p,'width',150,4000); h=number(p,'height',150,3000); d=number(p,'depth',150,1200)
        t=number(p,'thickness',12,30); b=number(p,'back',0,30); g=number(p,'gap',1,8)
        b=0.0 if p['back_mode']=='none'
        raise 'El fondo debe ser 0 (sin fondo) o al menos 3 mm.' if b > 0 && b < 3
        setback=number(p,'shelf_setback',0,100)
        number(p,'edge_thickness',0.1,3)
        columns=p['columns']
        raise 'Elegí entre 1 y 8 columnas.' unless columns.is_a?(Array) && (1..8).include?(columns.length)
        columns.each do |c|
          raise 'Tipo de columna inválido.' unless %w[shelves drawers mixed spaces].include?(c['kind'])
          next if c['kind']=='spaces'
          %w[shelves doors drawers].each do |k|
            v=Float(c[k]); max={'shelves'=>15,'doors'=>2,'drawers'=>12}[k]
            raise "Cantidad inválida: #{k}." unless v.finite? && v == v.to_i && v >= 0 && v <= max
            c[k]=v.to_i
          end
          raise 'Montaje de puerta inválido.' unless %w[overlay inset].include?(c.fetch('door_fit','overlay'))
          raise 'Apertura de puerta inválida.' unless %w[left right up down].include?(c.fetch('door_swing','left'))
          raise 'La cajonera necesita al menos un cajón.' if c['kind']!='shelves' && c['drawers']==0
        end
        has_front=columns.any? do |c|
          external=%w[drawers mixed].include?(c['kind']) && c['drawer_fit']!='internal'
          door=c['kind']!='spaces' && (c['kind']!='drawers' || c['drawer_fit']=='internal') && c['doors']>0
          external || (door && c.fetch('door_fit','overlay')=='overlay')
        end
        has_front ||= columns.any? { |c| c['kind']=='spaces' && c.fetch('spaces',[]).any? { |e| e.fetch('doors',0).to_i>0 && e.fetch('door_fit','inset')=='overlay' } }
        scribe=p['top_mode']=='rails_vertical' && p['scribe_rail']
        lift=scribe ? number(p,'scribe_lift',0,30) : 0.0
        f=has_front ? t+g : (scribe ? t : 0.0)
        {'back_mode'=>%w[inset overlay none], 'top_mode'=>%w[panel rails rails_vertical none],
         'top_fit'=>%w[between over], 'bottom_mode'=>%w[between over none],
         'base_mode'=>%w[none plinth legs]}.each do |key, values|
          raise "Opción de construcción inválida: #{key}." unless values.include?(p[key])
        end
        lt=p['left_side'] ? t : 0.0
        rt=p['right_side'] ? t : 0.0
        p['top_fit']='between' if p['top_mode']=='rails_vertical'
        tt=p['top_mode']=='rails_vertical' ? number(p,'rail_width',30,300) : (p['top_mode']=='none' ? 0.0 : t)
        bt_panel=p['bottom_mode']=='none' ? 0.0 : t
        base=p['base_mode']=='none' ? 0.0 : number(p,'base_height',40,300)
        raise 'El zócalo y las patas requieren un piso. Elegí piso entre laterales o cubriendo laterales.' if base>0 && bt_panel==0
        raise 'El sobresaliente debe ser menor que el alto de la faja.' if scribe && lift>=tt
        front_limit=scribe ? h-tt+lift : h
        floor=base+bt_panel
        ceiling=h-tt
        inner_h=ceiling-floor
        loft=p['loft_mode']
        raise 'Opción de baulera inválida.' unless %w[none continuous divided].include?(loft)
        lower_ceiling=ceiling
        if loft!='none'
          lower_ceiling=ceiling-number(p,'loft_clear_height',100,2000)-t
          raise 'La baulera deja menos de 100 mm de espacio inferior.' if lower_ceiling-floor<100
          if loft=='continuous' && columns.length>1 && columns.any? { |c| %w[shelves mixed].include?(c['kind']) && c['doors']>0 }
            raise 'Baulera corrida: las divisiones cortas no sostienen bisagras superiores. Usá interior abierto/Classic o baulera dividida con puertas batientes.'
          end
        end
        raise 'El cuerpo queda demasiado bajo: revisá el alto total y la base.' if inner_h<100
        body_end=d-(p['back_mode']=='overlay' ? b : 0.0)
        cd=body_end-f
        inner_d=d-f-b
        side_bottom=base+(p['bottom_mode']=='over' ? bt_panel : 0.0)
        side_top=h-(p['top_fit']=='over' ? tt : 0.0)
        available=w-lt-rt-(columns.length-1)*t
        widths=columns.map { |c| number({'v'=>c.fetch('width',0)},'v',0,4000) }
        automatic=widths.count(0)
        rest=available-widths.sum
        if automatic==0
          raise "Los anchos libres deben sumar #{available.round(2)} mm." if rest.abs>0.01
        else
          widths=widths.map { |v| v==0 ? rest/automatic : v }
        end
        raise 'Cada columna debe tener al menos 100 mm libres; revisá los anchos.' if widths.any? { |v| v<100 }
        raise 'Profundidad interior insuficiente.' if inner_d-setback < 80
        overrides=p['edge_overrides']
        raise 'Configuración de cantos inválida.' unless overrides.is_a?(Hash)
        parts=[]
        add=lambda do |name, pos, size, tag, mat, edges=[], role='panel'|
          raise "Pieza inválida: #{name}." unless size.all? { |v| v.finite? && v > 0.5 }
          defaults=edges.dup
          if role=='panel' && overrides.key?(name)
            edges=overrides[name]
            valid=allowed_edges(size)
            raise "Cantos inválidos para #{name}." unless edges.is_a?(Array) && edges.all? { |code| valid.include?(code) }
            edges=edges.uniq
          end
          parts << {'name'=>name,'pos'=>pos,'size'=>size,'tag'=>tag,'material'=>mat,'edges'=>edges,'default_edges'=>defaults,'role'=>role}
        end
        mat=p['material'].to_s.strip; front=p['front_material'].to_s.strip
        raise 'Completá ambos nombres de material (máximo 80 caracteres).' if [mat,front].any? { |m| m.empty? || m.length>80 }
        name=p['name'].to_s.strip
        raise 'El nombre debe tener entre 1 y 50 caracteres.' if name.empty? || name.length>50
        edge_front=['y-']
        add.call('Lateral izquierdo',[0,f,side_bottom],[t,cd,side_top-side_bottom],'Estructura',mat,edge_front) if p['left_side']
        add.call('Lateral derecho',[w-rt,f,side_bottom],[t,cd,side_top-side_bottom],'Estructura',mat,edge_front) if p['right_side']
        if bt_panel>0
          bottom_x=p['bottom_mode']=='over' ? 0 : lt
          bottom_w=p['bottom_mode']=='over' ? w : w-lt-rt
          add.call('Piso',[bottom_x,f,base],[bottom_w,cd,t],'Estructura',mat,edge_front)
        end
        top_x=p['top_fit']=='over' ? 0 : lt
        top_w=p['top_fit']=='over' ? w : w-lt-rt
        if p['top_mode']=='panel'
          add.call('Techo',[top_x,f,h-t],[top_w,cd,t],'Estructura',mat,edge_front)
        elsif p['top_mode']=='rails_vertical'
          raise 'No queda profundidad entre las fajas de canto.' if inner_d<2*t+10
          if scribe
            add.call('Faja delantera para cepillar',[0,f-t,front_limit],[w,t,tt],'Fajas',front,['z-'])
          else
            add.call('Faja de canto delantera',[lt,f,h-tt],[w-lt-rt,t,tt],'Fajas',mat,['z+'])
          end
          add.call('Faja de canto trasera',[lt,d-b-t,h-tt],[w-lt-rt,t,tt],'Fajas',mat,['z+'])
        elsif p['top_mode']=='rails'
          rail=number(p,'rail_width',30,300)
          raise 'Las dos fajas se superponen o no dejan espacio: reducí su ancho.' if 2*rail+10>inner_d
          add.call('Faja superior delantera',[top_x,f,h-t],[top_w,rail,t],'Fajas',mat,edge_front)
          add.call('Faja superior trasera',[top_x,d-b-rail,h-t],[top_w,rail,t],'Fajas',mat)
        end
        if b>0
          if p['back_mode']=='overlay'
            add.call('Fondo sobrepuesto',[0,d-b,base],[w,b,h-base],'Fondos',mat)
          else
            add.call('Fondo embutido',[lt,d-b,floor],[w-lt-rt,b,inner_h],'Fondos',mat)
          end
        end
        if base>0
          setback_base=number(p,'base_setback',0,d-40)
          if p['base_mode']=='plinth'
            lateral_ret=number(p,'base_side_setback',0,w/2-t-25)
            bw=w-2*lateral_ret
            bd=body_end-setback_base
            raise 'El zócalo queda demasiado angosto o poco profundo.' if bw<2*t+50 || bd<2*t+30
            add.call('Zócalo lateral izquierdo',[lateral_ret,setback_base,0],[t,bd,base],'Zócalos',front,['z+'])
            add.call('Zócalo lateral derecho',[w-lateral_ret-t,setback_base,0],[t,bd,base],'Zócalos',front,['z+'])
            add.call('Zócalo delantero',[lateral_ret+t,setback_base,0],[bw-2*t,t,base],'Zócalos',front,['z+'])
            add.call('Zócalo trasero',[lateral_ret+t,body_end-t,0],[bw-2*t,t,base],'Zócalos',front)
          elsif p['base_mode']=='legs'
            p['leg_count']=w<=800 ? 4 : 6 if p['leg_auto']
            count=number(p,'leg_count',4,8)
            raise 'Elegí 4, 6 u 8 patas.' unless [4,6,8].include?(count)
            leg_ret=number(p,'leg_setback',0,300)
            leg_size=40.0
            front_y=f+leg_ret
            if p['leg_plinth']
              add.call('Frente de zócalo con patas',[0,setback_base,0],[w,t,base],'Zócalos',front,['z+'])
              front_y=[front_y,setback_base+t+5].max
            end
            side_front=setback_base+(p['leg_plinth'] ? t : 0.0)
            if p['leg_plinth_left'] || p['leg_plinth_right']
              raise 'No queda profundidad para el zócalo lateral.' if body_end-side_front<40
              add.call('Zócalo para patas lateral izquierdo',[0,side_front,0],[t,body_end-side_front,base],'Zócalos',front,['z+']) if p['leg_plinth_left']
              add.call('Zócalo para patas lateral derecho',[w-t,side_front,0],[t,body_end-side_front,base],'Zócalos',front,['z+']) if p['leg_plinth_right']
            end
            rear_y=body_end-leg_ret-leg_size
            nx=count.to_i/2
            x0=p['leg_plinth_left'] ? [25.0,t+5].max : 25.0
            x1=w-(p['leg_plinth_right'] ? [25.0,t+5].max : 25.0)-leg_size
            raise 'No hay lugar para las patas: revisá ancho, profundidad y retiros.' if rear_y-front_y<leg_size+5 || (x1-x0)/(nx-1)<leg_size+5
            if p['hardware']
              nx.times do |j|
                px=x0+(x1-x0)*j/(nx-1)
                [front_y,rear_y].each do |py|
                  add.call("Pata plástica regulable #{p['brand']} #{base.round(2)} mm Negro · esquemática",[px,py,0],[leg_size,leg_size,base],'Patas','Negro',[],'hardware')
                  parts.last['primitives']=[{'kind'=>'box','pos'=>[0,0,base-5],'size'=>[40,40,5]},
                    {'kind'=>'cylinder','a'=>[20,20,5],'b'=>[20,20,base-5],'radius'=>14},
                    {'kind'=>'cylinder','a'=>[20,20,0],'b'=>[20,20,5],'radius'=>20}]
                end
              end
            end
          end
        end
        (columns.length-1).times do |i|
          division_height=loft=='continuous' ? lower_ceiling-floor : inner_h
          add.call("División #{i+1}",[lt+widths.take(i+1).sum+i*t,f,floor],[t,inner_d,division_height],'Estructura',mat,edge_front)
        end
        if loft!='none'
          # Retirar la baulera detrás de las hojas embutidas, si existen.
          loft_ret=columns.any? { |c| c['kind']!='spaces' && c['doors']>0 && c.fetch('door_fit','overlay')=='inset' } ? t+g : 0.0
          if loft=='continuous'
            add.call('Baulera corrida',[lt,f+loft_ret,lower_ceiling],[w-lt-rt,inner_d-loft_ret,t],'Bauleras',mat,edge_front)
          else
            columns.each_index do |i|
              add.call("C#{i+1} Baulera",[lt+widths.take(i).sum+i*t,f+loft_ret,lower_ceiling],[widths[i],inner_d-loft_ret,t],'Bauleras',mat,edge_front)
            end
          end
        end
        columns.each_with_index do |c,i|
          next if c['kind']=='spaces'
          cw=widths[i]
          x=lt+widths.take(i).sum+i*t
          mixed=c['kind']=='mixed'
          internal=c['kind']!='shelves' && c['drawer_fit']=='internal'
          covered=internal && c['doors']>0
          if covered && %w[up down].include?(c['door_swing'])
            raise "Columna #{i+1}: elegí apertura lateral para cubrir cajones internos."
          end
          inset=c.fetch('door_fit','overlay')=='inset'
          door_reserve=covered && inset ? t+g : 0.0
          split=mixed ? number({'v'=>c.fetch('drawer_zone',600)},'v',floor+100,lower_ceiling-100) : h
          shelf_bottom=mixed ? split+t/2 : floor
          door_bottom=mixed ? split+g/2 : base+g
          if mixed
            add.call("C#{i+1} Separador sobre cajonera",[x,f+door_reserve,split-t/2],[cw,inner_d-door_reserve,t],'Estructura',mat,edge_front)
          end
          # Frentes superpuestos: cada división comparte media superposición.
          left=i==0 ? g : x-t/2+g/2
          right=i==columns.length-1 ? w-g : x+cw+t/2-g/2
          fw=right-left
          if c['kind']!='drawers' || covered
            nd=c['doors']
            # La puerta embutida ocupa parte de la profundidad del vano.
            shelf_ret=(inset && nd>0) ? [setback,t+g].max : setback
            raise "Columna #{i+1}: no queda profundidad para estantes detrás de la puerta." if inner_d-shelf_ret<80
            n=c['kind']=='drawers' ? 0 : c['shelves']; clear=(lower_ceiling-shelf_bottom-n*t)/(n+1)
            raise "Columna #{i+1}: quedan menos de 40 mm entre estantes." if clear < 40
            n.times do |j|
              z=shelf_bottom+clear*(j+1)+t*j
              add.call("C#{i+1} Estante #{j+1}",[x,f+shelf_ret,z],[cw,inner_d-shelf_ret,t],'Estantes',mat,edge_front)
            end
            dl=door_gap(c,'door_gap_left',inset || i==0 ? g : g/2)
            dr=door_gap(c,'door_gap_right',inset || i==columns.length-1 ? g : g/2)
            dt=door_gap(c,'door_gap_top',g)
            db=door_gap(c,'door_gap_bottom',!inset && mixed && !internal ? g/2 : g)
            dg=door_gap(c,'door_gap_between',g)
            opening_left=inset ? x : (i==0 ? 0 : x-t/2)
            opening_right=inset ? x+cw : (i==columns.length-1 ? w : x+cw+t/2)
            door_x=opening_left+dl
            door_top=(inset ? ceiling : front_limit)-dt
            door_bottom=(inset ? (internal ? floor : shelf_bottom) : (mixed && !internal ? split : base))+db
            door_y=inset ? f : 0
            door_height=door_top-door_bottom
            dw=(opening_right-dr-door_x-(nd-1)*dg)/[nd,1].max
            if nd>0
              raise "Columna #{i+1}: luces excesivas o puerta demasiado pequeña (mínimo 60 mm de ancho y 80 mm de alto)." if dw<60 || door_height<80
            end
            nd.times do |j|
              dx=door_x+j*(dw+dg)
              add.call("C#{i+1} Puerta #{j+1}",[dx,door_y,door_bottom],[dw,t,door_height],'Puertas',front,%w[x- x+ z- z+])
              next unless p['hardware']
              nh=number(p,'hinges',2,6).to_i
              nh.times do |k|
                margin=[70.0,door_height/4].min
                hz=door_bottom+margin+(door_height-2*margin)*k/(nh-1)
                hinge_left=nd==1 ? c.fetch('door_swing','left')=='left' : j==0
                margin_x=[18.0,(dw-35)/2].min
                hx=hinge_left ? dx+margin_x : dx+dw-margin_x-35
                hinge_name=inset ? "Bisagra cazoleta #{p['brand']} para embutida · esquemática" : "Bisagra cazoleta #{p['brand']} · esquemática"
                add.call(hinge_name,[hx,door_y+t,hz],[35,25,12],'Herrajes','Bisagra cazoleta',[],'hardware')
              end
            end
          end
          if c['kind']!='shelves'
            side=number(p,'drawer_side_gap',5,30); rear=number(p,'drawer_rear_gap',5,100)
            front_y=0; slide_x=x; drawer_width=cw; start_z=base+g
            grip=0.0
            if internal
              retreat=number({'v'=>c.fetch('drawer_setback',30)},'v',0,300)
              grip=number({'v'=>c.fetch('drawer_grip',20)},'v',0,50)
              front_y=f+door_reserve+retreat
              start_z=floor+g
              # Suplementos para liberar bisagras en el recorrido de los frentes.
              pack=covered ? (35.0/t).ceil : 0
              left_pack=covered && (c['doors']==2 || c.fetch('door_swing','left')=='left') ? pack : 0
              right_pack=covered && (c['doors']==2 || c['door_swing']=='right') ? pack : 0
              limit=mixed ? split-t/2 : lower_ceiling
              [left_pack,right_pack].each_with_index do |layers,k|
                layers.times do |layer|
                  px=k==0 ? x+layer*t : x+cw-(layer+1)*t
                  py=[front_y,f+door_reserve+30].max
                  add.call("C#{i+1} Suplemento #{k==0 ? 'I' : 'D'} #{layer+1}",[px,py,floor],[t,f+inner_d-py,limit-floor],'Estructura',mat,edge_front)
                end
              end
              slide_x+=left_pack*t
              drawer_width-=(left_pack+right_pack)*t
              left=slide_x+g;fw=drawer_width-2*g
            end
            by=internal ? front_y+t+g : f+g
            available=f+inner_d-by-rear
            dd=Production.drawer_length(p,available);p['drawer_depth']=dd
             bt=number(p,'drawer_bottom',3,30)
            topgap=number(p,'drawer_top_gap',15,100)
            raise "Columna #{i+1}: el largo de corredera/cajón no entra en la profundidad. Elegí una corredera más corta, aumentá profundidad o reducí reserva trasera." if dd > available+0.001
            count=c['drawers']
            front_top=mixed ? split-g/2 : (loft=='none' ? front_limit-g : lower_ceiling-g)
            front_top=(mixed ? split-t/2 : lower_ceiling)-g if internal
            total=front_top-start_z-(count-1)*g-count*grip
            raw=c.fetch('drawer_heights','').to_s.strip
            tokens=raw.split(/[;,\s]+/)
            heights=raw.empty? ? Array.new(count,total/count) : tokens.map { |v| v=='*' ? nil : Float(v) }
            if heights.include?(nil)
              share=(total-heights.compact.sum)/heights.count(nil)
              heights=heights.map { |v| v.nil? ? share : v }
            end
            raise "Columna #{i+1}: ingresá #{count} alturas, de abajo hacia arriba." unless heights.length==count
            raise 'Las alturas deben ser positivas y finitas.' unless heights.all? { |v| v.finite? && v>0 }
            raise "Columna #{i+1}: las alturas deben sumar #{total.round(2)} mm (sin luces)." if (heights.sum-total).abs>0.01
            count.times do |j|
              dh=heights[j]
              front_z=start_z+heights.take(j).sum+j*(g+grip)
              bx=slide_x+side
              bz=[floor,front_z].max+g
              box_ceiling=mixed ? split-t/2 : lower_ceiling
              boxh=(%w[euro_gola wood_gola].include?(p['handle_style']) || p['top_mode']=='rails_vertical') ? [front_z+dh-topgap,box_ceiling-2].min-bz : [front_z+dh,box_ceiling].min-bz-topgap
              if !mixed && raw.empty? && !internal && !%w[wood_gola euro_gola].include?(p['handle_style']) && p['top_mode']!='rails_vertical'
                slot=(lower_ceiling-floor)/count
                bz=floor+j*slot+g
                boxh=slot-topgap
              end
              bw=drawer_width-2*side
              raise "Columna #{i+1}, cajón #{j+1}: espacio insuficiente para la caja. Revisá ancho de columna, cantidad/altura de cajones, espesor y reserva superior." if boxh<bt+35 || bw-2*t<40 || dd-2*t<40
              label="C#{i+1} Cajón #{j+1}"
              add.call("#{label} Frente",[left,front_y,front_z],[fw,t,dh],'Frentes de cajones',internal ? mat : front,%w[x- x+ z- z+])
              parts.last['internal_drawer']=true if internal
              add.call("#{label} Lateral I",[bx,by,bz],[t,dd,boxh],'Cajas de cajones',mat,['z+'])
              add.call("#{label} Lateral D",[bx+bw-t,by,bz],[t,dd,boxh],'Cajas de cajones',mat,['z+'])
              add.call("#{label} Contrafrente",[bx+t,by,bz],[bw-2*t,t,boxh],'Cajas de cajones',mat,['z+'])
              add.call("#{label} Trasera",[bx+t,by+dd-t,bz],[bw-2*t,t,boxh],'Cajas de cajones',mat,['z+'])
              add.call("#{label} Fondo embutido",[bx+t,by+t,bz],[bw-2*t,dd-2*t,bt],'Fondos de cajones',mat)
              if p['hardware']
                ['I','D'].each_with_index do |hand,k|
                  sx=k==0 ? slide_x : bx+bw
                  add.call("Corredera #{p['brand']} #{dd.to_i} mm #{hand} · esquemática",[sx,by,bz+bt],[side,dd,12],'Herrajes','Corredera',[],'hardware')
                end
              end
            end
          end
        end
        Spaces.fill(p,parts,widths,lt,rt,f,floor,lower_ceiling,inner_d,t)
        WallBrackets.apply(p,parts)
        regions=[]
        columns.each_with_index do |column,i|
          x=lt+widths.take(i).sum+i*t; z=floor
          heights=column['kind']=='spaces' ? Spaces.heights(column['spaces'],lower_ceiling-floor,t) : [lower_ceiling-floor]
          heights.each_with_index do |height,j|
            regions << {'column'=>i,'space'=>column['kind']=='spaces' ? j : nil,
              'x'=>x,'z'=>z,'width'=>widths[i],'height'=>height,'depth'=>inner_d}
            z+=height+t
          end
        end
        {'parameters'=>p,'parts'=>parts,'regions'=>regions}
      end
    end
  end
end
