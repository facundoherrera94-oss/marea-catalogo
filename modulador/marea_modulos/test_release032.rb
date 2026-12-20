require_relative 'planner'
require_relative 'drawings'
module Marea::Modulos
 p=JSON.parse(JSON.generate(Planner::DEFAULTS));data=Manufacturing.ensure_valid!(Planner.plan(p))
 html=Drawings.html([{code:'M01',name:'Prueba <&>',data:data}],'Proyecto <script>')
 raise 'Referencia ausente' unless html.include?('M01-P01') && html.include?('Listado de placas')
 raise 'HTML sin escape' if html.include?('<script></h2>') || !html.include?('Proyecto &lt;script&gt;')
 raise 'Faltan vistas' unless ['Frente','Planta','Lateral'].all? { |v| html.include?(v) }
 parts=Production.assembly_parts(data);refs=ModuleIdentity.references(parts,'M01')
 raise 'Referencias duplicadas' unless refs.uniq.length==parts.length
 raise 'Formatos números' unless ModuleIdentity.format(1)=='M01' && ModuleIdentity.format(100)=='M100'
 File.write('/tmp/marea_planos32.html',html)
 puts 'Planos: referencias, cotas, vistas, HTML seguro y listado OK'
end
module Marea::Modulos
 DICT='test' unless const_defined?(:DICT)
 class IdentityFake
  attr_reader :persistent_id
  attr_accessor :instances
  def initialize(id=0);@persistent_id=id;@a={};@instances=[];end
  def valid?;true;end
  def get_attribute(d,k,v=nil);@a.fetch(k,v);end
  def set_attribute(d,k,v);@a[k]=v;end
  def definitions;[@definition ||= self];end
 end
 model=IdentityFake.new;a=IdentityFake.new(1);b=IdentityFake.new(2);model.instances=[a,b]
 raise 'M01' unless ModuleIdentity.assign(model,a)=='M01'
 raise 'M02' unless ModuleIdentity.assign(model,b)=='M02'
 raise 'Conservar edición' unless ModuleIdentity.assign(model,a)=='M01'
 copy=IdentityFake.new(3);copy.set_attribute(DICT,'module_code','M01');copy.set_attribute(DICT,'module_code_owner',1);model.instances<<copy
 raise 'Copia afecta original' unless ModuleIdentity.assign(model,a)=='M01'
 raise 'Copia duplicada' unless ModuleIdentity.assign(model,copy)=='M03'
 model.instances.delete(b);c=IdentityFake.new(4);model.instances<<c
 raise 'Reutiliza eliminado' unless ModuleIdentity.assign(model,c)=='M04'
 puts 'Numeración: creación correlativa, edición, copia y huecos OK'
end
