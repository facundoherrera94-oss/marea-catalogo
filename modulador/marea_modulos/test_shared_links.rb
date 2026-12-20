require_relative 'shared_runs_ui'
module Sketchup
 class ComponentInstance
  attr_accessor :definition,:transformation,:persistent_id
  def initialize(id);@persistent_id=id;@attrs={};end
  def get_attribute(dict,key,fallback=nil);@attrs.fetch([dict,key],fallback);end
  def set_attribute(dict,key,value);@attrs[[dict,key]]=value;end
 end
end
module Marea::Modulos
 DICT='marea_modulos' unless const_defined?(:DICT)
 a=Sketchup::ComponentInstance.new(1);b=Sketchup::ComponentInstance.new(2);run=Sketchup::ComponentInstance.new(3)
 [a,b].each { |item| item.definition=Sketchup::ComponentInstance.new(10);item.definition.set_attribute(DICT,'parameters','{"width":800}');item.transformation=[0,0,0] }
 run.transformation=[0,0,0]
 run.set_attribute(DICT,'shared_run',true);run.set_attribute(DICT,'source_ids','[1,2]');run.set_attribute(DICT,'original_transform',[0,0,0]);run.set_attribute(DICT,'source_fingerprint',run_fingerprint([a,b]))
 model=Struct.new(:entities).new([a,b,run])
 raise 'Orden inestable' unless run_fingerprint([a,b])==run_fingerprint([b,a])
 raise 'Vinculación' unless check_run(run,model)==[a,b]
 a.transformation=[10,0,0]
 begin;check_run(run,model);raise 'Aceptó movimiento';rescue RuntimeError=>e;raise if e.message=='Aceptó movimiento';end
 a.transformation=[0,0,0];a.definition.set_attribute(DICT,'parameters','{"width":900}')
 begin;check_run(run,model);raise 'Aceptó edición';rescue RuntimeError=>e;raise if e.message=='Aceptó edición';end
 model.entities.delete(b)
 begin;check_run(run,model);raise 'Aceptó módulo eliminado';rescue RuntimeError=>e;raise if e.message=='Aceptó módulo eliminado';end
 puts 'Vínculos y detección de cambios: OK (API simulada)'
end
