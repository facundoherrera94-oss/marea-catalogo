require_relative 'planner'
require_relative 'project_review'
module Marea::Modulos
 def self.r30(id,x,y=0,z=0,a=0,parts=nil)
  {'id'=>id,'label'=>id.to_s,'origin'=>[x,y,z],'angle'=>a,'data'=>{'parts'=>parts||[{'name'=>'Placa','role'=>'panel','pos'=>[0,0,0],'size'=>[600,400,18]}]}}
 end
 raise 'Contacto marcado' unless ProjectReview.collisions([r30(1,0),r30(2,600)]).empty?
 raise 'Cruce no detectado' unless ProjectReview.collisions([r30(1,0),r30(2,590)]).length==1
 raise 'Alturas separadas' unless ProjectReview.collisions([r30(1,0),r30(2,0,0,18)]).empty?
 raise 'Giro contacto' unless ProjectReview.collisions([r30(1,0),r30(2,1000,0,0,Math::PI/2)]).empty?
 raise 'Giro cruce' unless ProjectReview.collisions([r30(1,0),r30(2,990,0,0,Math::PI/2)]).length==1
 l=[{'name'=>'Piso L','role'=>'panel','pos'=>[0,0,0],'size'=>[600,600,18],'footprint'=>[[0,0],[200,0],[200,400],[600,400],[600,600],[0,600]]}]
 small=[{'name'=>'Placa chica','role'=>'panel','pos'=>[0,0,0],'size'=>[100,100,18]}]
 raise 'Hueco de L marcado' unless ProjectReview.collisions([r30(1,0,0,0,0,l),r30(2,300,100,0,0,small)]).empty?
 raise 'Brazo L no detectado' unless ProjectReview.collisions([r30(1,0,0,0,0,l),r30(2,100,100,0,0,small)]).length==1
 p=Planner.plan(Planner::DEFAULTS)
 a=r30(1,0);a['data']=p;b=r30(2,p['parameters']['width']);b['data']=p
 raise 'Módulos adyacentes' unless ProjectReview.collisions([a,b]).empty?
 b['origin'][0]-=10
 raise 'Módulos superpuestos' if ProjectReview.collisions([a,b]).empty?
 puts 'Release 0.30: contacto, penetración, altura, rotación, hueco L y módulos completos OK'
end
