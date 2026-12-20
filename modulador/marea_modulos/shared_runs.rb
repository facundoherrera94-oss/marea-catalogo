# encoding: UTF-8
require_relative 'planner'
require_relative 'board_length'
module Marea::Modulos
  # Cálculo puro en mm. Los registros están expresados en los ejes de la fila.
  module SharedRuns
    TOL=0.1
    def self.copy(value); Marshal.load(Marshal.dump(value)); end
    def self.plan(records,mode,max_board=2600,max_profile=3000)
      raise 'Elegí Gola, Zócalo o Ambos.' unless %w[gola plinth both].include?(mode)
      raise 'Seleccioná al menos dos módulos.' if records.length<2
      records=copy(records).sort_by { |r| r['x'] }
      records.each_cons(2) do |a,b|
        raise 'Los módulos deben estar juntos, sin huecos ni superposición.' if (b['x']-a['x']-Float(a['parameters']['width'])).abs>TOL
      end
      boards=Float(max_board);profiles=Float(max_profile)
      raise 'Los largos máximos deben estar entre 200 y 6000 mm.' unless [boards,profiles].all? { |v| v.finite? && v.between?(200,6000) }
      gola=mode!='plinth';plinth=mode!='gola';candidates=[];modules=[]
      records.each do |record|
        p=Planner::DEFAULTS.merge(record['parameters']);x=Float(record['x'])
        raise 'Solo se admiten muebles, no zócalos independientes ni contenidos de vano.' unless p['module_type']=='cabinet'
        raise 'Los esquineros se resuelven por separado: seleccioná solo módulos rectos para la corrida.' if p.fetch('corner_type','none')!='none'
        desired=copy(p)
        if gola
          raise 'Todos los módulos deben tener gola Euro o L de melamina.' unless %w[wood_gola euro_gola].include?(p['handle_style'])
          trial=Planner.plan(copy(p).merge('gola_generate'=>true,'gola_span'=>'through','hardware'=>true))
          pieces=trial['parts'].select { |q| ['Gola de melamina','Perfiles de agarre'].include?(q['tag']) }
          raise 'Un módulo no tiene frentes compatibles con la gola.' if pieces.empty?
          pieces.each do |q|
            q=copy(q);q['pos'][0]+=x;q['run_kind']='gola';q['source_name']=p['name']
            q['section_key']=q['role']=='hardware' ? q['name'].split(' · corte ').first : q['name'].split(' · ').last
            q['run_parameters']=copy(p);candidates<<q
          end
          desired.merge!('gola_generate'=>false,'gola_span'=>'through')
        end
        if plinth
          raise 'El zócalo corrido requiere patas o base de melamina en todos los módulos.' unless %w[legs plinth].include?(p['base_mode'])
          t=Float(p['thickness']);h=Float(p['base_height']);w=Float(p['width'])
          raise 'Para unir bastidores, usá retiro lateral de zócalo igual a cero.' if p['base_mode']=='plinth' && Float(p['base_side_setback'])!=0
          # Un frente exterior continuo queda delante de los apoyos del bastidor.
          y=Float(p['base_setback'])-(p['base_mode']=='plinth' ? t : 0)
          candidates<<{'name'=>'Frente de zócalo corrido','pos'=>[x,y,0.0],'size'=>[w,t,h],'role'=>'panel','tag'=>'Zócalos','material'=>p['front_material'],'edges'=>['z+'],'default_edges'=>['z+'],'run_kind'=>'plinth','section_key'=>'Frente','source_name'=>p['name'],'run_parameters'=>copy(p)}
          desired['leg_plinth']=true if p['base_mode']=='legs'
          desired['plinth_shared']=true
        end
        modules<<Manufacturing.ensure_valid!(Planner.plan(desired))
      end
      # No unir geometrías/materiales distintos por aproximación visual.
      groups=candidates.group_by do |q|
        p=q['run_parameters']
        [q['run_kind'],q['section_key'],q['role'],q['material'],q['tag'],q['pos'][1..2].map { |v| v.round(3) },q['size'][1..2].map { |v| v.round(3) },q['edges'],p.values_at('edge_thickness','edge_reduce','bands')]
      end
      if gola
        # La unión real se define por sección y cota; filas intermedias pueden abarcar menos módulos.
        styles=records.map { |r| r['parameters']['handle_style'] }.uniq
        raise 'No mezcles gola Euro y L de melamina en la misma operación.' if styles.length>1
      end
      merged=[]
      groups.each_value do |pieces|
        pieces.sort_by { |q| q['pos'][0] }.each do |q|
          previous=merged.last
          if previous && previous['merge_key']==pieces.object_id && (previous['pos'][0]+previous['size'][0]-q['pos'][0]).abs<=TOL
            previous['size'][0]=q['pos'][0]+q['size'][0]-previous['pos'][0]
          else
            q=copy(q);q['merge_key']=pieces.object_id;merged<<q
          end
        end
      end
      parts=[]
      merged.each do |part|
        limit=part['role']=='hardware' ? profiles : boards
        length=part['size'][0];start=part['pos'][0];finish=start+length
        boundaries=records.map { |r| r['x']+Float(r['parameters']['width']) }
        cuts=[start]
        while finish-cuts.last>limit
          choices=boundaries.select { |v| v>cuts.last+80 && v<=cuts.last+limit && finish-v>=80 }
          cut=choices.max || (cuts.last+(finish-cuts.last)/((finish-cuts.last)/limit).ceil)
          cuts<<cut
        end
        cuts<<finish;count=cuts.length-1
        count.times do |i|
          q=copy(part);q.delete('merge_key');q.delete('source_name');q.delete('section_key')
          offset=cuts[i]-start;q['pos'][0]=cuts[i];q['size'][0]=cuts[i+1]-cuts[i]
          q['segments']&.each { |segment| segment[1][0]=q['size'][0] }
          q['name']="#{q['run_kind']=='gola' ? 'Gola corrida' : 'Zócalo corrido'} #{parts.length+1} · #{part['section_key']} · #{q['size'][0].round(2)} mm"
          q.delete('base_pos');q.delete('base_size')
          q['machining_note']=[q['machining_note'],count>1 ? "Tramo #{i+1}/#{count}; unión a #{offset.round(2)} mm desde el inicio de esta línea." : nil].compact.join(' ')
          parts<<q
        end
      end
      parts.each { |q| BoardLength.check!(q) }
      {'modules'=>modules,'parts'=>parts,'records'=>records,'mode'=>mode}
    end
  end
end
