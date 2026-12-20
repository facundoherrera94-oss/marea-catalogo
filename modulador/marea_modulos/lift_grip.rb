# encoding: UTF-8
module Marea::Modulos
  module LiftGrip
    def self.apply(data)
      p = data['parameters']
      return unless p['module_type']=='cabinet' && p['front_system']=='columns'
      parts = data['parts']
      floor = parts.find { |part| part['name']=='Piso' }
      recess = false
      parts.select { |part| part['tag']=='Puertas' }.each do |door|
        name = door['name']
        next unless DoorHardware.swing(name,p)=='up'
        config = DoorHardware.config(name,p)
        choice = config.fetch('lift_grip','auto')
        next if choice=='standard'
        raise "#{name}: agarre de elevable inválido." unless %w[auto push recess].include?(choice)
        other_handle = p['handle_style']!='none' && p['handle_scope']!='drawers'
        next if choice=='auto' && (!p['suspended'] || other_handle)
        raise "#{name}: elegí Sin manija adicional o aplicá la manija solo a cajones." if other_handle && choice!='push'
        match = name.match(/\AC(\d+)(?: E(\d+))? Puerta/)
        col = match[1].to_i
        space = match[2].to_i
        mixed = config['kind']=='mixed'
        inset = config.fetch('door_fit',space.zero? ? 'overlay' : 'inset')=='inset'
        lower = space<=1 && !mixed && p['base_mode']=='none'
        if choice=='recess' && (!lower || inset || !floor)
          raise "#{name}: el retiro requiere una puerta inferior superpuesta con piso y sin apoyo debajo."
        end
        if lower && !inset && choice!='push'
          next unless floor
          door['lift_grip']='recess'
          recess = true
        else
          door['lift_grip']='push'
          next unless p['hardware']
          support = if mixed
                      "C#{col} Separador sobre cajonera"
                    elsif space>1
                      "C#{col} Separador de espacios #{space-1}"
                    else
                      'Piso'
                    end
          shelf = parts.find { |part| part['name']==support }
          raise "#{name}: falta apoyo para el push-on. Elegí el agarre general o agregá un piso." unless shelf
          x = door['pos'][0]+door['size'][0]/2-8
          y = door['pos'][1]+door['size'][1]
          z = shelf['pos'][2]+shelf['size'][2]
          parts << {'name'=>'Push-on para elevable · esquemático', 'role'=>'hardware',
                    'material'=>'Push-on', 'tag'=>'Herrajes', 'pos'=>[x,y,z], 'size'=>[16,60,12],
                    'edges'=>[], 'default_edges'=>[], 'segments'=>[[[0,6,0],[16,54,12]],[[5,0,3],[6,6,6]]]}
        end
      end
      return unless recess
      distance = Planner.number(p,'lift_setback',1,50)
      raise 'El retiro deja menos de 80 mm de profundidad de piso.' if floor['size'][1]-distance<80
      floor['pos'][1] += distance
      floor['size'][1] -= distance
      floor['machining_note']="Piso retirado #{distance.round(2)} mm desde el frente del casco para agarre inferior."
    end
  end
end
