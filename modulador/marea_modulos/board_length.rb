# encoding: UTF-8
module Marea::Modulos
 module BoardLength
  LIMIT=2600
  def self.issue(part)
   return unless part['role']=='panel'
   length=part.fetch('size').map { |v| Float(v) }.max
   return if length<=LIMIT+0.0000001
   "#{part['name']} mide #{length.round(3)} mm y supera el máximo de #{LIMIT} mm por pieza. Dividí el corte o reducí la medida."
  end
  def self.check!(part)
   error=issue(part)
   raise error if error
  end
 end
end
