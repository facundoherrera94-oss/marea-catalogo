# encoding: UTF-8
require_relative 'templates'
module Marea::Modulos
  # Perfiles completos: instantánea de toda la configuración del formulario.
  class Profiles < Templates
    def initialize(directory=nil)
      super(directory)
      @directory=File.join(@directory,'perfiles')
      @path=File.join(@directory,'perfiles.json')
    end
    def parameters(input)
      raise 'La configuración del perfil no es válida.' unless input.is_a?(Hash)
      p=Marshal.load(Marshal.dump(Planner::DEFAULTS.merge(input)))
      Planner.plan(Marshal.load(Marshal.dump(p)))
      p
    end
    def options(id)
      Marshal.load(Marshal.dump(get(id)['parameters']))
    end
    def default_id
      path=File.join(@directory,'predeterminado.json')
      File.exist?(path) ? JSON.parse(File.read(path)) : ''
    end
    def set_default(id)
      get(id) unless id.to_s.empty?
      FileUtils.mkdir_p(@directory)
      path=File.join(@directory,'predeterminado.json')
      temporary=path+'.tmp'
      File.write(temporary,JSON.generate(id.to_s))
      File.rename(temporary,path)
    end
    def initial
      id=default_id
      return {} if id.to_s.empty? || !read.any? { |item| item['id']==id }
      options(id)
    end
  end
  def self.profile_list(dialog,store,message='',selected=nil)
    dialog.execute_script("MareaProfiles.receive(#{JSON.generate({'items'=>store.list,'default_id'=>store.default_id,'message'=>message,'selected'=>selected})})")
  rescue StandardError => e
    dialog.execute_script("MareaProfiles.receive(#{JSON.generate({'error'=>e.message})})")
  end
  def self.bind_profiles(dialog,edit)
    store=Profiles.new
    dialog.add_action_callback('profiles_action') do |_ctx,json|
      begin
        r=JSON.parse(json);id=r['id'];message='';selected=id
        case r['action']
        when 'list'
        when 'save'
          selected=store.add(r['name'],r['parameters'])['id'];message='Perfil guardado.'
        when 'copy'
          selected=store.copy(id,r['name'])['id'];message='Perfil duplicado.'
        when 'update'
          store.update(id,r['name'],r['parameters']);message='Perfil actualizado con las opciones del formulario.'
        when 'load'
          dialog.execute_script("MareaProfiles.loaded(#{JSON.generate({'options'=>store.options(id),'edit'=>edit})})")
          message='Opciones aplicadas. Revisá la vista previa antes de crear o actualizar.'
        when 'default'
          store.set_default(id);message=id.to_s.empty? ? 'Inicio con opciones de fábrica.' : 'Este perfil se aplicará al abrir un módulo nuevo.'
        when 'delete'
          store.remove(id);store.set_default('') if store.default_id==id;selected='';message='Perfil eliminado.'
        else
          raise 'Acción de perfil desconocida.'
        end
        profile_list(dialog,store,message,selected)
      rescue StandardError => e
        dialog.execute_script("MareaProfiles.receive(#{JSON.generate({'error'=>e.message})})")
      end
    end
    store
  end
end
