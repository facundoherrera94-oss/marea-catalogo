# encoding: UTF-8
require 'json'
require 'fileutils'
require 'securerandom'
module Marea
  module Modulos
    class Templates
      FORMAT='marea_modulos_templates'.freeze
      MAX_BYTES=8*1024*1024
      MAX_ITEMS=200
      COLUMN_KEYS=%w[kind shelves doors drawers cutlery drawer_fit drawer_grip drawer_setback width drawer_zone drawer_heights door_fit pistons lift_grip door_swing door_gap_left door_gap_right door_gap_top door_gap_bottom door_gap_between rod_mode rod_finish rod_upper rod_lower rod_depth rod_discount rod_central rod_threshold spaces].freeze
      def initialize(directory=nil)
        base=ENV['APPDATA']
        base=File.join(Dir.home,'Library','Application Support') if base.nil? || base.empty?
        @directory=directory || File.join(base,'Marea','Modulos')
        @path=File.join(@directory,'plantillas.json')
      end
      def name(value)
        raise 'Escribí un nombre de plantilla.' unless value.is_a?(String)
        value=value.strip
        raise 'El nombre debe tener de 1 a 80 caracteres, sin saltos de línea.' if value.empty? || value.length>80 || value.match?(/[[:cntrl:]]/)
        value
      end
      def parameters(input)
        raise 'La configuración de la plantilla no es válida.' unless input.is_a?(Hash)
        p=Marshal.load(Marshal.dump(Planner::DEFAULTS)).merge(input.select { |key,_| Planner::DEFAULTS.key?(key) })
        raise 'Los contenidos de vano se editan con Editar módulo; no se cargan como muebles completos.' if p['module_type']=='infill'
        raise 'La plantilla no contiene columnas válidas.' unless p['columns'].is_a?(Array) && p['columns'].all? { |c| c.is_a?(Hash) }
        p['columns']=p['columns'].map { |c| c.select { |key,_| COLUMN_KEYS.include?(key) } }
        %w[hardware bands edge_reduce left_side right_side leg_plinth suspended leg_plinth_left leg_plinth_right].each do |key|
          raise "Valor inválido en #{key}." unless [true,false].include?(p[key])
        end
        # Valida con el mismo cálculo del mueble y conserva ceros/asteriscos.
        Planner.plan(Marshal.load(Marshal.dump(p)))
        p
      end
      def document(items)
        {'format'=>FORMAT,'schema_version'=>1,'plugin_version'=>'0.46.0','templates'=>items}
      end
      def parse(path)
        raw=File.open(path,'rb') { |f| f.read(MAX_BYTES+1) }
        raise 'El archivo supera 8 MB.' if raw.bytesize>MAX_BYTES
        data=JSON.parse(raw.force_encoding('UTF-8'))
        raise 'Elegí un archivo JSON exportado desde Plantillas de Marea.' unless data.is_a?(Hash) && data['format']==FORMAT
        raise 'Versión de plantillas no compatible; actualizá Marea.' unless data['schema_version']==1
        items=data['templates']
        raise 'El archivo admite hasta 200 plantillas.' unless items.is_a?(Array) && items.length<=MAX_ITEMS
        ids=[];names=[]
        items.map do |item|
          raise 'Entrada de plantilla inválida.' unless item.is_a?(Hash) && item['id'].is_a?(String) && item['id'].match?(/\A[a-zA-Z0-9_-]{1,80}\z/)
          label=name(item['name'])
          raise 'El archivo contiene identificadores o nombres repetidos.' if ids.include?(item['id']) || names.include?(label.downcase)
          ids << item['id'];names << label.downcase
          {'id'=>item['id'],'name'=>label,'parameters'=>parameters(item['parameters'])}
        end
      rescue JSON::ParserError, EncodingError
        raise 'El archivo de plantillas no contiene JSON válido. No se modificó la colección.'
      end
      def read
        File.exist?(@path) ? parse(@path) : []
      rescue StandardError => e
        raise "No se pudo leer la colección: #{e.message} El archivo original se conserva."
      end
      def list
        read.map { |t| {'id'=>t['id'],'name'=>t['name'],'width'=>t['parameters']['width'],'height'=>t['parameters']['height'],'depth'=>t['parameters']['depth']} }.sort_by { |t| t['name'].downcase }
      end
      def find(items,id)
        items.find { |t| t['id']==id } || (raise 'La plantilla ya no está disponible. Actualizá la lista.')
      end
      def get(id)
        find(read,id)
      end
      def atomic_write(path,items,backup=false)
        encoded=JSON.pretty_generate(document(items))
        raise 'La colección supera 8 MB.' if encoded.bytesize>MAX_BYTES
        temporary=path+".#{SecureRandom.hex(8)}.tmp"
        begin
          File.open(temporary,'wx:UTF-8') { |f| f.write(encoded);f.flush;f.fsync }
          FileUtils.cp(path,path+'.bak') if backup && File.exist?(path)
          File.rename(temporary,path)
        ensure
          File.delete(temporary) if File.exist?(temporary)
        end
      end
      def change
        FileUtils.mkdir_p(@directory)
        File.open(File.join(@directory,'plantillas.lock'),'a') do |lock|
          raise 'Otra ventana está guardando plantillas. Intentá de nuevo.' unless lock.flock(File::LOCK_EX|File::LOCK_NB)
          items=read
          result=yield(items)
          raise 'Se alcanzó el máximo de 200 plantillas.' if items.length>MAX_ITEMS
          atomic_write(@path,items,true)
          result
        ensure
          lock.flock(File::LOCK_UN) if lock
        end
      end
      def unique_name(items,label,except=nil)
        raise 'Ya existe una plantilla con ese nombre. Usá otro nombre o Actualizar seleccionada.' if items.any? { |t| t['id']!=except && t['name'].downcase==label.downcase }
      end
      def add(label,input)
        label=name(label);p=parameters(input)
        change do |items|
          unique_name(items,label)
          item={'id'=>SecureRandom.uuid,'name'=>label,'parameters'=>p};items << item;item
        end
      end
      def update(id,label,input)
        label=name(label);p=parameters(input)
        change do |items|
          item=find(items,id);unique_name(items,label,id);item.merge!('name'=>label,'parameters'=>p)
        end
      end
      def copy(id,label)
        label=name(label)
        change do |items|
          source=find(items,id);unique_name(items,label)
          item={'id'=>SecureRandom.uuid,'name'=>label,'parameters'=>Marshal.load(Marshal.dump(source['parameters']))}
          items << item;item
        end
      end
      def remove(id)
        change { |items| item=find(items,id);items.delete(item) }
      end
      def export_file(path)
        raise 'Elegí otra ubicación para el respaldo.' if File.expand_path(path).downcase==File.expand_path(@path).downcase
        items=read;atomic_write(path,items);items.length
      end
      def import_file(path)
        incoming=parse(path) # validar todo antes de tocar la colección
        return 0 if incoming.empty?
        change do |items|
          incoming.each do |source|
            label=source['name'];n=1
            while items.any? { |t| t['name'].downcase==label.downcase }
              n+=1;label=source['name'][0,65]+" (importada #{n})"
            end
            items << {'id'=>SecureRandom.uuid,'name'=>label,'parameters'=>source['parameters']}
          end
          incoming.length
        end
      end
    end
  end
end
