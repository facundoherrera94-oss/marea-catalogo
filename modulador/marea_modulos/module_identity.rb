# encoding: UTF-8
module Marea::Modulos
 module ModuleIdentity
  def self.number(code);code.to_s.match?(/\AM\d+\z/) ? code[1..].to_i : 0;end
  def self.format(number);'M'+number.to_s.rjust(2,'0');end
  def self.next_code(model)
   all=model.definitions.flat_map { |d| d.instances.to_a }
   format([model.get_attribute(DICT,'module_sequence',0).to_i,*all.map { |q| number(q.get_attribute(DICT,'module_code','')) }].max+1)
  end
  def self.assign(model,item)
   code=item.get_attribute(DICT,'module_code','')
   all=model.definitions.flat_map { |d| d.instances.to_a }.select { |q| q.valid? }
   owner=item.get_attribute(DICT,'module_code_owner',nil)
   unique=number(code)>0 && (!owner || owner==item.persistent_id) && all.none? { |q| q!=item && q.get_attribute(DICT,'module_code','')==code && (!q.get_attribute(DICT,'module_code_owner') || q.get_attribute(DICT,'module_code_owner')==q.persistent_id) }
   unless unique
    last=[model.get_attribute(DICT,'module_sequence',0).to_i,*all.map { |q| number(q.get_attribute(DICT,'module_code','')) }].max
    code=format(last+1);model.set_attribute(DICT,'module_sequence',last+1)
   end
   item.set_attribute(DICT,'module_code',code);item.set_attribute(DICT,'module_code_owner',item.persistent_id)
   code
  end
  def self.label(item,p)
   category={'kitchen'=>'Cocina','wardrobe'=>'Placard','free'=>'Libre'}[p['category']]||'Libre'
   category+=' · Zócalo' if p['module_type']=='plinth'
   code=item.get_attribute(DICT,'module_code')
   [code,category,(p['name'] unless p['name']==code)].compact.join(' · ')
  end
  def self.references(parts,code)
   counts=Hash.new(0)
   parts.map do |part|
    prefix=part['role']=='panel' ? 'P' : 'H';counts[prefix]+=1
    "#{code}-#{prefix}#{counts[prefix].to_s.rjust(2,'0')}"
   end
  end
 end
end
