# encoding: UTF-8
module Marea::Modulos
 def self.open_catalog(parent=nil)
  model=Sketchup.active_model
  raise 'Salí de la edición de componentes.' if model.active_path
  @catalog.close if @catalog
  dialog=UI::HtmlDialog.new(dialog_title:'Marea · Catálogo de muebles',preferences_key:'marea.catalog.034',width:850,height:650,resizable:true,scrollable:true)
  @catalog=dialog
  built=JSON.parse(File.read(File.join(__dir__,'catalog_bases.json'),encoding:'UTF-8'))
  saved=Templates.new.read
  configs=[]
  sections=[['Mis muebles guardados',saved],['Muebles predeterminados',built]].map do |title,items|
   cards=items.map do |entry|
    name=entry.fetch('name');q=Planner::DEFAULTS.merge(entry.fetch('parameters'));q['name']=name[0,50]
    begin
     data=Manufacturing.ensure_valid!(Planner.plan(q));parts=data['parts'].select{|u|u['role']=='panel' || u['tag']=='Patas'}.map.with_index{|u,i|[u,i.to_s]}
     picture=StudioSheets.view(parts,:iso,0,0,340,205)
     id=configs.size;configs<<q
     tags=data['parts'].group_by{|u|u['tag']}
     detail=[['Puertas','puerta'],['Puertas corredizas','hoja corrediza'],['Frentes de cajones','cajón'],['Estantes','estante']].filter_map{|tag,label| count=tags.fetch(tag,[]).size; "#{count} #{count==1 ? label : {'puerta'=>'puertas','hoja corrediza'=>'hojas corredizas','cajón'=>'cajones','estante'=>'estantes'}[label]}" if count>0}.join(' · ')
     desc=[detail,"#{q['width']} × #{q['height']} × #{q['depth']} mm"].reject(&:empty?).join(' / ')
     "<article><svg viewBox='0 0 340 205'>#{picture}</svg><b>#{Drawings.h(name)}</b><p>#{Drawings.h(desc)}</p><button onclick='sketchup.place(#{id})'>Colocar en el modelo</button></article>"
    rescue StandardError=>e
     "<article><b>#{Drawings.h(name)}</b><p>No disponible: #{Drawings.h(e.message)}</p></article>"
    end
   end.join
   "<h2>#{title}</h2>"+(items.empty? ? '<p>Todavía no guardaste muebles. Podés hacerlo desde Tipo de mueble.</p>' : "<main>#{cards}</main>")
  end.join
  dialog.set_html("<!doctype html><meta charset='utf-8'><style>body{background:#faf8f4;color:#362e28;font:15px Arial;margin:24px}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(205px,1fr));gap:14px}article{background:white;border:1px solid #ddd4c7;padding:14px;border-radius:8px}svg{width:100%;background:#f3f0e9}b{display:block;margin-top:10px}button{background:#594534;color:white;border:none;padding:9px 13px;cursor:pointer}p{color:#685a4e;font-size:13px}</style><h1>Catálogo de muebles</h1><p>Elegí un diseño, hacé clic para ubicarlo y luego usá Editar módulo si necesitás ajustarlo.</p>#{sections}")
  dialog.add_action_callback('place') do |_ctx,id|
   begin
    q=configs.fetch(Integer(id))
    raise 'Volvé al modelo original.' unless model==Sketchup.active_model
    if start_reference(q,nil,model);dialog.close;parent.close if parent;end
   rescue StandardError=>e;UI.messagebox(e.message);end
  end
  dialog.set_on_closed{@catalog=nil if @catalog==dialog};dialog.show
 rescue StandardError=>e;UI.messagebox(e.message);end
end
