# encoding: UTF-8
require 'cgi'
require 'json'
require 'digest'
require_relative 'workshop'
require_relative 'side_cover'
require_relative 'module_identity'
module Marea::Modulos
 module Drawings
  def self.h(value);CGI.escapeHTML(value.to_s);end
  def self.n(value);value.to_f.round(1).to_s.sub(/\.0\z/,'');end
  def self.vertices(part)
   w,d,h=part['size']
   if part['manual_profile']
    thin=part.fetch('manual_axis');axes=[0,1,2]-[thin]
    loops=[0,part['size'][thin]].map do |offset|
     part['manual_profile'].map { |a,b| v=[0,0,0];v[thin]=offset;v[axes[0]]=a;v[axes[1]]=b;v }
    end
   elsif part['outline']
    loops=[0,w].map { |x| part['outline'].map { |y,z| [x,y,z] } }
   else
    poly=part.fetch('footprint',[[0,0],[w,0],[w,d],[0,d]])
    loops=[0,h].map { |z| poly.map { |x,y| [x,y,z] } }
   end
   angle=part.fetch('rotation_z',0);c=Math.cos(angle);s=Math.sin(angle);o=part['pos']
   loops.map { |pts| pts.map { |x,y,z| [o[0]+x*c-y*s,o[1]+x*s+y*c,o[2]+z] } }
  end
  def self.line(a,b,klass='edge');stroke=klass=='ghost' ? '#ccc' : %w[band leader].include?(klass) ? '#9a531e' : '#56504a';weight=klass=='band' ? 3 : 0.8;"<line stroke='#{stroke}' stroke-width='#{weight}' fill='none' x1='#{n(a[0])}' y1='#{n(a[1])}' x2='#{n(b[0])}' y2='#{n(b[1])}' class='#{klass}'/>";end
  def self.text(x,y,value,klass='dimtext');size=klass=='reftext' ? 13 : klass=='viewtitle' ? 12 : 10;anchor=klass=='axistext' ? 'start' : 'middle';"<text fill='#49382e' font-family='Arial,sans-serif' font-size='#{size}' text-anchor='#{anchor}' x='#{n(x)}' y='#{n(y)}' class='#{klass}'>#{h(value)}</text>";end
  def self.dimension(x1,y1,x2,y2,value)
   result=line([x1,y1],[x2,y2],'dim')
   [[x1,y1],[x2,y2]].each { |x,y| result+=line([x-3,y-3],[x+3,y+3],'dim') }
   result+text((x1+x2)/2,(y1+y2)/2-5,value)
  end
  def self.view(entries,axes,title,internal=false)
   chosen=internal ? entries.reject { |e| ['Puertas','Puertas corredizas','Frentes de cajones','Fondos'].include?(e[:part]['tag']) } : entries
   chosen=entries if chosen.empty?
   projected=entries.flat_map { |e| vertices(e[:part]).flatten(1).map { |q| [q[axes[0]],q[axes[1]]] } }
   lo=[0,1].map { |i| projected.map { |p| p[i] }.min };hi=[0,1].map { |i| projected.map { |p| p[i] }.max }
   width=hi[0]-lo[0];height=hi[1]-lo[1];scale=[240.0/[width,1].max,180.0/[height,1].max].min
   ox=160-width*scale/2;oy=225
   point=lambda { |q| [ox+(q[axes[0]]-lo[0])*scale,oy-(q[axes[1]]-lo[1])*scale] }
   out="<svg viewBox='0 0 340 285' role='img' aria-label='#{h(title)}'>"+text(170,20,title,'viewtitle')
   chosen.each do |e|
    loops=vertices(e[:part]).map { |loop| loop.map { |q| point.call(q) } }
    loops.each { |loop| loop.each_with_index { |a,i| out+=line(a,loop[(i+1)%loop.length]) } }
    loops[0].zip(loops[1]).each { |a,b| out+=line(a,b) }
   end
   if axes==[0,2]
    chosen.select { |e| ['Puertas','Puertas corredizas','Frentes de cajones'].include?(e[:part]['tag']) }.each do |e|
     v=vertices(e[:part]).flatten(1);center=3.times.map { |i| v.sum { |q| q[i] }/v.length };x,y=point.call(center)
     out+="<rect x='#{n(x-22)}' y='#{n(y-8)}' width='44' height='14' fill='white' stroke='#8d7354'/>"+text(x,y+2,e[:ref].split('-').last)
    end
   end
   out+=dimension(ox,247,ox+width*scale,247,n(width))
   out+=dimension(ox+width*scale+20,oy,ox+width*scale+20,oy-height*scale,n(height))
   out+text(170,275,'Envolvente de placas · mm')+'</svg>'
  end
  def self.reference_view(entries,group)
   points=entries.flat_map { |e| vertices(e[:part]).flatten(1) }
   lo=[0,2].map { |i| points.map { |q| q[i] }.min };hi=[0,2].map { |i| points.map { |q| q[i] }.max }
   scale=[340.0/[hi[0]-lo[0],1].max,300.0/[hi[1]-lo[1],1].max].min
   ox=410-(hi[0]-lo[0])*scale/2;oy=350
   project=lambda { |q| [ox+(q[0]-lo[0])*scale,oy-(q[2]-lo[1])*scale] }
   out="<svg viewBox='0 0 820 410' class='reference-view' role='img' aria-label='Referencias de piezas en frente'>"
   entries.each do |e|
    loops=vertices(e[:part]).map { |loop| loop.map { |q| project.call(q) } }
    loops.each { |loop| loop.each_with_index { |a,i| out+=line(a,loop[(i+1)%loop.length],group.include?(e) ? 'edge' : 'ghost') } }
    loops[0].zip(loops[1]).each { |a,b| out+=line(a,b,group.include?(e) ? 'edge' : 'ghost') }
   end
   group.each_with_index do |e,i|
    v=vertices(e[:part]).flatten(1);center=3.times.map { |k| v.sum { |q| q[k] }/v.length };x,y=project.call(center)
    left=i.even?;ty=65+(i/2)*52;tx=left ? 90 : 730;edge=left ? 175 : 645
    out+=line([x,y],[edge,ty],'leader')+line([edge,ty],[left ? 145 : 675,ty],'leader')
    out+="<circle cx='#{n(x)}' cy='#{n(y)}' r='3' fill='#9a531e'/>"+text(tx,ty+4,e[:ref],'reftext')
   end
   out+text(410,390,'Frente · líneas atenuadas: otras piezas · referencias por emisión')+'</svg>'
  end
  def self.piece_svg(part)
   size=part['size'];thin=part.fetch('thickness_axis') { size.each_with_index.min[1] }
   axes=(0..2).to_a-[thin]
   poly=part['manual_profile'] || part['outline'] || part['footprint'] || [[0,0],[size[axes[0]],0],[size[axes[0]],size[axes[1]]],[0,size[axes[1]]]]
   # Outline YZ / footprint XY; coordenadas locales de mecanizado.
   axes=part['outline'] ? [1,2] : part['footprint'] ? [0,1] : axes
   maxx=poly.map(&:first).max;maxy=poly.map(&:last).max
   scale=[270.0/[maxx,1].max,130.0/[maxy,1].max].min
   ox=35;oy=165
   points=poly.map { |x,y| "#{n(ox+x*scale)},#{n(oy-y*scale)}" }.join(' ')
   out="<svg viewBox='0 0 360 220' role='img' aria-label='Contorno de pieza'><polygon points='#{points}' class='board' fill='#f7f4ec' stroke='#50483e' stroke-width='1'/>"
   Array(part['pvc_indices']).each do |i|
    a,b=poly[i],poly[(i+1)%poly.size]
    out+=line([ox+a[0]*scale,oy-a[1]*scale],[ox+b[0]*scale,oy-b[1]*scale],'band')
   end
   out+=dimension(ox,190,ox+maxx*scale,190,n(maxx))
   out+=dimension(ox+maxx*scale+22,oy,ox+maxx*scale+22,oy-maxy*scale,n(maxy))
   part.fetch('edges',[]).each do |edge|
    next if part['manual_profile']||part['outline']||part['footprint']
    axis=%w[x y z].index(edge[0]);next unless axes.include?(axis)
    if axis==axes[0]
     x=ox+(edge.end_with?('+') ? maxx*scale : 0);out+=line([x,oy],[x,oy-maxy*scale],'band')
    else
     y=oy-(edge.end_with?('+') ? maxy*scale : 0);out+=line([ox,y],[ox+maxx*scale,y],'band')
    end
   end
   out+=text(35,212,"Origen inferior izquierdo · ejes #{%w[X Y Z][axes[0]]}/#{%w[X Y Z][axes[1]]}",'axistext')
   out+'</svg>'
  end
  def self.html(records,project,date=Time.now.strftime('%d/%m/%Y %H:%M'))
   pages=[];rows=[]
   size_label=lambda { |p| [p['width'].to_f+SideCover.extensions(p).sum,p['height'],p['depth']].map { |v| n(v) }.join(' × ') }
   index=records.first(6).map { |r| "<tr><td>#{h(r[:code])}</td><td>#{h(r[:name])}</td><td>#{size_label.call(r[:data]['parameters'])}</td></tr>" }.join
   pages<<"<h1>MAREA · Planos de módulos</h1><h2>#{h(project)}</h2><p>Emitido #{h(date)} · Todas las medidas en mm</p><table><thead><tr><th>Módulo</th><th>Nombre</th><th>Ancho × alto × profundidad</th></tr></thead><tbody>#{index}</tbody></table><div class='notice'><b>Lectura del documento</b><p>P = placa, H = herraje. Las referencias del plano y del listado pertenecen a esta emisión. Las fichas de piezas muestran contorno y medidas nominales; no descuentan canto ni margen de corte.</p><p>Vistas ortogonales esquemáticas, sin escala fija. No medir sobre el papel. Las fichas incluyen posición X/Y/Z desde el origen del módulo y orientación. Frentes cerrados; sin recorridos de apertura.</p><p>Este documento representa los módulos seleccionados. Mesadas, golas y zócalos compartidos se documentan/exportan por separado. No es un archivo CNC ni un plano de perforaciones de herrajes.</p><p>Regenerar los planos después de cualquier cambio. Verificar veta, anclajes, tolerancias y mecanizados antes de fabricar.</p></div>"
   records.drop(6).each_slice(12) do |group|
    body=group.map { |r| "<tr><td>#{h(r[:code])}</td><td>#{h(r[:name])}</td><td>#{size_label.call(r[:data]['parameters'])}</td></tr>" }.join
    pages<<"<h2>Índice de módulos · continuación</h2><table><thead><tr><th>Módulo</th><th>Nombre</th><th>Ancho × alto × profundidad</th></tr></thead><tbody>#{body}</tbody></table>"
   end
   records.each do |r|
    data=r[:data];p=data['parameters'];parts=Production.assembly_parts(data);refs=ModuleIdentity.references(parts,r[:code])
    entries=parts.each_with_index.filter_map { |part,i| {part:part,ref:refs[i]} if part['role']=='panel' }
    parts.each_with_index { |part,i| rows<<Workshop.row([r[:code],r[:name]].uniq.join(" · "),refs[i],part,p) }
    stamp=Digest::SHA256.hexdigest(JSON.generate(p))[0,10]
    heading="<h2>#{h(r[:code])} · #{h(r[:name])}</h2><p>#{size_label.call(p)} mm · Ancho terminado × alto × profundidad · Casco #{n(p['width'])} mm · Configuración #{stamp}</p>"
    views=view(entries,[0,2],'Frente')+view(entries,[0,1],'Planta · frente abajo')+view(entries,[1,2],'Lateral · frente izquierda')
    warns=data.fetch('manufacturing',[]).map { |w| "<li>#{h(w['message'])}</li>" }.join
    pages<<heading+"<div class='views'>#{views}</div><h3>Referencia de frentes</h3>"+front_map(entries)+"<p class='small'>Los interiores, fondos y piezas estrechas se identifican individualmente en las fichas siguientes. Las líneas de estas vistas incluyen piezas ocultas.</p>"
    data.fetch('manufacturing',[]).each_slice(8) do |group|
     pages<<heading+"<h3>Avisos de fabricación</h3><ul>"+group.map { |w| "<li>#{h(w['message'])}</li>" }.join+'</ul>'
    end
    entries.each_slice(12) do |group|
     pages<<heading+"<h3>Ubicación de referencias · #{h(group.first[:ref])} a #{h(group.last[:ref])}</h3>"+reference_view(entries,group)+"<p class='small'>Se señalan centros proyectados; algunas piezas coinciden en frente. Usá la posición X/Y/Z y las fichas para distinguir su profundidad.</p>"
    end
    entries.each_slice(4) do |group|
     cards=group.map do |e|
      part=e[:part];ref=e[:ref];copy=part.merge('edges'=>p['bands'] ? part.fetch('edges',[]) : [])
      contour=part['manual_profile']||part['outline']||part['footprint']
      # Dibujar ficha con referencia y cotas; todos los vértices de calados en tabla aparte.
      "<article><h3>#{h(ref)} · #{h(part['name'])}</h3><p>#{h(part['material'])} · Espesor #{n(part['thickness_axis'] ? part['size'][part['thickness_axis']] : part['size'].min)} mm · Cantidad 1</p>#{piece_svg(copy)}<p class='small'>Posición X/Y/Z: #{part['pos'].map { |v| n(v) }.join(' / ')} mm · Giro Z: #{n(part.fetch('rotation_z',0)*180/Math::PI)}°<br>Cantos: #{h(Workshop.row(r[:name],ref,part,p)[12])} · #{n(p['edge_thickness'])} mm#{contour ? ' · Ver coordenadas de contorno' : ''}</p></article>"
     end.join
     pages<<"<h2>#{h(r[:code])} · Fichas de piezas</h2><p>Referencias comunes al listado · Canto resaltado en trazo grueso · Sin descuento de canto</p><div class='cards'>#{cards}</div>"
    end
    entries.select { |e| e[:part]['manual_profile']||e[:part]['outline']||e[:part]['footprint'] }.each do |e|
     part=e[:part];poly=part['manual_profile']||part['outline']||part['footprint'];axes=part['manual_profile'] ? (%w[X Y Z].each_with_index.reject { |_,i| i==part['manual_axis'] }.map(&:first).join(' / ')) : (part['outline'] ? 'Y / Z' : 'X / Y')
     poly.each_with_index.each_slice(14) do |vertex_group|
     vertices=vertex_group.map { |xy,i| "<tr><td>V#{i+1}</td><td>#{n(xy[0])}</td><td>#{n(xy[1])}</td></tr>" }.join
     pages<<"<h2>#{h(e[:ref])} · Contorno de mecanizado</h2><p>#{h(part['name'])} · Ejes locales #{axes}, en mm. Unir vértices en orden y cerrar al primero. Origen local antes de giro y traslación del módulo.</p><div class='contour'>#{piece_svg(part)}<table><thead><tr><th>Vértice</th><th>#{axes[0]}</th><th>#{axes[-1]}</th></tr></thead><tbody>#{vertices}</tbody></table></div><p>#{h(part['machining_note'])}</p><p>El contorno nominal no incluye compensación de herramienta, radios ni tolerancias.</p>"
     end
    end
    board_rows=rows.select { |row| row[0]==[r[:code],r[:name]].uniq.join(" · ") && row[8].is_a?(Numeric) }
    board_rows.each_slice(10) do |group|
     body=group.map { |v| '<tr>'+[v[1],v[2],v[4],"#{n(v[6])} × #{n(v[7])} × #{n(v[8])}",v[12],v[5]].map { |x| "<td>#{h(x)}</td>" }.join+'</tr>' }.join
     pages<<"<h2>#{h(r[:code])} · Listado de placas</h2><p>Dimensiones nominales ordenadas por tamaño, sin definir veta. Referencias iguales a las fichas.</p><table><thead><tr><th>Referencia</th><th>Pieza</th><th>Material</th><th>L × A × E mm</th><th>Cantos</th><th>Cant.</th></tr></thead><tbody>#{body}</tbody></table>"
    end
   end
   Workshop.hardware_rows(rows).each_slice(10) do |group|
    body=group.map { |v| '<tr>'+[v[2],v[5],v[16],v[15]].map { |x| "<td>#{h(x)}</td>" }.join+'</tr>' }.join
    pages<<"<h2>Herrajes y tornillería · total seleccionado</h2><table><thead><tr><th>Descripción</th><th>Cantidad</th><th>Unidad</th><th>Observaciones</th></tr></thead><tbody>#{body}</tbody></table><p>Accesorios esquemáticos. Verificar referencia comercial, fuerza de pistones y cantidades de fijación.</p>"
   end
   content=pages.each_with_index.map { |body,i| "<section class='sheet'>#{body}<footer>#{h(project)} · #{h(date)} · Marea 0.46.0 <span>Hoja #{i+1} / #{pages.length}</span></footer></section>" }.join
   csv=JSON.generate(Workshop.csv(rows)).gsub('<','\\u003c').gsub('>','\\u003e').gsub('&','\\u0026')
   "<!doctype html><html lang='es'><meta charset='utf-8'><title>#{h(project)} · Planos Marea</title><style>#{css}</style><nav><button onclick='window.print()'>Imprimir / guardar PDF</button><button id='csv'>Descargar listado CSV</button><span>A4 horizontal · escala de impresión 100 % · desactivar encabezados del navegador</span></nav>#{content}<script>document.getElementById('csv').onclick=()=>{const u=URL.createObjectURL(new Blob([#{csv}],{type:'text/csv;charset=utf-8'}));const a=document.createElement('a');a.href=u;a.download='Listado_planos_Marea.csv';a.click();setTimeout(()=>URL.revokeObjectURL(u),1000)};</script></html>"
  end
  def self.front_map(entries)
   fronts=entries.select { |e| ['Puertas','Puertas corredizas','Frentes de cajones'].include?(e[:part]['tag']) }
   return '<p>Sin frentes: ver fichas de piezas y posiciones.</p>' if fronts.empty?
   '<p>'+fronts.map { |e| "<b>#{h(e[:ref])}</b>: #{h(e[:part]['name'])} (X #{n(e[:part]['pos'][0])}, Z #{n(e[:part]['pos'][2])})" }.join(' · ')+'</p>'
  end
  def self.css
   <<~CSS
   *{box-sizing:border-box}body{margin:0;background:#e7e4df;color:#282521;font:12px Arial,sans-serif}nav{padding:16px;position:sticky;top:0;background:#49382e;color:white;z-index:2}button{padding:9px;margin-right:10px}.sheet{position:relative;background:white;width:277mm;min-height:190mm;margin:18px auto;padding:12mm 10mm 16mm;break-after:page}h1{font-size:27px}h2{font-size:20px;margin:0 0 8px}h3{font-size:13px;margin:0 0 5px}p{overflow-wrap:anywhere;line-height:1.4;margin:6px 0}table{overflow-wrap:anywhere;width:100%;border-collapse:collapse;margin-top:10px}th,td{border:1px solid #bbb;padding:7px;text-align:left}th{background:#eee9e1}footer{position:absolute;bottom:6mm;left:10mm;right:10mm;border-top:1px solid #777;padding-top:5px;font-size:10px}footer span{float:right}.notice{margin-top:22px;border-left:4px solid #a98d6a;padding:12px;background:#faf7f1}.views{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}.views svg{width:100%;height:240px}.cards{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:12px}.cards article{border:1px solid #c5bbaa;padding:9px;break-inside:avoid}.cards svg{width:100%;height:165px}.small{font-size:10px}.reference-view{width:100%;height:425px}.reftext{font:bold 13px Arial;text-anchor:middle}.leader{stroke:#9a531e;stroke-width:1;fill:none}.ghost{stroke:#ccc;stroke-width:.6;fill:none}.edge{stroke:#56504a;stroke-width:.7;fill:none}.dim{stroke:#685a4a;stroke-width:.7}.board{fill:#f7f4ec;stroke:#50483e;stroke-width:1}.band{stroke:#9a531e;stroke-width:3}.dimtext{font:10px Arial;fill:#49382e;text-anchor:middle}.viewtitle{font:bold 12px Arial;text-anchor:middle}.axistext{font:9px Arial;text-anchor:start}.contour{display:grid;grid-template-columns:1fr 1fr;gap:30px}.contour svg{width:100%}tr{break-inside:avoid}@media print{@page{size:A4 landscape;margin:10mm}nav{display:none}body{background:white}.sheet{width:100%;min-height:185mm;margin:0;padding:5mm 5mm 15mm;break-after:page}.sheet:last-child{break-after:auto}footer{left:5mm;right:5mm}thead{display:table-header-group}}
   CSS
  end
 end
end
