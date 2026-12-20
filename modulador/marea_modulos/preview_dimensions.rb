# encoding: UTF-8
module Marea::Modulos
 module PreviewDimensions
  def self.build(data)
   parts=data['parts'];result=[]
   data.fetch('regions',[]).each do |r|
    center=r['x']+r['width']/2;lo=r['z'];hi=lo+r['height']
    local=parts.select { |q| q['role']=='panel' && q['pos'][0]<center && q['pos'][0]+q['size'][0]>center && q['pos'][2]<hi && q['pos'][2]+q['size'][2]>lo }
    drawers=local.select { |q| q['tag']=='Frentes de cajones' }
    drawers.each do |q|
     result<<{'kind'=>'drawer','label'=>q['name'],'column'=>r['column'],'space'=>r['space'],'x'=>q['pos'][0],'z'=>q['pos'][2],'width'=>q['size'][0],'height'=>q['size'][2]}
    end
    blocks=local.select { |q| q['tag']=='Frentes de cajones' || (%w[Estantes Estructura Bauleras].include?(q['tag']) && q['size'].each_with_index.min[1]==2) }
    intervals=blocks.map { |q| [[lo,q['pos'][2]].max,[hi,q['pos'][2]+q['size'][2]].min] }.sort
    merged=[];intervals.each do |a,b|
     if !merged.empty? && a<=merged.last[1];merged.last[1]=[merged.last[1],b].max
     else;merged<<[a,b];end
    end
    cursor=lo;gaps=[]
    merged.each { |a,b| gaps<<[cursor,a] if a-cursor>0.1;cursor=[cursor,b].max };gaps<<[cursor,hi] if hi-cursor>0.1
    gaps.each_with_index do |(a,b),i|
     # No etiquetar luces de montaje ni reservas de gola como huecos de estantes.
     next if b-a<60 && !drawers.empty?
     result<<{'kind'=>'clear','label'=>"Luz libre #{i+1}",'column'=>r['column'],'space'=>r['space'],'x'=>r['x'],'z'=>a,'width'=>r['width'],'height'=>b-a}
    end
   end
   result
  end
 end
end
