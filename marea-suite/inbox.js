self.mareaInbox=(action,id,value)=>new Promise((resolve,reject)=>{
  const req=indexedDB.open('marea-share',1);
  req.onupgradeneeded=()=>req.result.createObjectStore('shares').createIndex('time','time');
  req.onerror=()=>reject(req.error);
  req.onsuccess=()=>{
    const db=req.result,tx=db.transaction('shares','readwrite'),table=tx.objectStore('shares');
    const expired=table.index('time').openKeyCursor(IDBKeyRange.upperBound(Date.now()-3600000));
    expired.onsuccess=()=>{const c=expired.result;if(c){table.delete(c.primaryKey);c.continue()}};
    const op=action==='put'?table.put(value,id):action==='delete'?table.delete(id):table.get(id);
    tx.oncomplete=()=>{db.close();resolve(action==='get'&&op.result?.time>Date.now()-3600000?op.result:null)};
    tx.onabort=()=>{db.close();reject(tx.error)};
  };
});
