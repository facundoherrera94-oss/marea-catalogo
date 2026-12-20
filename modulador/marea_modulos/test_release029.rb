require_relative 'dock_math'
require_relative 'placement'
require_relative 'dock_tool'
module Marea::Modulos
 moving={'box'=>[[0,0,0],[600,400,700]],'angle'=>0,'origin'=>[0,0,250]}
 [0,Math::PI/2,Math::PI/4,-Math::PI/3].each do |angle|
  target={'angle'=>angle,'points'=>DockMath.corners([[0,0,0],[800,500,800]]).map { |q| DockMath.rotate(q,angle) },'hit'=>DockMath.rotate([800,250,400],angle)}
  {'right'=>[1,0,0],'left'=>[-1,0,0],'front'=>[0,-1,0],'back'=>[0,1,0],'floor'=>[0,0,1],'ceiling'=>[0,0,-1]}.each do |mode,n|
   t=target.merge('normal'=>DockMath.rotate(n,angle))
   raise 'Lado automático incorrecto' unless DockMath.auto_mode(t)==mode
   actual=DockMath.pose(moving,t,{'mode'=>'auto','gap'=>3})
   expected=DockMath.pose(moving,t,{'mode'=>mode,'gap'=>3})
   raise 'Posición automática diferente a precisa' unless actual==expected
  end
 end
 raise 'Cara libre vertical' unless DockMath.auto_mode({'normal'=>[1,0,0]})=='wall'
 begin
  DockMath.auto_mode({'normal'=>[0.707,0,0.707]});raise 'Aceptó cara inclinada'
 rescue RuntimeError=>e;raise if e.message=='Aceptó cara inclinada';end
 view=Object.new;def view.invalidate;end
 ['click','review'].each do |mode|
  tool=DockTool.allocate
  tool.instance_variable_set(:@options,{'confirm'=>mode})
  def tool.onMouseMove(*args);@candidate={};@pose={};end
  def tool.report;end
  def tool.apply;@applied=true;end
  tool.onLButtonDown(0,1,1,view)
  raise 'Confirmación incorrecta' unless !!tool.instance_variable_get(:@applied)==(mode=='click')
 end
 tool=DockTool.allocate;tool.instance_variable_set(:@options,{'confirm'=>'click'})
 def tool.onMouseMove(*args);@candidate={};@pose=nil;end
 def tool.apply;raise 'Aplicó destino inválido';end
 tool.onLButtonDown(0,1,1,view)
 puts 'Release 0.29: lados automáticos girados, caras libres, inclinación y clic/revisión OK (API simulada)'
end

require_relative 'planner'
require_relative 'toolbar'
module Sketchup
 def self.active_model;@model;end
 def self.active_model=(model);@model=model;end
end
module UI
 def self.inputbox(*args);[25,'Roble',10];end
 def self.messagebox(message);raise message;end
end
module Marea::Modulos
 item=Object.new;def item.locked?;false;end
 model=Object.new;model.instance_variable_set(:@item,item)
 def model.active_path;nil;end
 def model.selection;[@item];end
 Sketchup.active_model=model
 def self.cancel_placement;end
 def self.placement_record(item);{'parameters'=>Planner::DEFAULTS.merge('height'=>820,'top_mode'=>'rails_vertical')};end
 def self.generate(p,item,model);@cap_result=Planner.plan(p);end
 cap_selected
 result=@cap_result
 raise 'Atajo cambió alto o no generó tapa' unless result['parameters']['height']==820 && result['parts'].any? { |p| p['tag']=='Tapas' && p['size'][2]==25 }
 puts 'Atajo tapa: configuración y planificación real con selección simulada OK'
end
