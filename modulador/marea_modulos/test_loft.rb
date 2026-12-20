require_relative 'test_rods'
%w[columns euro_classic].each do |front|
  %w[continuous divided].each do |mode|
    %w[shelves drawers mixed].each do |kind|
      p=rod_input('width'=>1600,'height'=>2300,'depth'=>650,'front_system'=>front,'loft_mode'=>mode,'loft_clear_height'=>400)
      p['columns']=Array.new(2) { {'kind'=>kind,'shelves'=>2,'doors'=>0,'drawers'=>3,'drawer_zone'=>700} }
      data=P.plan(p); panels=data['parts'].select { |a| a['role']=='panel' }
      lofts=panels.select { |a| a['tag']=='Bauleras' }
      assert('cantidad baulera',lofts.length==(mode=='continuous' ? 1 : 2))
      assert('alto libre real',lofts.all? { |a| (2300-18-a['pos'][2]-a['size'][2]-400).abs<0.001 })
      division=panels.find { |a| a['name']=='División 1' }
      assert('divisiones según modo',(division['pos'][2]+division['size'][2]-(mode=='continuous' ? 1864 : 2282)).abs<0.001)
      panels.combination(2).each do |a,b|
        overlap=(0..2).all? { |axis| [a['pos'][axis]+a['size'][axis],b['pos'][axis]+b['size'][axis]].min-[a['pos'][axis],b['pos'][axis]].max>0.001 }
        assert("Baulera sin cruce #{front} #{mode} #{kind}: #{a['name']}/#{b['name']}",!overlap)
      end
    end
  end
end
p=rod_input('loft_mode'=>'continuous','loft_clear_height'=>400)
data=P.plan(p)
assert('barral bajo baulera',data['parts'].select { |a| a['tag']=='Barrales' }.last['pos'][2]+15.5==1664)
p['columns'][0]['rod_upper']=2000;rod_rejected('manual cruza baulera',p)
p=rod_input('height'=>800,'loft_mode'=>'continuous','loft_clear_height'=>700);rod_rejected('baulera excesiva',p)
p=rod_input('width'=>1600,'loft_mode'=>'continuous');p['columns']=columns('shelves',2);rod_rejected('sin apoyo bisagras',p)
p['loft_mode']='divided';assert('batientes dividida',P.plan(p)['parts'].count { |a| a['tag']=='Puertas' }==4)
p=rod_input('loft_mode'=>'continuous','edge_overrides'=>{'Baulera corrida'=>['y-','x-']})
assert('cantos editables',P.plan(p)['parts'].find { |a| a['tag']=='Bauleras' }['edges']==['y-','x-'])
