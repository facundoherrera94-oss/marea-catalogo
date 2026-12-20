# encoding: UTF-8
require_relative 'drawings'
require_relative 'sheet_markers'
require_relative 'assembly_sheet'
module Marea::Modulos
 module StudioSheets
  extend self
  def esc(s);Drawings.h(s);end
  def n(x);Drawings.n(x).tr('.',',');end
  def tx(x,y,s,k=14,b=false,anchor='start',color='#302c28')
   "<text x='#{x}' y='#{y}' font-family='Arial,sans-serif' font-size='#{k}' font-weight='#{b ? 'bold' : 'normal'}' text-anchor='#{anchor}' fill='#{color}'>#{esc(s)}</text>"
  end
  def line(a,b,c='#80786f',w=1)
   "<line x1='#{a[0]}' y1='#{a[1]}' x2='#{b[0]}' y2='#{b[1]}' stroke='#{c}' stroke-width='#{w}'/>"
  end
  def rect(x,y,w,h,c);"<rect x='#{x}' y='#{y}' width='#{w}' height='#{h}' fill='#{c}'/>";end
  def dim(a,b,off,v,num)
   u=v ? [off,a[1]] : [a[0],off];w=v ? [off,b[1]] : [b[0],off]
   line(a,u,'#aaa299',0.8)+line(b,w,'#aaa299',0.8)+line(u,w)+[u,w].map{|x,y|line([x-3,y+3],[x+3,y-3])}.join+tx((u[0]+w[0])/2+(v ? 7 : 0),(u[1]+w[1])/2-4,n(num),14,true,v ? 'start' : 'middle')
  end
  def view(es,kind,x,y,w,h,labels=false)
   return '' if es.empty?
   proj=lambda{|a,b,c| case kind;when :iso;[a+0.52*b,0.20*a-0.36*b-c];when :front;[a,-c];when :plan;[a,-b];else;[b,-c];end}
   depth=lambda{|a,b,c| case kind;when :iso;0.52*a-b+0.464*c;when :front;-b;when :plan;c;else;a;end}
   polys=[];centers={};all=[]
   # Orden posterior a anterior entre sólidos disjuntos en los ejes del módulo.
   bounds=es.map{|e|Drawings.vertices(e[0]).flatten(1).transpose.map(&:minmax)}
   order=(0...es.size).to_a;sorted=[]
   dirs=kind==:iso ? [1,-1,1] : kind==:front ? [0,-1,0] : kind==:plan ? [0,0,1] : [1,0,0]
   until order.empty?
    i=order.find{|u|order.none?{|v| next false if u==v
     back=false;forward=false
     dirs.each_with_index{|dir,k|next if dir==0;a,b=dir>0 ? [bounds[v][k],bounds[u][k]] : [bounds[u][k],bounds[v][k]]
      back ||= a[1]<=b[0]+0.00001;forward ||= b[1]<=a[0]+0.00001}
     back && !forward}} || order.first
    sorted<<es[i];order.delete(i)
   end
   sorted.each_with_index do |e,idx|
    l,r=Drawings.vertices(e[0]);faces=[l,r]+l.each_index.map{|i|j=(i+1)%l.size;[l[i],l[j],r[j],r[i]]}
    pts=(l+r).map{|v|proj.call(*v)};all.concat(pts);centers[e[1]]=pts.transpose.map{|vs|vs.sum.to_f/vs.length}
    faces.each do |f|
     q=f.map{|v|proj.call(*v)};area=q.each_with_index.sum{|v,i|b=q[(i+1)%q.size];v[0]*b[1]-v[1]*b[0]}
     next if area.abs<0.001
     tint=kind!=:iso ? '#f8f7f3' : f.map(&:last).uniq.size==1 ? '#ebe2d2' : f.map(&:first).uniq.size==1 ? '#c8bba6' : '#f5eee3'
     polys<<[idx,f.sum{|v|depth.call(*v)}/f.size,q,tint]
    end
   end
   xx,yy=all.transpose;dx=xx.max-xx.min;dy=yy.max-yy.min;s=[(w-115)/[dx,1].max,(h-64)/[dy,1].max].min
   ox=x+(w-dx*s)/2-xx.min*s;oy=y+(h-dy*s)/2-yy.min*s
   pt=lambda{|v|[ox+v[0]*s,oy+v[1]*s]}
   faces=polys.sort_by{|v|v[0,2]}.map{|idx,_,q,c|[sorted[idx][1],q.map{|v|pt.call(v)},c]}
   ghosts=labels.is_a?(Hash) ? labels.fetch(:ghost,[]) : []
   faded,faces=faces.partition{|ref,_,_|ghosts.include?(ref)}
   context=faded.map{|_,q,_|"<polygon points='#{q.map{|a|a.join(',')}.join(' ')}' fill='none' stroke='#dcd9d4' stroke-width='0.55'/>"}.join
   names=es.to_h { |part,ref| [ref,part.fetch('drawing_definition',part['name'])] }
   out=context+faces.map{|ref,q,c|"<polygon #{labels.is_a?(Hash) && labels[:editable] ? "data-target='#{esc(ref)}' data-name='#{esc(names[ref])}'" : ''} points='#{q.map{|v|v.map{|a|a.round(2)}.join(',')}.join(' ')}' fill='#{c}' stroke='#514b44' stroke-width='0.9' stroke-linejoin='round'/>"}.join
   if labels
    marks,done=SheetMarkers.mark(faces,x,y,w,h,labels[:wanted],labels[:limit]);labels[:done]=done;out+=marks
   elsif kind!=:iso
    if kind==:front
     es.select{|e|['Puertas','Puertas corredizas','Frentes de cajones'].include?(e[0]['tag'])}.each{|e|vx,vy=pt.call(centers[e[1]]);out+=tx(vx,vy+4,e[1],12,true,'middle')}
     fronts=es.map(&:first).select{|q|q['tag']=='Frentes de cajones'}.sort_by{|q|q['pos'][2]}
     adjacent=fronts.each_cons(2).find{|a,b|(a['pos'][0]-b['pos'][0]).abs<0.01 && (b['pos'][2]-a['pos'][2]-a['size'][2]).between?(0.1,30)}
     if adjacent
      a,b=adjacent;gap=b['pos'][2]-a['pos'][2]-a['size'][2];cx=x+9;cy=y+h/2
      out+=rect(cx,cy-18,31,12,'#d0c2ad')+rect(cx,cy+6,31,12,'#d0c2ad')+dim([cx+31,cy-6],[cx+31,cy+6],cx+42,true,gap)+tx(cx,cy+38,'Luz entre',11)+tx(cx,cy+51,'frentes¹',11)+tx(cx,cy+69,'¹ Ampliada',10)
     end
    elsif kind==:side
     es.select{|e|e[0]['name'].match?(/Cajón \d+ Lateral I\z/)}.each{|e|q=e[0];_,b,c=q['pos'];_,bb,cc=q['size'];vx,vy=pt.call([b,-c-cc]);out+="<rect x='#{vx}' y='#{vy}' width='#{bb*s}' height='#{cc*s}' fill='none' stroke='#877e72' stroke-dasharray='4 3'/>"}
    end
    a=all.select{|v|v[0]==xx.min}.max_by(&:last);b=all.select{|v|v[0]==xx.max}.max_by(&:last)
    c=all.select{|v|v[1]==yy.min}.max_by(&:first);f=all.select{|v|v[1]==yy.max}.max_by(&:first)
    if kind==:side
     leg=es.find{|q,_|q['name'].start_with?('Pata plástica')};drawer=es.reverse.find{|q,_|q['name'].match?(/Cajón \d+ Lateral I\z/)}
     if leg
      q=leg.first;_,b0,c0=q['pos'];_,bb,cc=q['size'];out+=dim(pt.call([b0+bb,-c0]),pt.call([b0+bb,-c0-cc]),ox+xx.max*s+51,true,cc)
     end
     if drawer
      q=drawer.first;_,b0,c0=q['pos'];_,bb,cc=q['size'];out+=dim(pt.call([b0,-c0-cc]),pt.call([b0+bb,-c0-cc]),oy+yy.min*s-16,false,bb)
     end
    end
    out+=dim(pt.call(a),pt.call(b),oy+yy.max*s+19,false,dx)+dim(pt.call(c),pt.call(f),ox+xx.max*s+13,true,dy)
   end
   out
  end
  def cut_size(part)
   size=part['size']
   axis=part['thickness_axis']
   return size.sort.reverse unless axis
   ([0,1,2]-[axis]).map { |i| size[i] }.sort.reverse+[size[axis]]
  end
  def fit_text(x,y,value,font,space)
   tag=tx(x,y,value,font)
   value.to_s.size*font*0.57>space ? tag.sub('<text ', "<text textLength='#{space}' lengthAdjust='spacingAndGlyphs' ") : tag
  end
  def table(group,x,y,ms,ii)
   out=tx(x,y,'REF.   /   PIEZA',12,true)+tx(x+292,y,'L × A × E · mm',12,true)+tx(x+460,y,'MATERIAL',12,true)
   group.each_with_index do |(part,ref),i|
    yy=y+28+i*23;name=part['name'].sub(/\AC\d+ Cajón \d+ /,'')
    out+=line([x,yy-17],[1081,yy-17],'#dcd6cd')+tx(x,yy,ms.map{|_,gg|gg[ii[i]][1]}.join(' / '),12,true)+tx(x+130,yy,name[0,24],12)+tx(x+292,yy,cut_size(part).map{|v|n(v)}.join(' × '),13)+tx(x+460,yy,part['material'].to_s[0,20],12)
   end
   out
  end
  def html(records,project,scene=nil)
   pages=[];csvrows=[]
   if records.size>1
    world=records.flat_map do |r|
     tr=r.fetch(:placement);a=tr.fetch('angle');x,y,z=tr.fetch('origin')
     r[:data]['parts'].filter_map do |p|
      next unless p['role']=='panel'
      u,v,h=p['pos'];[p.merge('pos'=>[x+u*Math.cos(a)-v*Math.sin(a),y+u*Math.sin(a)+v*Math.cos(a),z+h],'rotation_z'=>a+p.fetch('rotation_z',0)),r[:code]]
     end
    end
    title=rect(0,0,1120,792,'white')+tx(36,52,'MAREA MUEBLES   /   TALLER',13,true)+tx(36,92,'Vista general del conjunto',30,true)+line([36,108],[1084,108])
    title+=tx(36,142,project.to_s[0,65],16,true)+tx(1084,142,"#{records.count { |r| !r[:loose] }} módulos · #{records.count { |r| r[:loose] }} piezas independientes",15,true,'end')
    if scene
     title+=tx(36,189,'Ambiente · vista activa de SketchUp',16,true)+"<image x='36' y='209' width='540' height='480' preserveAspectRatio='xMidYMid meet' xmlns:xlink='http://www.w3.org/1999/xlink' xlink:href='#{scene}'/>"
    end
    x=scene ? 600 : 36;ww=1084-x
    title+=tx(x,189,'Elementos del conjunto · posición en el modelo',16,true)+view(world,:iso,x,210,ww,485,{wanted:records.map{|r|r[:code]}})
    pages<<title+line([36,736],[1084,736])+tx(36,762,'Conjunto   /   Sin escala',13,true)
   end
   records.each do |r|
    p=r[:data]['parameters'];parts=Production.assembly_parts(r[:data]);refs=ModuleIdentity.references(parts,r[:code])
    parts.each_with_index{|q,i|csvrows<<Workshop.row([r[:code],r[:name]].uniq.join(" · "),refs[i],q,p)}
    es=parts.each_with_index.filter_map{|q,i|[q,refs[i].split('-').last] if q['role']=='panel'}
    legs=parts.filter_map{|q|[q,''] if q['name'].to_s.start_with?('Pata plástica')}
    head=rect(0,0,1120,792,'white')+rect(34,32,5,48,'#a8754d')+tx(52,46,'MAREA MUEBLES   /   TALLER',12,true)+tx(52,78,[r[:code],r[:name].to_s[0,48]].reject(&:empty?).uniq.join("   ·   "),25,true)
    foot=tx(38,762,project.to_s[0,65],13,true)+tx(548,762,'Cotas en mm   ·   Sin escala   ·   Medidas nominales',12,false,'middle')
    extra=SideCover.extensions(p).sum
    foot=tx(38,762,project.to_s[0,40],13,true)+tx(548,762,"Casco #{n(p['width'])} mm · Ancho terminado #{n(p['width'].to_f+extra)} mm · Sin escala",12,false,'middle') if extra>0
    add=lambda{|title,body|pages<<head+tx(1082,70,title,15,true,'end')+line([34,94],[1086,94])+body+line([34,736],[1086,736])+foot}
    fronts,rest=es.partition{|q,_|['Puertas','Puertas corredizas','Frentes de cajones'].include?(q['tag'])}
    if fronts.any?{|q,_|q['tag']=='Puertas corredizas'}
     fronts,inner_fronts=fronts.partition{|q,_|q['tag']!='Frentes de cajones'}
     rest+=inner_fronts
    end
    boxes,body=rest.partition{|q,_|['Cajas de cajones','Fondos de cajones'].include?(q['tag'])}
    views=[]
    views<<['CON FRENTES','Frentes en posición de cierre',es,fronts] unless fronts.empty?
    views<<[r[:loose] ? 'PIEZA INDEPENDIENTE' : 'SIN FRENTES',r[:loose] ? parts.first['name'] : 'Estructura e interiores',body,body] unless body.empty?
    views<<['CAJONES','Cajas sin frente aplicado',boxes,boxes] unless boxes.empty?
    views.each_with_index do |(title,caption,geometry,listed),index|
     first=index==0
     spec={wanted:listed.map(&:last),editable:true}
     out=tx(38,129,caption,18,true)+view(geometry,:iso,34,145,502,first ? 335 : 530,spec)
     done=spec.fetch(:done,[])
     rows=listed.map{|q,ref|[ref,q['name'],cut_size(q).map{|v|n(v)}.join(' × '),q['material'].to_s]}
     bottom=first ? 480 : 684
     # Keep one physical sheet per view. Split long lists into columns at print size.
     columns=[(rows.size/(first ? 18.0 : 29.0)).ceil,1].max
     count=(rows.size.to_f/columns).ceil
     rows.each_slice(count).with_index do |batch,k|
      width=548.0/columns;x=536+k*width
      out+=tx(x,150,'REF.  /  PIEZA',12,true)
      out+=tx(x+width*0.56,150,'MEDIDAS · mm',11,true) if columns==1
      step=[(bottom-158.0)/batch.size,columns==1 ? 23 : 30].min
      batch.each_with_index do |(ref,name,measures,mat),i|
       yy=158+i*step
       key=done.include?(ref) ? ref : ref+'*'
       out+="<g data-listed='#{esc(ref)}'>"+line([x,yy],[x+width-8,yy],'#e3dfd8')
       font=[12,step*0.72].min
       if columns==1
        out+=tx(x,yy+font+1,key,font,true)+fit_text(x+48,yy+font+1,name,font,width*0.56-52)+tx(x+width*0.56,yy+font+1,measures,font)+fit_text(x+width*0.82,yy+font+1,mat,font,width*0.18-8)
       else
        font=[11,step*0.44].min
        out+=fit_text(x,yy+font,key+'  '+name,font,width-10)+fit_text(x,yy+2*font,measures+'  ·  '+mat,font,width-10)
       end
       out+='</g>'
      end
     end
     out+=tx(537,bottom+14,'* Pieza sin señal visible en esta vista.',11) if listed.any?{|_,ref|!done.include?(ref)}
     if first
      [[:front,'Frente'],[:side,'Costado'],[:plan,'Planta']].each_with_index{|(k,t),i|x=38+i*350;out+=line([x,502],[x+330,502])+tx(x,522,t,15,true)+view(es+legs,k,x,522,337,200)}
     end
     add.call(title,out)
    end
    parts.each_with_index do |part,i|
     poly=part['manual_profile'];next unless poly
     xaxis,yaxis=(%w[X Y Z].each_with_index.reject { |_,j| j==part['manual_axis'] }.map(&:first))
     poly.each_with_index.each_slice(18) do |batch|
      w,h=poly.transpose.map(&:max)
      scale=[480.0/w,415.0/h].min
      points=poly.map { |x,y| [65+x*scale,610-y*scale] }
      body=tx(38,130,refs[i]+' · '+part['name'],18,true)
      body+="<polygon points='#{points.map { |q| q.join(',') }.join(' ')}' fill='#f4ede1' stroke='#624d3d'/>"
      Array(part['pvc_indices']).each { |j| body+=line(points[j],points[(j+1)%points.size],'#007c94',4) }
      body+=tx(38,682,"PVC marcado en azul · #{Workshop.row(r[:name],refs[i],part,p)[13]} m",14,true) if part['pvc_set']
      batch.each_with_index do |((x,y),j),k|
       px,py=points[j];body+=tx(px+3,py-4,"V#{j+1}",12,true)
       body+=tx(655,209+k*24,"V#{j+1}",14,true)+tx(770,209+k*24,n(x),14)+tx(910,209+k*24,n(y),14)
      end
      body+=tx(655,177,'Vértice',14,true)+tx(770,177,xaxis+' (mm)',14,true)+tx(910,177,yaxis+' (mm)',14,true)
      if poly.size>4
       batch.each do |(x,y),j|
        k=(j+1)%poly.size;nx,ny=poly[k];px,py=points[j];qx,qy=points[k]
        if (x-nx).abs<0.001 && x>0.001 && x<w-0.001
         body+=tx((px+qx)/2+6,(py+qy)/2,n((y-ny).abs),13,true)
        elsif (y-ny).abs<0.001 && y>0.001 && y<h-0.001
         body+=tx((px+qx)/2,(py+qy)/2-7,n((x-nx).abs),13,true,'middle')
        end
       end
      end
      body+=tx(38,663,"Exterior #{n(w)} × #{n(h)} mm · espesor #{n(part['size'].min)} mm",16,true)
      body+=tx(38,698,"Medir #{xaxis} desde el borde izquierdo y #{yaxis} desde el inferior de esta vista.",14)
      add.call('PIEZA MANUAL',body)
     end
    end
    AssemblySheet.pages(parts,refs,p).each { |body| add.call('ARMADO INTERIOR',body) }
   end
   sheets=pages.each_with_index.map{|b,i|"<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1120 792' width='1120' height='792'>#{b}#{tx(1081,762,"#{i+1} / #{pages.size}",13,true,'end')}</svg>"}.join
   csv=JSON.generate(Workshop.csv(csvrows)).gsub('<','\\u003c')
   "<!doctype html><html lang='es'><meta charset='utf-8'><title>#{esc(project)} · Planos de taller</title><style>*{box-sizing:border-box}body{margin:0;background:#e9e7e2;font:15px Arial}nav{padding:14px;text-align:center;background:#39332d;color:white}button{padding:8px 15px;margin-right:10px}svg{display:block;width:min(100%,1120px);height:auto;margin:15px auto;background:white}@page{size:A4 landscape;margin:0}@media print{nav{display:none}body{background:white}svg{width:296mm;height:209mm;margin:0 auto;break-after:page}svg:last-of-type{break-after:auto}}</style><nav><button onclick='print()'>Imprimir / guardar PDF</button><button id='csv'>Descargar listado CSV</button>A4 horizontal · sin encabezados</nav>#{sheets}<script>document.querySelector('#csv').onclick=()=>{let a=document.createElement('a');a.href=URL.createObjectURL(new Blob([#{csv}],{type:'text/csv;charset=utf-8'}));a.download='Listado_Marea.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)}</script></html>"
  end
 end
end
