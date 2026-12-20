# encoding: UTF-8
module Marea::Modulos
  module QuoteBridge
    FORMAT='marea.sketchup.quote.v1'.freeze
    def self.payload(rows,warnings)
      boards={}
      edges={}
      rows.select { |row| row[8].is_a?(Numeric) }.each do |r|
        key=[r[4].to_s,r[8]]
        board=boards[key] ||= {'kind'=>'board','label'=>key[0],'thicknessMm'=>key[1],'pieces'=>0,'areaM2'=>0.0}
        board['pieces']+=r[5]
        board['areaM2']+=r[6]*r[7]*r[5]/1_000_000.0
        next unless r[13]>0
        # Do not infer edge color or supplier SKU. Material shown only as a reference.
        key=[key[0],r[14]]
        edge=edges[key] ||= {'kind'=>'edge','label'=>key[0],'thicknessMm'=>key[1],'quantity'=>0.0,'unit'=>'m'}
        edge['quantity']+=r[13]*r[5]
      end
      boards.each_value { |b| b['areaM2']=b['areaM2'].round(4) }
      edges.each_value { |e| e['quantity']=e['quantity'].round(4) }
      hardware=Workshop.hardware_rows(rows).map do |r|
        {'kind'=>'hardware','label'=>r[2].to_s,'quantity'=>r[5], 'unit'=>r[16].to_s, 'note'=>r[15].to_s}
      end
      lines=boards.values+edges.values+hardware
      raise 'El trabajo supera las 500 líneas agrupadas. Exportá en partes.' if lines.length>500
      {
        'format'=>FORMAT,
        'title'=>(boards.empty? || rows.map { |r| r[0] }.uniq.length!=1 ? 'Trabajo desde SketchUp' : rows[0][0].to_s[0,200]),
        'lines'=>lines,
        'warnings'=>warnings.map { |w| w.to_s[0,500] }.uniq.first(100)
      }
    end
  end
end
