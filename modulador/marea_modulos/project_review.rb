# encoding: UTF-8
require_relative 'manufacturing'
module Marea::Modulos
 module ProjectReview
  def self.world_parts(record)
   angle=record['angle'];c=Math.cos(angle);s=Math.sin(angle);o=record['origin']
   record['data']['parts'].select { |p| p['role']=='panel' }.flat_map do |p|
    Manufacturing.solids(p).map do |solid|
     q=solid.dup;x,y,z=q['pos']
     q['pos']=[o[0]+c*x-s*y,o[1]+s*x+c*y,o[2]+z]
     q['rotation_z']=angle+q.fetch('rotation_z',0)
     q['name']=p['name'];q
    end
   end
  end
  def self.collisions(records)
   shapes=records.map { |r| world_parts(r) };issues=[]
   records.each_with_index do |a,i|
    ((i+1)...records.length).each do |j|
     b=records[j];pairs=[]
     shapes[i].each do |x|
      shapes[j].each { |y| pairs<<[x['name'],y['name']] if Manufacturing.overlap?(x,y) }
     end
     pairs.uniq!;next if pairs.empty?
     examples=pairs.first(3).map { |x,y| "#{x} / #{y}" }.join('; ')
     issues<<{'level'=>'error','code'=>'module_collision','ids'=>[a['id'],b['id']],
      'message'=>"#{a['label']} y #{b['label']}: #{pairs.length} cruce(s) entre placas calculadas. #{examples}.",
      'fix'=>'Revisá la ubicación, el ancho o la profundidad de ambos módulos. Un contacto sin penetración no se considera cruce.'}
    end
   end
   issues
  end
 end
end
