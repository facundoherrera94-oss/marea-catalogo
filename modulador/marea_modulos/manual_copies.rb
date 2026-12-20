# encoding: UTF-8
module Marea::Modulos
 module ManualCopies
  # Native Move+Copy and Paste create another instance of the module definition.
  # Finish the copy after the originating SketchUp transaction has committed.
  class Watch < Sketchup::EntitiesObserver
   def initialize(model)
    @model=model
    @pending=[]
   end
   def onElementAdded(entities,entity)
    return unless entity.is_a?(Sketchup::ComponentInstance)
    @pending<<entity
    return if @scheduled
    @scheduled=true
    UI.start_timer(0,false) { finish }
   end
   def finish
    items=@pending
    @pending=[]
    @scheduled=false
    return unless Sketchup.active_model==@model
    copies=items.select do |item|
     next false unless item.valid? && item.get_attribute(DICT,'module',false)
     owner=item.get_attribute(DICT,'manual_copy_owner')
     owner && owner!=item.persistent_id && !ManualParts.nested(item).empty?
    end
    return if copies.empty?
    @model.start_operation('Marea · Independizar piezas de copia',true,false,true)
    begin
     copies.uniq.each do |item|
      item.make_unique if item.definition.instances.size>1
      ManualParts.nested(item).each { |c| c.make_unique if c.definition.instances.size>1 }
      item.set_attribute(DICT,'manual_copy_owner',item.persistent_id)
      code=ModuleIdentity.assign(@model,item)
      params=JSON.parse(item.definition.get_attribute(DICT,'parameters'))
      if ModuleIdentity.number(params['name'])>0
       params['name']=code
       item.definition.set_attribute(DICT,'parameters',JSON.generate(params))
      end
      item.definition.entities.grep(Sketchup::ComponentInstance).each do |c|
       ref=c.get_attribute(DICT,'reference','')
       c.set_attribute(DICT,'reference',ref.sub(/\AM\d+-/,code+'-')) if ref.match?(/\AM\d+-/)
      end
      item.name=ModuleIdentity.label(item,params)
     end
     @model.commit_operation
    rescue StandardError=>e
     @model.abort_operation
     UI.messagebox("Revisá la copia del módulo: #{e.message}")
    end
   end
  end
  class AppWatch < Sketchup::AppObserver
   def expectsStartupModelNotifications;true;end
   def onNewModel(model);ManualCopies.attach(model);end
   def onOpenModel(model);ManualCopies.attach(model);end
  end
  def self.attach(model)
   return unless model
   model.entities.add_observer(Watch.new(model))
  end
  def self.install
   @app=AppWatch.new
   Sketchup.add_observer(@app)
   attach(Sketchup.active_model)
  end
 end
end
