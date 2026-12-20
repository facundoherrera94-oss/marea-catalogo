# encoding: UTF-8
require_relative 'shared_runs'
require 'digest'
require 'json'
module Marea::Modulos
  def self.run_fingerprint(items)
    Digest::SHA256.hexdigest(JSON.generate(items.sort_by(&:persistent_id).map { |item| [item.persistent_id,item.definition.get_attribute(DICT,'parameters'),item.transformation.to_a] }))
  end
  def self.run_instances(model)
    model.entities.grep(Sketchup::ComponentInstance).select { |item| item.get_attribute(DICT,'shared_run',false) }
  end
  def self.run_sources(run,model)
    ids=JSON.parse(run.get_attribute(DICT,'source_ids','[]'))
    sources=model.entities.grep(Sketchup::ComponentInstance).select { |item| ids.include?(item.persistent_id) }
    raise 'Faltan módulos de una pieza corrida. Volvé a generarla antes del despiece.' unless sources.length==ids.length
    sources
  end
  def self.check_run(run,model)
    sources=run_sources(run,model)
    raise 'Una pieza corrida quedó desactualizada. Seleccioná sus módulos y volvé a generar las piezas corridas.' unless run.get_attribute(DICT,'source_fingerprint')==run_fingerprint(sources) && run.get_attribute(DICT,'original_transform')==run.transformation.to_a
    sources
  end
  def self.run_definition(model,data,name)
    p=data['parameters'].merge('name'=>name);definition=model.definitions.add("Marea #{name}")
    band=p['bands'] ? material(model,"PVC #{p['edge_thickness']} mm · #{p['edge_reduce'] ? 'con descuento' : 'sin descuento'}",4,p) : nil
    cache={}
    data['parts'].each_with_index do |part,i|
      child=box(model,definition.entities,part,p,band,i,cache)
      child.set_attribute(DICT,'part_name',part['name'])
      child.set_attribute(DICT,'part_data',JSON.generate(part))
      if part['motion']
        child.set_attribute(DICT,'motion',JSON.generate(part['motion']))
        child.set_attribute(DICT,'closed_transform',child.transformation.to_a)
      end
    end
    definition.set_attribute(DICT,'parameters',JSON.generate(data['parameters']))
    definition
  end
  def self.generate_shared_runs
    cancel_placement
    model=Sketchup.active_model;items=model.selection.to_a
    raise 'Salí de la edición de componentes y seleccioná dos o más módulos Marea.' if model.active_path || items.length<2
    records=items.map do |item|
      r=placement_record(item)
      raise 'Seleccioná únicamente módulos Marea visibles, desbloqueados y sin escalar.' unless r && !item.locked? && !item.hidden? && item.layer.visible?
      r
    end
    anchor=items.first.transformation
    rows=records.map do |r|
      tr=anchor.inverse*r['entity'].transformation
      raise 'Las piezas corridas requieren módulos paralelos en una fila recta.' unless tr.xaxis.dot(Geom::Vector3d.new(1,0,0))>0.999999 && tr.yaxis.dot(Geom::Vector3d.new(0,1,0))>0.999999
      x,y,z=tr.origin.to_a.map(&:to_mm)
      raise 'Alineá el frente y la base de todos los módulos antes de unirlos.' if y.abs>0.1 || z.abs>0.1
      {'x'=>x,'parameters'=>r['parameters'],'id'=>r['entity'].persistent_id}
    end
    ids=items.map(&:persistent_id).sort
    old=run_instances(model).select { |run| !(JSON.parse(run.get_attribute(DICT,'source_ids','[]')) & ids).empty? }
    old.each do |run|
      raise 'Estos módulos ya participan de otra fila. Seleccioná todos los módulos de esa fila para actualizarla.' unless JSON.parse(run.get_attribute(DICT,'source_ids','[]')).sort==ids
      raise 'Desbloqueá las piezas corridas existentes para actualizarlas.' if run.locked?
    end
    answer=UI.inputbox(['Generar','Largo máximo placa (mm)','Largo máximo perfil Euro (mm)'],['Ambos',2600,3000],['Gola|Zócalo|Ambos','',''],'Marea · Piezas corridas')
    return unless answer
    mode={'Gola'=>'gola','Zócalo'=>'plinth','Ambos'=>'both'}[answer[0]]
    old.each { |run| mode='both' if run.get_attribute(DICT,'run_mode')!=mode }
    result=SharedRuns.plan(rows,mode,Float(answer[1]),Float(answer[2]))
    message="Se regenerarán #{items.length} módulos y se crearán #{result['parts'].length} piezas corridas. Se conservan posiciones y configuraciones; se pierden modificaciones manuales internas."
    message+="\nSe reemplazarán las piezas corridas anteriores de esta fila, incluyendo sus golas y zócalos ya existentes." unless old.empty?
    message+="\nLos tramos se limitan al largo indicado. Revisá uniones y apoyos antes de fabricar. ¿Continuar?"
    return unless UI.messagebox(message,MB_YESNO)==IDYES
    model.start_operation('Marea · Piezas corridas',true)
    begin
      result['records'].zip(result['modules']).each do |r,data|
        item=items.find { |candidate| candidate.persistent_id==r['id'] }
        item.definition=run_definition(model,data,data['parameters']['name'])
        item.set_attribute(DICT,'open_states','{}')
      end
      container=model.definitions.add('Marea · Piezas corridas')
      result['parts'].each_with_index do |part,i|
        p=part['run_parameters'].merge('name'=>'Corrida')
        band=p['bands'] ? material(model,"PVC #{p['edge_thickness']} mm · #{p['edge_reduce'] ? 'con descuento' : 'sin descuento'}",4,p) : nil
        child=box(model,container.entities,part,p,band,i,{})
        child.set_attribute(DICT,'part_name',part['name']);child.set_attribute(DICT,'part_data',JSON.generate(part))
      end
      instance=model.entities.add_instance(container,anchor);instance.name='Marea · Golas / zócalos corridos'
      instance.set_attribute(DICT,'shared_run',true);instance.set_attribute(DICT,'run_mode',mode)
      instance.set_attribute(DICT,'source_ids',JSON.generate(ids))
      instance.set_attribute(DICT,'source_fingerprint',run_fingerprint(items))
      instance.set_attribute(DICT,'original_transform',instance.transformation.to_a)
      old.each(&:erase!)
      model.commit_operation
      UI.messagebox("Piezas corridas listas. #{result['parts'].length} piezas en un componente independiente.\nSi movés o editás los módulos, volvé a ejecutar esta herramienta sobre la misma fila.")
    rescue StandardError
      model.abort_operation
      raise
    end
  rescue StandardError => e
    UI.messagebox('No se pudieron generar las piezas corridas: '+e.message)
  end
end
