# encoding: UTF-8
module Marea::Modulos
 module SheetMarkers
  extend self
  # Pick points from the final painted silhouette, including notches and occlusion.
  def mark(faces,x,y,w,h,wanted,limit=nil)
   pixels=Array.new(h.ceil){Array.new(w.ceil)}
   faces.each do |ref,q|
    q=q.map{|a,b|[a-x,b-y]};lo,hi=q.map(&:last).minmax
    ([0,lo.ceil].max..[h.ceil-1,hi.floor].min).each do |v|
     xs=[];q.each_with_index do |(a,b),i|
      c,d=q[(i+1)%q.size];xs<<a+(v-b)*(c-a)/(d-b) if (b>v)!=(d>v)
     end
     xs.sort.each_slice(2){|a,b|next unless b;l=[0,a.ceil].max;r=[w.ceil-1,b.floor].min;pixels[v].fill(ref,l,r-l+1) if l<=r}
    end
   end
   choices=Hash.new{|hh,k|hh[k]=[]}
   (1...pixels.size-1).step(2) do |v|
    row=pixels[v];i=0
    while i<row.size
     ref=row[i];j=i+1;j+=1 while j<row.size && row[j]==ref
     if ref && wanted.include?(ref) && j-i>=3
      [i+1,[i+5,j-2].min,(i+j-1)/2,[j-6,i+1].max,j-2].uniq.each do |u|
       next unless pixels[v-1][u]==ref && pixels[v+1][u]==ref
       [-1,1].each do |side|
        edge=u+side*8;mid=edge+side*18
        next if mid-18<1 || mid+18>=w || v<11 || v+11>=h
        # Prefer the badge just outside the silhouette, then on the same piece.
        near=row[mid];cost=(near.nil? ? 0 : near==ref ? 1 : 2)
        clear=[u-i,j-1-u,5].min
        choices[ref]<<[cost, (5-clear)*2+(v-h/2).abs*0.01,u,v,side,mid]
       end
      end
     end
     i=j
    end
   end
   out='';occupied=[];done=[]
   choices.keys.sort_by{|r|choices[r].size}.each do |r|
    break if limit && done.size>=limit
    choices[r].sort.each do |_,__,u,v,side,mid|
     l,rr=[u,mid-18,mid+18].minmax;box=[l-3,v-12,rr+3,v+12]
     next if occupied.any?{|a,b,c,d|a<box[2] && c>box[0] && b<box[3] && d>box[1]}
     occupied<<box;done<<r
     u+=x;mid+=x;v+=y
     out+="<g data-piece='#{r}'>"+StudioSheets.line([u,v],[mid-side*18,v],'#775137',1.3)+"<circle cx='#{u}' cy='#{v}' r='1.7' fill='#6a422b'/><rect x='#{mid-18}' y='#{v-8}' width='36' height='16' rx='4' fill='white' stroke='#ae9078'/>"+StudioSheets.tx(mid,v+4,r,11,true,'middle')+'</g>';break
    end
   end
   [out,done]
  end
 end
end
