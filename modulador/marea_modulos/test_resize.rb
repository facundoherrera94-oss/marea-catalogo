require_relative 'planner'
require_relative 'resize_math'
module Marea
  module Modulos
    def self.check_resize
      count=0
      check=lambda { |name,ok| raise "FALLÓ: #{name}" unless ok;count+=1 }
      original=Planner.plan({})['parameters'];serialized=Marshal.dump(original)
      (0..2).each do |axis|
        [-1,1].each do |sign|
          value=[1000,650,1000][axis]
          p,shift=ResizeMath.parameters(original,axis,value,sign)
          data=Planner.plan(p)
          check.call('medida final',data['parameters'][ResizeMath::KEYS[axis]]==value)
          original.each { |key,v| check.call('conserva '+key,p[key]==v) unless key==ResizeMath::KEYS[axis] }
          old=Float(original[ResizeMath::KEYS[axis]])
          check.call('extremo fijo',sign>0 ? shift==[0.0,0.0,0.0] : (shift[axis]+value-old).abs<0.001)
          check.call('laterales mantienen espesor',data['parts'].select { |q| q['name'].start_with?('Lateral ') }.all? { |q| q['size'][0]==18 })
        end
      end
      check.call('original sin mutaciones',Marshal.dump(original)==serialized)
      drawer=Planner.plan({'drawer_auto'=>false,'drawer_depth'=>400,'height'=>900,'columns'=>[{'kind'=>'drawers','shelves'=>0,'doors'=>0,'drawers'=>3,'drawer_heights'=>'*; *; 150'}]})['parameters']
      p,_=ResizeMath.parameters(drawer,2,1100,1);d=Planner.plan(p)
      fronts=d['parts'].select { |q| q['tag']=='Frentes de cajones' }
      check.call('cubiertero fijo',fronts.last['size'][2]==150)
      check.call('asteriscos iguales',fronts[0]['size'][2]==fronts[1]['size'][2])
      check.call('corredera fija',d['parts'].select { |q| q['material']=='Corredera' }.all? { |q| q['size'][1]==400 })
      rejected=false
      begin
        p,_=ResizeMath.parameters(drawer,1,300,1);Planner.plan(p)
      rescue StandardError
        rejected=true
      end
      check.call('rechaza corredera que no entra',rejected)
      rods=Planner.plan({'height'=>2000,'depth'=>600,'columns'=>[{'kind'=>'shelves','shelves'=>0,'doors'=>0,'drawers'=>3,'rod_mode'=>'single','rod_discount'=>4,'rod_central'=>'no'}]})['parameters']
      p,_=ResizeMath.parameters(rods,0,1000,-1);r=Planner.plan(p)
      check.call('barral recalculado',r['parts'].find { |q| q['tag']=='Barrales' }['size'][0]==1000-36-4)
      base=Planner.plan({'module_type'=>'plinth','height'=>100,'width'=>2400})['parameters']
      p,_=ResizeMath.parameters(base,0,1800,1)
      check.call('zócalo conserva travesaños',Planner.plan(p)['parts'].length==6)
      check.call('rayo en eje X',ResizeMath.ray_parameter([0,0,0],[1,0,0],[250,10,1000],[0,0,-1])==250)
      check.call('vista paralela',ResizeMath.ray_parameter([0,0,0],[0,0,1],[250,10,1000],[0,0,-1]).nil?)
      count
    end
  end
end
