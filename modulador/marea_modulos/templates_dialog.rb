# encoding: UTF-8
require_relative 'templates'
module Marea
  module Modulos
    def self.template_list(dialog,store,message='',selected=nil)
      dialog.execute_script("MareaTemplates.receive(#{JSON.generate({'items'=>store.list,'message'=>message,'selected'=>selected})})")
    rescue StandardError => e
      dialog.execute_script("MareaTemplates.receive(#{JSON.generate({'error'=>e.message})})")
    end
    def self.bind_templates(dialog,edit)
      store=Templates.new
      dialog.add_action_callback('templates_action') do |_ctx,json|
        begin
          request=JSON.parse(json);id=request['id'];label=request['name'];message='';selected=id
          case request['action']
          when 'list'
          when 'save'
            item=store.add(label,request['parameters']);selected=item['id'];message='Plantilla guardada. Podés reutilizarla desde esta lista.'
          when 'update'
            old=store.get(id)
            if UI.messagebox("¿Reemplazar la plantilla «#{old['name']}» por la configuración del formulario?",MB_YESNO)==IDYES
              item=store.update(id,label,request['parameters']);selected=item['id'];message='Plantilla actualizada.'
            else
              message='Actualización cancelada.'
            end
          when 'load'
            item=store.get(id)
            # No toca la geometría: solo completa el formulario.
            payload={'parameters'=>item['parameters'],'edit'=>edit,'name'=>item['name']}
            dialog.execute_script("MareaTemplates.loaded(#{JSON.generate(payload)})")
            message=edit ? 'Configuración cargada. Actualizar módulo la aplicará al módulo seleccionado.' : 'Configuración cargada. Cambiá las medidas y pulsá Crear módulo.'
          when 'copy'
            item=store.copy(id,label);selected=item['id'];message='Copia guardada. Cargala para modificarla.'
          when 'delete'
            item=store.get(id)
            if UI.messagebox("¿Eliminar la plantilla «#{item['name']}» de la colección? Los muebles del modelo no se modifican.",MB_YESNO)==IDYES
              store.remove(id);selected='';message='Plantilla eliminada.'
            else
              message='Eliminación cancelada.'
            end
          when 'export'
            path=UI.savepanel('Exportar todas las plantillas Marea',nil,'Plantillas_Marea.json')
            if path
              path+='.json' unless File.extname(path).downcase=='.json'
              if !File.exist?(path) || UI.messagebox('El archivo ya existe. ¿Reemplazar este respaldo?',MB_YESNO)==IDYES
                count=store.export_file(path);message="Respaldo exportado: #{count} plantillas."
              else
                message='Exportación cancelada.'
              end
            else
              message='Exportación cancelada.'
            end
          when 'import'
            path=UI.openpanel('Importar plantillas Marea',nil,'JSON (*.json)|*.json||')
            message=path ? "Se importaron #{store.import_file(path)} plantillas. Los nombres repetidos se guardan como copias." : 'Importación cancelada.'
          else
            raise 'Acción de plantillas desconocida.'
          end
          template_list(dialog,store,message,selected)
        rescue StandardError => e
          dialog.execute_script("MareaTemplates.receive(#{JSON.generate({'error'=>e.message})})")
        end
      end
      store
    end
  end
end
