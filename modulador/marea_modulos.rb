# encoding: UTF-8
require 'sketchup.rb'
require 'extensions.rb'
module Marea
  module Modulos
    unless file_loaded?(__FILE__)
      extension = SketchupExtension.new('Marea · Módulos', 'marea_modulos/main')
      extension.description = 'Generador editable de módulos de melamina. Prototipo 0.51.1 para SketchUp 2025 / OpenCutList 7.1.0.'
      extension.version = '0.51.1'
      extension.creator = 'Marea Muebles'
      Sketchup.register_extension(extension, true)
      file_loaded(__FILE__)
    end
  end
end
