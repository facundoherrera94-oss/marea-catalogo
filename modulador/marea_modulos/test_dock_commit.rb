require_relative 'placement'
require_relative 'dock_tool'
module Sketchup
 def self.active_model;@model;end
 def self.active_model=(m);@model=m;end
end
module Marea::Modulos
 model=Object.new;model.instance_variable_set(:@ops,[])
 def model.active_path;nil;end
 def model.selection;@selection ||= Class.new { def clear;end;def add(i);end }.new;end
 def model.start_operation(*a);@ops << :start;end
 def model.commit_operation;@ops << :commit;end
 def model.abort_operation;@ops << :abort;end
 Sketchup.active_model=model
 item=Object.new;item.instance_variable_set(:@transformation,[1,2,3]);item.instance_variable_set(:@definition,:original)
 def item.valid?;true;end;def item.locked?;false;end;def item.definition;@definition;end
 def item.transformation;@transformation;end;def item.transformation=(t);@transformation=t;end
 make=lambda do
  tool=DockTool.allocate
  {model:model,item:item,source_definition: :original,source_transform:[1,2,3],locked:true,pose:{'origin'=>[0,0,0]},candidate:{'label'=>'target'},raw_hit:{},finished:false}.each { |k,v| tool.instance_variable_set('@'+k.to_s,v) }
  def tool.describe(raw);{'label'=>'target'};end
  def tool.transformation(pose);[4,5,6];end
  def tool.cancel(*args);@finished=true;end
  def tool.report;end
  tool
 end
 tool=make.call;tool.apply
 raise 'Commit not atomic' unless model.instance_variable_get(:@ops)==[:start,:commit] && item.transformation==[4,5,6]
 model.instance_variable_set(:@ops,[]);tool=make.call;tool.apply
 raise 'Changed source was moved' unless model.instance_variable_get(:@ops).empty? && item.transformation==[4,5,6]
 item.transformation=[1,2,3];tool=make.call;def tool.describe(raw);{'label'=>'changed'};end;tool.apply
 raise 'Changed target was moved' unless model.instance_variable_get(:@ops).empty? && item.transformation==[1,2,3]
 tool=make.call;tool.instance_variable_set(:@locked,false);tool.apply
 raise 'Unlocked destination was committed' unless model.instance_variable_get(:@ops).empty?
 puts 'Dock commit guards OK (mocked SketchUp API)'
end
