# encoding: UTF-8
module Marea::Modulos
 module WallBrackets
  def self.apply(p,parts)
   return unless p['wall_brackets'] && p['hardware']
   raise 'Las escuadras aleteadas necesitan techo, fondo y ambos laterales.' unless p['top_mode']=='panel' && p['left_side'] && p['right_side'] && p['back_mode']!='none' && Float(p['back'])>0
   count=Planner.number(p,'wall_bracket_count',2,8)
   raise 'La cantidad de escuadras debe ser entera.' unless count==count.to_i
   w=Float(p['width']);h=Float(p['height']);d=Float(p['depth']);t=Float(p['thickness']);b=Float(p['back'])
   width=50.0;depth=30.0;height=45.0
   raise 'No queda ancho para las escuadras.' if (w-2*t-width)/(count-1)<width
   count.to_i.times do |i|
    x=t+(w-2*t-width)*i/(count-1)
    parts << {'name'=>'Escuadra aleteada para alacena · esquemática','pos'=>[x,d-b-depth,h-t-height],'size'=>[width,depth,height],
      'tag'=>'Escuadras de colgado','material'=>'Acero','role'=>'hardware','edges'=>[],'default_edges'=>[],
      'segments'=>[[[0,depth-2,0],[width,2,height]],[[0,0,height-2],[width,depth-2,2]],[[0,depth-12,0],[2,10,height-2]],[[width-2,depth-12,0],[2,10,height-2]]]}
   end
  end
 end
end
