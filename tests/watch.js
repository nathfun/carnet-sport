// Exécuter uniquement sur une page de test avec stockage vierge et pont simulé.
{
  const c = window.CARNET, s = c.S();
  const assert = (ok, message) => { if (!ok) throw Error(message); };
  assert(!s.draft && !s.log.length && window.mockPackets, 'Profil de test requis');
  window.NATIVE.sync();
  const initial = mockPackets.filter(p=>p.type==="state").at(-1).state;
  assert(initial.plans.length > 0 && JSON.stringify(initial).length < 50000,"Programmes par défaut");
  s.program = [{id:'demo',name:'Test',ex:[{id:'presse',n:'Presse',sets:2,reps:'10',rest:60}]}];
  window.NATIVE.sync();
  const packet = mockPackets.filter(p=>p.type==='state').at(-1).state;
  const plan = packet.plans[0];
  const event = (action,key,extra={}) => ({action,key:String(key),at:Date.now()-60000+key*5000,owner:packet.owner,id:'w1',...extra});
  const start = event('start',1,{plan});
  const set = event('validate',2,{index:0,row:0,exercise:'Presse',kg:'70',reps:'8'});
  const pulse = event('pulse',3,{bpm:142,index:0});
  const send = window.CARNET_NATIVE.receive;
  send([start,set,pulse]);
  send([start,set,pulse]);
  assert(s.draft.ex[0].sets.filter(x=>x.ok).length===1,'Double validation');
  assert(s.draft.pulse.length===1,'Cardio en double');
  send([event('plus15',4,{since:set.at})]);
  assert(s.draft.rest.target===75,'Repos');
  send([event('skipRest',5,{since:set.at})]);
  assert(!s.draft.rest,'Repos passé');
  send([event('finish',6)]);
  send([start,set,pulse,event('finish',6)]);
  assert(!s.draft && s.log.length===1 && s.log[0].vol===560,'Journal');
  assert(window.NATIVE.cardio(s.log[0]).includes('142 bpm'),'Cardio journal');
  assert(JSON.parse(localStorage.getItem('carnet-sport.v1')).log.length===1,'Stockage');
  document.title='WATCH_OK';
}
