require_relative 'planner'
require_relative 'wizard'
module Marea::Modulos
 def self.check28(v,msg);raise msg unless v;end
 p=Marshal.load(Marshal.dump(Planner::DEFAULTS))
 Wizard::STEPS.each { |step| check28(Wizard.validate(step,p)['ok'],"Paso #{step}") }
 bad=p.merge('material'=>'')
 check28(Wizard.validate('estructura',bad)['ok'],'Material futuro no bloquea estructura')
 begin;Wizard.validate('materiales',bad);raise 'Aceptó material vacío';rescue RuntimeError=>e;raise if e.message=='Aceptó material vacío';end
 bad=p.merge('width'=>20)
 begin;Wizard.validate('medidas',bad);raise 'Aceptó ancho inválido';rescue RuntimeError=>e;raise if e.message=='Aceptó ancho inválido';end
 cap=p.merge('top_mode'=>'rails','cap_enabled'=>true)
 check28(Wizard.validate('estructura',cap)['ok'],'Estructura con tapa')
 plinth=p.merge('module_type'=>'plinth','height'=>100)
 %w[inicio medidas estructura materiales revision].each { |step| check28(Wizard.validate(step,plinth)['ok'],"Zócalo #{step}") }
 corners=p.merge('corner_type'=>'l','width'=>1000,'depth'=>1000,'height'=>820,'top_mode'=>'rails_vertical','base_mode'=>'legs')
 check28(Wizard.validate('revision',corners)['ok'],'Revisión esquinero')
 puts 'Release 0.28: validación por etapas, independencia de opciones posteriores y variantes OK'
end
