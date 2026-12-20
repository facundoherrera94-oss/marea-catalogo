# encoding: UTF-8
require_relative 'board_length'
require 'cgi'
require 'json'
require 'csv'
module Marea::Modulos
  module Workshop
    HEADERS=['Módulo','Referencia','Pieza','Grupo','Material','Cantidad','Largo nominal mm','Ancho nominal mm','Espesor mm','X mm','Y mm','Z mm','Cantos (ejes módulo)','Canto total m','Espesor canto mm','Observaciones','Unidad'].freeze
    def self.row(label,reference,part,p)
      BoardLength.check!(part)
      size=part['size'].map { |v| Float(v) };thin=part.fetch('thickness_axis') { size.each_with_index.min[1] }
      raise 'Medidas de pieza inválidas.' unless size.length==3 && size.all? { |v| v.finite? && v>0 }
      board=part['role']=='panel';dimensions=size.each_with_index.reject { |_,i| i==thin }.map(&:first).sort.reverse
      edges=board && p.fetch('bands',true) ? part.fetch('edges',[]) : []
      metres=edges.sum do |edge|
        axis=%w[x y z].index(edge[0]);raise 'Código de canto inválido.' unless axis && axis!=thin
        size[(0..2).to_a.reject { |i| [thin,axis].include?(i) }.first]/1000.0
      end
      if part['manual_profile'] && part['pvc_set']
        poly=part['manual_profile']
        indices=Array(part['pvc_indices'])
        edges=indices.map { |i| "V#{i+1}–V#{(i+1)%poly.size+1}" }
        metres=indices.sum do |i|
          a,b=poly[i],poly[(i+1)%poly.size]
          Math.hypot(a[0]-b[0],a[1]-b[1])/1000.0
        end
      end
      note=part.fetch('machining_note','').dup
      note+=' Placa con contorno: largo/ancho son la envolvente rectangular, no el corte final.' if part['footprint']
      note+=' CALADO: medida rectangular de corte; mecanizar después.' if part['outline']
      [label,reference,part['name'],part['tag'],part['material'],1,board ? dimensions[0] : '',board ? dimensions[1] : '',board ? size[thin] : '',*size,edges.join(' '),metres.round(4),board ? p['edge_thickness'] : '',note.strip,part.fetch('purchase_unit','unidad')]
    end
    def self.hardware_rows(rows)
      groups={}
      rows.reject { |r| r[8].is_a?(Numeric) }.each do |row|
        name=row[2].to_s.sub(/ · esquemátic[oa]\z/,'')
        piston=name.include?('Pistón ')
        name=name.sub(/\A.*? · (?=Pistón )/,'').sub(/ \d+\z/,'') if piston
        name=name.sub(/ (horizontal|vertical)\z/,'') if name.start_with?('Manija ')
        # Los números de tramo son identificación, no modelos comerciales.
        name=name.sub(/\AGola corrida \d+ · /,'Gola corrida · ')
        slide=name.start_with?('Corredera ')
        hand=slide && name[/ ([ID])\z/,1]
        name=name.sub(/ [ID]\z/,'') if hand
        dimensions=piston ? [] : row[9..11].sort
        key=[name,row[3],dimensions]
        entry=groups[key] ||= {'row'=>row.dup,'items'=>[],'modules'=>{},'slide'=>!!hand,'name'=>name,'piston'=>piston}
        entry['items']<<row
        if hand
          counts=entry['modules'][row[0]] ||= {'I'=>0,'D'=>0}
          counts[hand]+=row[5]
        end
      end
      result=[]
      groups.each_value do |g|
        row=g['row'];row[0]='TOTAL';row[1]='';row[2]=g['name'];row[4]=g['name'];row[9..11]=['','',''] if g['piston']
        row[15]=g['piston'] ? 'Tipo y marca agrupados; fuerza nominal no especificada en el modelo.' : ''
        if g['slide']
          pairs=g['modules'].values.sum { |c| [c['I'],c['D']].min }
          if pairs>0
            copy=row.dup;copy[5]=pairs;copy[16]='par';copy[15]='Cada par contiene una izquierda y una derecha.';result<<copy
          end
          %w[I D].each do |hand|
            other=hand=='I' ? 'D' : 'I';extra=g['modules'].values.sum { |c| [c[hand]-c[other],0].max }
            next if extra==0
            copy=row.dup;copy[2]+=" · suelta #{hand}";copy[5]=extra;copy[16]='unidad';copy[15]='Falta su pareja en el mismo módulo. Revisar antes de comprar.';result<<copy
          end
        else
          row[5]=g['items'].sum { |r| r[5] };row[16]=g['row'][16] || 'unidad';result<<row
        end
      end
      result.sort_by { |row| row[2] }
    end
    def self.purchase_rows(rows)
      rows.select { |r| r[8].is_a?(Numeric) }+hardware_rows(rows)
    end
    def self.safe_csv(value)
      value=value.to_s
      value.match?(/\A\s*[=+@-]/) ? "'"+value : value
    end
    def self.csv(rows)
      "\uFEFF"+CSV.generate(col_sep:';',row_sep:"\r\n") do |csv|
        csv<<HEADERS
        purchase_rows(rows).each { |row| csv<<row.map { |v| v.is_a?(Numeric) ? v.to_s.tr('.',',') : safe_csv(v) } }
      end
    end
    def self.html(rows,warnings=[])
      h=lambda { |v| CGI.escapeHTML(v.to_s) }
      summaries=rows.select { |r| r[8].is_a?(Numeric) }.group_by { |r| [r[4],r[8]] }.sort_by { |key,_| [key[0].to_s,key[1]] }
      summary=summaries.map do |(material,thickness),group|
        area=group.sum { |r| r[6]*r[7]/1_000_000.0 };edges=group.sum { |r| r[13] }
        "<tr><td>#{h.call(material)}</td><td>#{thickness}</td><td>#{group.length}</td><td>#{area.round(3)}</td><td>#{edges.round(3)}</td></tr>"
      end.join
      hardware=hardware_rows(rows)
      hardware_body=hardware.map { |r| '<tr>'+[r[2],r[5],r[16],r[15]].map { |v| '<td>'+h.call(v)+'</td>' }.join+'</tr>' }.join
      body=rows.select { |r| r[8].is_a?(Numeric) }.sort_by { |r| [r[4].to_s,r[8].to_f,r[0].to_s,r[1].to_s] }.map { |row| '<tr>'+row.map { |v| "<td>#{h.call(v.is_a?(Float) ? v.round(3) : v)}</td>" }.join+'</tr>' }.join
      # El CSV está embebido como JSON escapado, sin interpretar nombres como HTML/código.
      csv_json=JSON.generate(csv(rows)).gsub('<','\\u003c').gsub('>','\\u003e').gsub('&','\\u0026')
      <<~HTML
        <!doctype html><html lang="es"><meta charset="utf-8"><title>Marea · Despiece para taller</title>
        <style>body{font:14px Arial,sans-serif;color:#302b26;margin:28px}h1{color:#654c36}table{border-collapse:collapse;width:100%;margin:16px 0}td,th{border:1px solid #cbbfae;padding:7px;text-align:left}th{background:#eee6db}small,p{line-height:1.5}.wide{overflow:auto}.wide table{font-size:11px}button{padding:10px 16px;margin-right:8px}li{margin:8px 0}@media print{@page{size:A3 landscape;margin:10mm}button{display:none}body{margin:0}thead{display:table-header-group}tr{break-inside:avoid}.wide{overflow:visible}}</style>
        <h1>MAREA · Despiece para taller</h1><p>#{Time.now.strftime('%d/%m/%Y %H:%M')} · Marea Módulos 0.51.1 · #{rows.length} piezas / accesorios.</p>
        <button onclick="window.print()">Imprimir / guardar PDF</button><button id="csv">Descargar CSV para planilla</button>
        <p><b>Medidas nominales en mm.</b> Largo y ancho ordenados por tamaño, sin definir sentido de veta. Sin descuento de canto ni margen de corte. Cantos en ejes del módulo: X izquierda/derecha; Y frente/fondo; Z abajo/arriba. Metros de canto sobre medidas nominales, sin merma. Los calados requieren mecanizado posterior. La superficie no equivale a cantidad de placas: requiere optimización de corte.</p>
        #{warnings.empty? ? '' : '<h2>Observaciones</h2><ul>'+warnings.uniq.map { |w| '<li>'+h.call(w)+'</li>' }.join+'</ul>'}
        <h2>Placas por material y espesor</h2><table><thead><tr><th>Material</th><th>Espesor mm</th><th>Piezas</th><th>Superficie m²</th><th>Canto m</th></tr></thead><tbody>#{summary}</tbody></table>
        <h2>Herrajes agrupados para compra</h2><table><thead><tr><th>Herraje / especificación</th><th>Cantidad total</th><th>Unidad</th><th>Observaciones</th></tr></thead><tbody>#{hardware_body}</tbody></table>
        <h2>Despiece de placas</h2><div class="wide"><table><thead><tr>#{HEADERS.map { |v| '<th>'+h.call(v)+'</th>' }.join}</tr></thead><tbody>#{body}</tbody></table></div>
        <script>document.getElementById('csv').onclick=()=>{const url=URL.createObjectURL(new Blob([#{csv_json}],{type:'text/csv;charset=utf-8'}));const a=document.createElement('a');a.href=url;a.download='Despiece_Marea.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)};</script></html>
      HTML
    end
  end
end
