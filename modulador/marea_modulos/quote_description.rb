# encoding: UTF-8
module Marea::Modulos
  module QuoteDescription
    extend self

    def module_data(params, parts)
      {
        'parameters' => params,
        'width' => params.fetch('width').to_f + SideCover.extensions(params).sum,
        'depth' => params.fetch('depth').to_f + (params['cap_enabled'] ? params['cap_overhang'].to_f : 0),
        'edged' => params['bands'] && parts.any? { |part| part['role'] == 'panel' && !Array(part['edges']).empty? },
        'parts' => parts.map { |part| part.slice('tag', 'name', 'role', 'material', 'motion', 'size', 'lift_grip') }
      }
    end

    def entry(item)
      if FurnitureSets.module?(item)
        record = Marea::Modulos.placement_record(item)
        raise "Revisá la escala y orientación de #{item.name} antes de presupuestar." unless record
        params = record.fetch('parameters')
        parts = item.definition.entities.grep(Sketchup::ComponentInstance).filter_map do |child|
          raw = child.get_attribute(DICT, 'part_data')
          next unless raw && !child.get_attribute(DICT, 'manual_nested', false)
          part = JSON.parse(raw)
          if part['role'] == 'panel' && child.material
            part['material'] = child.material.display_name.sub(/\AMarea \| Placa \| /, '')
          end
          part
        end
        parts = Planner.plan(params).fetch('parts') if parts.empty?
        ManualParts.merge!(parts, ManualParts.resolved(item))
        module_data(params, parts)
      elsif item.get_attribute(DICT, 'countertop')
        options = JSON.parse(item.definition.get_attribute(DICT, 'countertop_options', '{}'))
        { 'other' => ['Mesada de conjunto', options['material']].reject { |s| s.to_s.empty? || s == 'Mesada' }.join(' en ') }
      elsif item.get_attribute(DICT, 'shared_run')
        label = { 'both'=>'Gola y zócalo corridos', 'gola'=>'Gola corrida', 'plinth'=>'Zócalo corrido' }
        { 'other' => label.fetch(item.get_attribute(DICT, 'run_mode'), 'Terminación corrida') }
      else
        { 'other' => item.get_attribute(DICT, 'set_piece_name', FurnitureSets.plate_name(item)) }
      end
    end

    def from_selection
      model = Sketchup.active_model
      raise 'Salí de la edición del componente para elegir el trabajo.' if model.active_path
      selected = model.selection.to_a
      eligible = lambda { |e| FurnitureSets.instance?(e) && (FurnitureSets.key(e) || Marea::Modulos.review_item?(e)) }
      items = selected.empty? ? FurnitureSets.all(model).select { |e| eligible.call(e) && !e.hidden? && e.layer.visible? } : selected
      raise 'Seleccioná módulos, conjuntos, mesadas o terminaciones de Marea.' if items.empty? || !items.all?(&eligible)
      items = FurnitureSets.expand(model, items) unless selected.empty?
      ids = items.map(&:persistent_id)
      linked = FurnitureSets.all(model).select do |e|
        next unless e.get_attribute(DICT,'countertop') || e.get_attribute(DICT,'shared_run')
        next if e.hidden? || !e.layer.visible?
        sources = JSON.parse(e.get_attribute(DICT,'source_ids','[]'))
        !sources.empty? && (sources - ids).empty?
      end
      show(description_rows(model,(items + linked).uniq))
    rescue StandardError => e
      UI.messagebox(e.message)
    end

    def description_rows(model,items)
      items.map do |e|
        row = entry(e)
        key = FurnitureSets.key(e)
        row['group'] = FurnitureSets.title(model,key) if key
        row
      end
    end

    def export_to_control
      raw,warnings,items=Marea::Modulos.collect_workshop(explicit: true)
      payload=QuoteBridge.payload(raw,warnings)
      show(description_rows(Sketchup.active_model,items),payload)
    rescue StandardError => e
      UI.messagebox('No se pudo preparar el presupuesto: '+e.message)
    end

    def show(rows, payload=nil)
      @dialog.close if @dialog
      dialog = UI::HtmlDialog.new(dialog_title:(payload ? 'Marea · Exportar a Marea Control' : 'Marea · Descripción del trabajo'), preferences_key:'marea.quote_description', width:680, height:540, resizable:true)
      @dialog = dialog
      dialog.set_file(File.join(__dir__, 'quote_description.html'))
      dialog.add_action_callback('ready') { |_ctx| dialog.execute_script("loadQuote(#{JSON.generate(rows)},#{!!payload})") }
      if payload
        dialog.add_action_callback('export_marea') do |_ctx, description|
          begin
            description=description.to_s.strip
            raise 'Completá la descripción (hasta 20.000 caracteres).' if description.empty? || description.length>20_000
            path=UI.savepanel('Guardar intercambio para Marea Control',nil,'Trabajo_Marea.marea.json')
            if path
              path+='.marea.json' unless path.downcase.end_with?('.json')
              if !File.exist?(path) || UI.messagebox('El archivo ya existe. ¿Reemplazarlo?',MB_YESNO)==IDYES
                File.write(path,JSON.pretty_generate(payload.merge('description'=>description)),mode:'w:UTF-8')
                dialog.execute_script('mareaExported()')
              end
            end
          rescue StandardError => e
            UI.messagebox('No se pudo guardar: '+e.message)
          end
        end
      end
      dialog.set_on_closed { @dialog = nil if @dialog == dialog }
      dialog.show
    end
  end
end
