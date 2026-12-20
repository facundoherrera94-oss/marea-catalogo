require_relative 'planner'
module Marea::Modulos
  drawer={'kind'=>'mixed','drawers'=>3,'doors'=>2,'shelves'=>3,'drawer_zone'=>675,'drawer_fit'=>'internal'}
  base={'height'=>2100,'width'=>850,'depth'=>580,'columns'=>[drawer]}
  checked=lambda do |opts|
    data=Planner.plan(opts)
    Manufacturing.ensure_valid!(data)
    data
  end
  [0,1,2].product(%w[inset overlay],%w[mixed drawers]).each do |n,fit,kind|
    plan=checked.call(base.merge('columns'=>[drawer.merge('kind'=>kind,'door_fit'=>fit,'doors'=>n)]))
    fronts=plan['parts'].select { |q| q['internal_drawer'] }
    raise 'frentes' unless fronts.size==3 && fronts.all? { |q| q['pos'][1]>=30 && q['motion']['kind']=='drawer' }
    doors=plan['parts'].select { |q| q['tag']=='Puertas' }
    raise 'cobertura' unless doors.size==n && doors.all? { |q| q['pos'][2]<=fronts.first['pos'][2] }
  end
  checked.call(base.merge('columns'=>[drawer,drawer.merge('drawer_fit'=>'external','doors'=>0)]))
  checked.call(base.merge('front_system'=>'euro_classic','width'=>1800,'columns'=>[drawer,drawer]))
  checked.call(base.merge('columns'=>[{'kind'=>'spaces','spaces'=>[drawer.merge('kind'=>'drawers','height'=>650),{'kind'=>'shelves','height'=>'*'}]}]))
  vano={'module_type'=>'infill','infill_kind'=>'sliding','height'=>2200,'width'=>2050,'depth'=>110,'classic_setback'=>20}
  [2,3].product(%w[standard reverse],[true,false]).each do |n,track,hardware|
    plan=checked.call(vano.merge('sliding_leaves'=>n,'classic_track'=>track,'hardware'=>hardware))
    leaves=plan['parts'].select { |q| q['tag']=='Puertas corredizas' }
    raise 'hojas' unless leaves.size==n && leaves.all? { |q| q['motion']['kind']=='sliding' && q['size'][2]==2170 }
    raise 'guías' unless plan['classic']['rail_length']==2048
    raise 'plano' unless (leaves.first['pos'][1]>leaves[1]['pos'][1])==(track=='standard')
    raise 'fuera de vano' unless plan['parts'].all? { |q| q['pos'][0]>=-0.001 && q['pos'][0]+q['size'][0]<=2050.001 && q['pos'][1]>=20 && q['pos'][1]+q['size'][1]<=92.001 }
    raise 'kit' unless Production.assembly_parts(plan).count { |q| q['tag']=='Kits corredizos' }==(hardware ? 1 : 0)
  end
  [{'depth'=>91},{'thickness'=>15},{'sliding_leaves'=>4}].each do |options|
    rejected=false
    begin
      Planner.plan(vano.merge(options))
    rescue StandardError
      rejected=true
    end
    raise 'vano inválido' unless rejected
  end
  puts 'OK: cajones internos, columnas mixtas, espacios, Classic, despiece y límites.'
end
