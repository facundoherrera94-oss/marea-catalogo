# encoding: UTF-8
module Marea::Modulos
 module AssemblySheet
  extend self

  def shelf?(part)
   ['Estantes','Bauleras','Separadores de espacios'].include?(part['tag']) || part['name'].match?(/Separador sobre cajonera|División horizontal/)
  end

  def measurements(parts,params)
   divisions=parts.select { |q| q['tag']=='Apoyos de estantes' || q['name'].match?(/\ADivisión (?:vertical )?\d+\z/) }
   shelves=parts.select { |q| shelf?(q) }
   planes=shelves+parts.select { |q| q['name'].match?(/\A(?:Piso|Techo|Base inferior)\z/) }
   rows=[]
   shelves.each do |q|
    x=q['pos'][0]+q['size'][0]/2.0
    z=q['pos'][2]
    above=z+q['size'][2]
    levels=planes.select { |a| a['pos'][0]<x && a['pos'][0]+a['size'][0]>x }
    below=levels.select { |a| a['pos'][2]<z }.max_by { |a| a['pos'][2] }
    base=below ? below['pos'][2]+below['size'][2] : 0
    caption=q['name'].include?('sobre cajonera') ? 'Altura hasta el separador' : 'Luz debajo'
    rows<<['shelf',q,caption,z-base,x,base,z] if z>base
    top=levels.select { |a| a['pos'][2]>=above }.min_by { |a| a['pos'][2] }
    if !top || !shelf?(top)
     ceiling=top ? top['pos'][2] : params['height'].to_f
     rows<<['shelf',q,'Luz arriba',ceiling-above,x,above,ceiling] if ceiling>above
    end
   end
   divisions.each { |q| x=q['pos'][0]; rows<<['division',q,'Cara izq. desde lateral exterior',x,q['pos'][2],0,x] }
   parts.select { |q| q['tag']=='Barrales' }.each do |q|
    z=q['pos'][2]+q['size'][2]/2.0
    rows<<['rod',q,'Eje desde base del módulo',z,q['pos'][0]+q['size'][0]*0.7,0,z]
   end
   rows
  end

  def pages(parts,refs,params)
   return [] unless params.fetch('corner_type','none')=='none'
   rows=measurements(parts,params)
   return [] if rows.empty?
   code=parts.zip(refs.map { |ref| ref.split('-').last }).to_h
   width,height=%w[width height].map { |k| params.fetch(k).to_f }
   scale=[540.0/width,470.0/height].min
   left=50+(540-width*scale)/2
   point=lambda { |x,z| [left+x*scale,665-z*scale] }
   diagram=''
   faces=[]
   parts.each do |q|
    next unless shelf?(q) || (%w[Estructura Barrales]+['Apoyos de estantes']).include?(q['tag']) || q['tag']=='Frentes de cajones' || q['name'].start_with?('División vertical')
    next if q['name'].match?(/Fondo/)
    x,_,z=q['pos'];w,_,h=q['size'];px,py=point.call(x,z+h)
    faces<<[code[q],[[px,py],[px+w*scale,py],[px+w*scale,py+h*scale],[px,py+h*scale]]]
    diagram+="<rect data-target='#{code[q]}' data-name='#{StudioSheets.esc(q['drawing_definition'] || q['name'])}' x='#{px}' y='#{py}' width='#{w*scale}' height='#{h*scale}' fill='#{q['tag']=='Barrales' ? '#8c9998' : '#e8dfd1'}' stroke='#594f43' stroke-width='1'/>"
   end
   rows.each_slice(19).map do |batch|
    content=StudioSheets.tx(38,132,'Frente interior · cotas en mm',19,true)+diagram
    content+=StudioSheets.tx(615,150,'COTA     PIEZA      REFERENCIA DE MEDICIÓN',14,true)
    batch.each_with_index do |(kind,q,title,value,constant,a,b),i|
     horizontal=kind=='division'
     start,finish=horizontal ? [point.call(a,constant),point.call(b,constant)] : [point.call(constant,a),point.call(constant,b)]
     # Separate coincident baselines; dotted witnesses retain the true endpoints.
     offset=horizontal ? 15+(i%3)*11 : (kind=='rod' ? 28+(i%3)*16 : 0)
     u,v=[start,finish].map { |x,y| horizontal ? [x,y+offset] : [x+offset,y] }
     color={'division'=>'#805830','shelf'=>'#385f68','rod'=>'#5c507b'}.fetch(kind)
     ref=code[q].split('-').last
     yy=179+27*i
     content+="<g data-dim='#{kind}'>"+StudioSheets.line(start,u,color)+StudioSheets.line(finish,v,color)+StudioSheets.line(u,v,color)
     [u,v].each { |x,y| content+=StudioSheets.line([x-3,y+3],[x+3,y-3],color) }
     cx=(u[0]+v[0])/2;cy=(u[1]+v[1])/2
     content+=StudioSheets.tx(cx+4,cy-3,StudioSheets.n(value),12,true,'start',color).sub('<text ',"<text paint-order='stroke' stroke='white' stroke-width='3' ")
     content+=StudioSheets.tx(615,yy,StudioSheets.n(value),15,true,'start',color)+StudioSheets.tx(686,yy,ref,13,true)+StudioSheets.tx(748,yy,title,14)+'</g>'
    end
    marks,_=SheetMarkers.mark(faces,28,158,574,535,batch.map { |row| code[row[1]] }.uniq)
    content+marks+StudioSheets.tx(38,715,'Alturas desde la base exterior. Divisiones desde el borde exterior izquierdo. Luces entre caras.',13)
   end
  end
 end
end
