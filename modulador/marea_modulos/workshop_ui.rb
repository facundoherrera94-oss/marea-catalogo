# encoding: UTF-8
require_relative 'workshop'
module Marea::Modulos
  def self.collect_workshop(explicit: false)
    model=Sketchup.active_model
    raise 'Salí de la edición de componentes antes de exportar.' if model.active_path
    selected=model.selection.to_a
    raise "Seleccioná los módulos del trabajo antes de exportar a Marea." if explicit && selected.empty?
    all=FurnitureSets.all(model)
    items=selected.empty? ? all.select { |q| (FurnitureSets.loose?(q) || q.get_attribute(DICT,'module',false) || q.get_attribute(DICT,'shared_run',false) || q.get_attribute(DICT,'countertop',false)) && !q.hidden? && q.layer.visible? } : selected
    items=FurnitureSets.expand(model,items)
    raise 'Seleccioná módulos Marea o piezas corridas. Sin selección se exportan los módulos visibles.' if items.empty? || items.any? { |q| !FurnitureSets.instance?(q) || !(FurnitureSets.loose?(q) || q.get_attribute(DICT,'module',false) || q.get_attribute(DICT,'shared_run',false) || q.get_attribute(DICT,'countertop',false)) }
    warnings=[]
    countertop_instances(model).each do |counter|
      ids=JSON.parse(counter.get_attribute(DICT,'source_ids','[]'))
      if items.include?(counter) || !(ids & items.map(&:persistent_id)).empty?
        checked=check_countertop(counter,model);warnings.concat(checked['warnings']);items=(items+[counter]+countertop_sources(counter,model)).uniq
      end
    end
    # Expandir una fila completa al seleccionar cualquiera de sus módulos.
    loop do
      before=items.length;ids=items.map(&:persistent_id)
      run_instances(model).each do |run|
        source_ids=JSON.parse(run.get_attribute(DICT,'source_ids','[]'))
        next unless items.include?(run) || !(source_ids & ids).empty?
        sources=check_run(run,model)
        warnings<<'Se incluyen todos los módulos de las filas compartidas relacionadas con la selección.' unless sources.all? { |q| items.include?(q) }
        items=(items+[run]+sources).uniq
      end
      break if items.length==before
    end
    rows=[]
    items.each do |item|
      if FurnitureSets.loose?(item)
        record=FurnitureSets.record(model,item)
        rows<<Workshop.row(record[:name],record[:code]+'-P01',record[:data]['parts'].first,record[:data]['parameters'])
        next
      end
      tr=item.transformation
      raise 'Hay un componente escalado o reflejado. Regeneralo con medidas del plugin antes de exportar.' unless [tr.xaxis,tr.yaxis,tr.zaxis].all? { |v| (v.length-1).abs<0.0001 } && tr.xaxis.cross(tr.yaxis).dot(tr.zaxis)>0.9999
      p=JSON.parse(item.definition.get_attribute(DICT,'parameters','{}'))
      unless p.empty? || item.get_attribute(DICT,'countertop',false)
        checked=Planner.plan(p)
        Manufacturing.ensure_valid!(checked)
        warnings.concat(checked.fetch('manufacturing',[]).map { |issue| item.name+': '+issue['message'] })
      end
      source_label=FurnitureSets.member_label(model,item,"#{item.name} [#{item.persistent_id}]")
      if p['gola_generate']==false || p['plinth_shared']
        linked=items.any? { |q| q.get_attribute(DICT,'shared_run',false) && JSON.parse(q.get_attribute(DICT,'source_ids','[]')).include?(item.persistent_id) }
        warnings<<"#{source_label}: tiene reservas para piezas compartidas sin una corrida vinculada; esas piezas no están incluidas." unless linked
      end
      children=item.definition.entities.grep(Sketchup::ComponentInstance)
      linked=item.get_attribute(DICT,'module',false) ? ManualParts.resolved(item) : []
      replacements=linked.reject { |name,_| name.nil? }.to_h
      reference_counts=Hash.new(0)
      children.each_with_index do |child,i|
        next if child.get_attribute(DICT,'manual_nested',false)
        raw=child.get_attribute(DICT,'part_data')
        if raw
          part=JSON.parse(raw)
        elsif child.definition.get_attribute(DICT,'part',false)
          part={'name'=>child.get_attribute(DICT,'part_name',child.name),'size'=>child.definition.get_attribute(DICT,'nominal_mm'),'role'=>child.definition.get_attribute(DICT,'role'),'edges'=>child.definition.get_attribute(DICT,'edge_faces','').split(','),'material'=>child.material ? child.material.name.sub(/\AMarea \| (Placa|Accesorio) \| /,'') : 'Sin material','tag'=>child.layer.name.sub(/\AMarea · /,''),'machining_note'=>child.definition.get_attribute(DICT,'machining_note','')}
        else
          warnings<<"#{source_label}: se omitieron componentes manuales sin datos de Marea.";next
        end
        part['material']=child.material.name.sub(/\AMarea \| (Placa|Accesorio) \| /,'') if child.material
        if part['role']=='panel'
          size=part['size'];thin=part.fetch('thickness_axis') { size.each_with_index.min[1] };axes={0=>[1,2,0],1=>[2,0,1],2=>[0,1,2]}[thin]
          bounds=child.definition.bounds;actual=bounds.max.to_a.zip(bounds.min.to_a).map { |a,b| (a-b).to_mm }
          unit=[child.transformation.xaxis,child.transformation.yaxis,child.transformation.zaxis].all? { |v| (v.length-1).abs<0.0001 }
          raise "#{part['name']}: dimensiones manuales distintas de las calculadas. Regenerá el módulo antes del despiece." unless unit && axes.each_with_index.all? { |axis,j| (actual[j]-size[axis]).abs<0.1 }
        end
        replacement=replacements.delete(part['name']) if part['role']=='panel'
        part=replacement.merge('tag'=>part['tag']) if replacement
        settings=Planner::DEFAULTS.merge(p).merge(part.fetch('run_parameters',{}))
        prefix=part['role']=='panel' ? 'P' : 'H';reference_counts[prefix]+=1
        code=item.get_attribute(DICT,'module_code','')
        ref=code.empty? ? "#{item.persistent_id}-#{i+1}" : "#{code}-#{prefix}#{reference_counts[prefix].to_s.rjust(2,'0')}"
        rows<<Workshop.row(source_label,ref,part,settings)
      end
      raise 'Falta la placa reemplazada. Revisá el vínculo manual.' unless replacements.empty?
      linked.each do |target,part|
        next if target
        reference_counts['P']+=1
        ref="#{item.get_attribute(DICT,'module_code',item.persistent_id.to_s)}-P#{reference_counts['P'].to_s.rjust(2,'0')}"
        rows<<Workshop.row(source_label,ref,part,Planner::DEFAULTS.merge(p))
      end
    end
    raise 'No hay piezas para exportar.' if rows.empty?
    warnings<<'Se exportan componentes generados por Marea. Revisá mecanizados y modificaciones manuales de geometría; las cotas son nominales.'
    [rows,warnings.uniq,items]
  end

  def self.export_workshop
    rows,warnings=collect_workshop
    path=UI.savepanel('Guardar despiece para taller',nil,'Despiece_Marea.html');return unless path
    path+='.html' unless File.extname(path).downcase=='.html'
    return if File.exist?(path) && UI.messagebox('El archivo ya existe. ¿Reemplazarlo?',MB_YESNO)!=IDYES
    content=Workshop.html(rows,warnings)
    File.write(path,content,mode:'w:UTF-8')
    UI.messagebox("Despiece guardado: #{rows.length} piezas y accesorios.\nAbrí el HTML para imprimir / guardar PDF o descargar el CSV.\n#{path}")
  rescue StandardError => e
    UI.messagebox('No se pudo exportar el despiece: '+e.message)
  end
end
