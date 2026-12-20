require_relative 'planner'
module Marea::Modulos
 n=0
 check=lambda { |ok| raise 'Infill assertion failed' unless ok;n+=1 }
 plan=lambda { |p| Planner.plan({'module_type'=>'infill','width'=>764,'height'=>764,'depth'=>480}.merge(p)) }
 (0..5).each do |nx|
  (0..5).each do |nz|
   next if nx+nz==0
   d=plan.call('infill_kind'=>'divisions','infill_vertical'=>nx,'infill_horizontal'=>nz)
   parts=d['parts'];check.call(parts.length==nx+(nx+1)*nz)
   parts.combination(2).each do |a,b|
    overlap=3.times.all? { |i| [a['pos'][i]+a['size'][i],b['pos'][i]+b['size'][i]].min-[a['pos'][i],b['pos'][i]].max>0.001 }
    check.call(!overlap)
   end
   check.call(d['annotations'].length==nx+nz+2)
  end
 end
 %w[inset overlay].each do |fit|
  d=plan.call('infill_kind'=>'doors','infill_fit'=>fit);fronts=d['parts'].select { |q| q['tag']=='Puertas' }
  check.call(fronts.length==2);check.call((fronts[1]['pos'][0]-fronts[0]['pos'][0]-fronts[0]['size'][0]-2).abs<0.001)
  d=plan.call('infill_kind'=>'drawers','infill_fit'=>fit,'infill_heights'=>'*; *; 150')
  fronts=d['parts'].select { |q| q['tag']=='Frentes de cajones' };check.call(fronts[0]['size'][2]==fronts[1]['size'][2]);check.call(fronts[2]['size'][2]==150)
  check.call(d['parts'].count { |q| q['role']=='panel' }==18)
 end
 f=Infill.frame([[10,20,30],[10,820,30],[10,20,830],[-490,20,30]])
 check.call(f['width']==800 && f['height']==800 && f['depth']==500)
 [{'infill_vertical'=>0,'infill_horizontal'=>0,'infill_kind'=>'divisions'},{'infill_kind'=>'drawers','drawer_depth'=>600},{'infill_kind'=>'drawers','infill_heights'=>'500;500;500'}].each do |p|
  failed=false;begin;plan.call(p);rescue StandardError;failed=true;end;check.call(failed)
 end
 puts "Infill: #{n} assertions OK"
end
