# Ejecutar después de cargar planner.rb y templates.rb, en carpeta temporal.
module Marea
  module Modulos
    def self.check_templates(directory)
      count=0
      check=lambda { |label,condition| raise "FALLÓ: #{label}" unless condition;count+=1 }
      reject=lambda do |label,&action|
        failed=false
        begin;action.call;rescue StandardError;failed=true;end
        check.call(label,failed)
      end
      store=Templates.new(File.join(directory,'collection'))
      p=Marshal.load(Marshal.dump(Planner::DEFAULTS))
      p.merge!('height'=>2000,'depth'=>600,'loft_mode'=>'divided','edge_overrides'=>{'C1 Baulera'=>['y-']})
      p['columns']=[{'kind'=>'mixed','shelves'=>1,'doors'=>0,'drawers'=>3,'drawer_zone'=>700,'drawer_heights'=>'*; *; 150','width'=>0}]
      first=store.add('Cocina ñ — original',p)
      check.call('guardado',store.list.length==1)
      reloaded=Templates.new(File.join(directory,'collection')).get(first['id'])
      check.call('persistencia',reloaded==first)
      check.call('asteriscos',reloaded['parameters']['columns'][0]['drawer_heights']=='*; *; 150')
      check.call('automático',reloaded['parameters']['columns'][0]['width']==0)
      check.call('cantos',reloaded['parameters']['edge_overrides']==p['edge_overrides'])
      copy=store.copy(first['id'],'Variante')
      check.call('id nuevo',copy['id']!=first['id'])
      copy['parameters']['width']=1000
      store.update(copy['id'],'Variante ancha',copy['parameters'])
      check.call('original intacto',store.get(first['id'])['parameters']['width']==800)
      check.call('cambio persistido',store.get(copy['id'])['parameters']['width']==1000)
      check.call('backup',File.file?(File.join(directory,'collection','plantillas.json.bak')))
      reject.call('nombre duplicado') { store.add('COCINA Ñ — ORIGINAL',p) }
      reject.call('configuración inválida') { store.add('Mal',p.merge('height'=>100)) }
      export=File.join(directory,'backup.json');store.export_file(export)
      second=Templates.new(File.join(directory,'second'));check.call('importación',second.import_file(export)==2)
      check.call('import preserva configuración',second.list.length==2 && second.get(second.list.first['id'])['parameters']==p)
      second.import_file(export);check.call('import duplicado no sobrescribe',second.list.length==4 && second.list.map { |x| x['name'] }.uniq.length==4)
      before=File.binread(File.join(directory,'second','plantillas.json'))
      bad=JSON.parse(File.read(export));bad['templates'][1]['parameters']['height']=100
      invalid=File.join(directory,'invalid.json');File.write(invalid,JSON.generate(bad))
      reject.call('importación inválida') { second.import_file(invalid) }
      check.call('importación atómica',File.binread(File.join(directory,'second','plantillas.json'))==before)
      bad['schema_version']=999;File.write(invalid,JSON.generate(bad))
      reject.call('versión futura') { second.import_file(invalid) }
      second.remove(second.list.first['id']);check.call('elimina solo elegida',second.list.length==3)
      corrupt_path=File.join(directory,'second','plantillas.json');File.write(corrupt_path,'{roto')
      reject.call('no sobrescribe colección dañada') { second.add('Nueva',p) }
      check.call('archivo dañado preservado',File.read(corrupt_path)=='{roto')
      check.call('independiente de colección local',store.list.length==2)
      count
    end
  end
end
