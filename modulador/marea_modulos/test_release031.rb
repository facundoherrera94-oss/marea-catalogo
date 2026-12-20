require_relative 'batch_materials'
module Marea::Modulos
 p=JSON.parse(JSON.generate(Planner::DEFAULTS));original=JSON.generate(p)
 result=BatchMaterials.prepare(p,{'material'=>'Nuevo MDF'})
 raise 'Mutó origen' unless JSON.generate(p)==original
 raise 'Cambió frentes' unless result['parameters']['front_material']==p['front_material']
 raise 'Cambió medidas' unless %w[width height depth].all? { |k| result['parameters'][k]==p[k] }
 raise 'No cambió estructura' unless result['parameters']['material']=='Nuevo MDF'
 raise 'Tapa inexistente modificada' unless BatchMaterials.prepare(p,{'cap_material'=>'Nueva tapa'})['changes'].empty?
 cap=p.merge('cap_enabled'=>true,'top_mode'=>'rails')
 raise 'Tapa ignorada' unless BatchMaterials.prepare(cap,{'cap_material'=>'Nueva tapa'})['changes'].length==1
 raise 'Sin cambios detectado mal' unless BatchMaterials.prepare(p,{'material'=>p['material']})['changes'].empty?
 ['', 'x'*81].each do |value|
  begin;BatchMaterials.prepare(p,{'material'=>value});raise 'Aceptó nombre inválido';rescue RuntimeError=>e;raise if e.message=='Aceptó nombre inválido';end
 end
 puts 'Materiales: alcance, medidas, tapas, entrada inválida e inmutabilidad OK'
end
module Sketchup
 def self.active_model;@model;end
 def self.active_model=(m);@model=m;end
end
module Marea::Modulos
 DICT='test' unless const_defined?(:DICT)
 model=Object.new
 def model.active_path;nil;end
 def model.start_operation(*args);(@ops||=[])<<:start;end
 def model.commit_operation;@ops<<:commit;end
 def model.abort_operation;@ops<<:abort;end
 def model.selection;self;end
 def model.clear;end
 def model.add(q);end
 Sketchup.active_model=model
 item=Object.new
 def item.valid?;true;end
 def item.locked?;false;end
 def item.definition;self;end
 def item.get_attribute(*args);'saved';end
 def item.transformation;[1,2];end
 snapshots=[{item:item,definition:item,parameters:'saved',transform:[1,2]}]*2
 plans=[{'changes'=>[1],'parameters'=>{} }]*2
 def self.generate(*args,**kw);raise 'Sin batch' unless kw[:batch];true;end
 raise 'Cantidad' unless apply_batch_materials(model,snapshots,plans)==2
 raise 'Operación no única' unless model.instance_variable_get(:@ops)==[:start,:commit]
 model.instance_variable_set(:@ops,[])
 @calls=0
 def self.generate(*args,**kw);@calls+=1;raise 'Fallo en segundo' if @calls==2;true;end
 begin;apply_batch_materials(model,snapshots,plans);rescue RuntimeError=>e;raise unless e.message=='Fallo en segundo';end
 raise 'Falta rollback' unless model.instance_variable_get(:@ops)==[:start,:abort]
 model.instance_variable_set(:@ops,[])
 snapshots[0]=snapshots[0].merge(parameters:'stale')
 begin;apply_batch_materials(model,snapshots,plans);rescue RuntimeError;end
 raise 'Modificó origen cambiado' unless model.instance_variable_get(:@ops).empty?
 puts 'Lote: operación única, aborto ante fallo y rechazo de fuente modificada OK (API simulada)'
end
