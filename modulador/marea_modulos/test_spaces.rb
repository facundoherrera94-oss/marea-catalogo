require_relative 'test_loft'
def spaces_column
  {'kind'=>'spaces','width'=>0,'spaces'=>[
    {'height'=>'600','kind'=>'drawers','drawers'=>3,'drawer_heights'=>'*; *; 150'},
    {'height'=>'*','kind'=>'shelves','shelves'=>1,'doors'=>1},
    {'height'=>'*','kind'=>'shelves','shelves'=>0,'doors'=>0,'rod_mode'=>'single','rod_discount'=>4,'rod_central'=>'no'}]}
end
%w[columns euro_classic].each do |front|
  %w[none continuous divided].each do |loft|
    %w[none plinth].each do |base|
      cfg={'width'=>1600,'height'=>2400,'depth'=>650,'front_system'=>front,'loft_mode'=>loft,'base_mode'=>base,
        'columns'=>[spaces_column,{'kind'=>'shelves','shelves'=>2,'doors'=>0,'drawers'=>3}]}
      data=P.plan(cfg);parts=data['parts'];panels=parts.select { |a| a['role']=='panel' }
      separators=parts.select { |a| a['tag']=='Separadores de espacios' }
      assert('dos separadores',separators.length==2)
      assert('altura fija600',separators.first['pos'][2]==(base=='none' ? 18 : 118)+600)
      assert('un barral por espacio',parts.count { |a| a['tag']=='Barrales' }==1)
      assert('tres cajones',parts.count { |a| a['name'].start_with?('C1 E1 Cajón') && a['tag']=='Frentes de cajones' }==3)
      assert('cubiertero150',parts.find { |a| a['name']=='C1 E1 Cajón 3 Frente' }['size'][2]==150)
      assert('Classic sin batientes interiores',front!='euro_classic' || parts.none? { |a| a['tag']=='Puertas' })
      panels.each do |a|
        assert('panel dentro del mueble',(0..2).all? { |axis| a['pos'][axis]>=-0.001 && a['pos'][axis]+a['size'][axis]<=[1600,650,2400][axis]+0.001 })
      end
      panels.combination(2).each do |a,b|
        hit=(0..2).all? { |axis| [a['pos'][axis]+a['size'][axis],b['pos'][axis]+b['size'][axis]].min-[a['pos'][axis],b['pos'][axis]].max>0.001 }
        assert("Espacios sin cruce #{front}/#{loft}/#{base}: #{a['name']} / #{b['name']}",!hit)
      end
    end
  end
end
assert('asteriscos iguales',Marea::Modulos::Spaces.heights([{'height'=>600},{'height'=>'*'},{'height'=>'*'}],1846,18)==[600.0,605.0,605.0])
cfg={'height'=>2200,'depth'=>600,'columns'=>[spaces_column]}
a=P.plan(cfg)['parts'];b=P.plan(cfg.merge('height'=>2400))['parts']
assert('espacio fijo conservado',a.find { |p| p['name']=='C1 Separador de espacios 1' }['pos'][2]==b.find { |p| p['name']=='C1 Separador de espacios 1' }['pos'][2])
assert('automático crece',b.find { |p| p['name']=='C1 Separador de espacios 2' }['pos'][2]-a.find { |p| p['name']=='C1 Separador de espacios 2' }['pos'][2]==100)
edgecfg=cfg.merge('edge_overrides'=>{'C1 E2 Estante 1'=>['y-','x-'],'C1 Separador de espacios 1'=>['y-','y+']})
assert('cantos de espacio',P.plan(edgecfg)['parts'].find { |p| p['name']=='C1 E2 Estante 1' }['edges']==['y-','x-'])
bad=Marshal.load(Marshal.dump(cfg));bad['columns'][0]['spaces'][0]['height']='5000';reject('altura excesiva',bad)
bad=Marshal.load(Marshal.dump(cfg));bad['columns'][0]['spaces'].each { |s| s['height']='200' };reject('alturas fijas no suman',bad)
bad=Marshal.load(Marshal.dump(cfg));bad['columns'][0]['spaces'][1]['kind']='invalid';reject('tipo espacio desconocido',bad)
bad=Marshal.load(Marshal.dump(cfg));bad['columns'][0]['spaces'][2]['rod_upper']=2000;reject('barral fuera de su espacio',bad)
bad=Marshal.load(Marshal.dump(cfg));bad['columns'][0]['spaces']=Array.new(9) { {'height'=>'*'} };reject('máximo8 espacios',bad)
