require_relative 'planner'
require_relative 'project_review_ui'
module Sketchup
 class ComponentInstance
  attr_reader :persistent_id,:name
  def initialize(id,attrs);@persistent_id=id;@name="Elemento #{id}";@attrs=attrs;end
  def get_attribute(dict,key,default=nil);@attrs.fetch(key,default);end
  def valid?;true;end
 end
 def self.active_model;@model;end
 def self.active_model=(model);@model=model;end
end
module Marea::Modulos
 DICT='test' unless const_defined?(:DICT)
 def self.placement_record(q)
  {'parameters'=>Planner::DEFAULTS,'origin'=>[(q.persistent_id-1)*800,0,0],'angle'=>0}
 end
 def self.check_run(q,model);raise 'Corrida desactualizada';end
 def self.check_countertop(q,model);{'warnings'=>['Verificar bacha']};end
 model=Object.new
 def model.active_path;nil;end
 def model.entities;@entities;end
 a=Sketchup::ComponentInstance.new(1,{'module'=>true});b=Sketchup::ComponentInstance.new(2,{'module'=>true})
 run=Sketchup::ComponentInstance.new(3,{'shared_run'=>true,'source_ids'=>'[1,2]'})
 countertop=Sketchup::ComponentInstance.new(4,{'countertop'=>true,'source_ids'=>'[2]'})
 model.instance_variable_set(:@entities,[a,b,run,countertop]);Sketchup.active_model=model
 data=project_review_data(model,[a])
 raise 'No expande conjunto transitivo' unless data['items'].length==4 && data['modules']==2
 raise 'No informa corrida desactualizada' unless data['issues'].any? { |i| i['level']=='error'&&i['message'].include?('Corrida desactualizada') }
 raise 'No informa aviso mesada' unless data['issues'].any? { |i| i['message'].include?('Verificar bacha') }
 puts 'Revisión: expansión transitiva, error de corrida y advertencia de mesada OK (API simulada)'
end
