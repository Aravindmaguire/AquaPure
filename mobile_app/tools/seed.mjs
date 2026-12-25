import {readFileSync,existsSync} from 'node:fs';
import assert from 'node:assert/strict';
import {initializeApp,applicationDefault,deleteApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';

const rows=JSON.parse(readFileSync(new URL('./products.json',import.meta.url),'utf8'));
assert.equal(rows.length,52);
assert.equal(new Set(rows.map(p=>p.id)).size,52);
for(const p of rows){
  assert.match(p.id,/^AQ-[A-Z]{3}-[0-9]{3}$/);
  assert(p.retailPriceInr>p.wholesalePriceInr && p.wholesalePriceInr>0);
  assert(Number.isInteger(p.stockQuantity)&&p.stockQuantity>0);
  assert(existsSync(new URL('../'+p.imagePath,import.meta.url)));
}
const mode=process.argv[2];
if(!mode){
  console.log('Dry run passed for 52 products. No writes.');
}else{
  const local=mode==='--emulator';
  const projectId=local?'demo-aquapure':'aquapure-3c9ed';
  if(local)assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8181');
  else {
    assert.equal(mode,'--apply=aquapure-3c9ed');
    assert(!process.env.FIRESTORE_EMULATOR_HOST);
  }
  const app=initializeApp(local?{projectId}:{projectId,credential:applicationDefault()});
  try{
    const db=getFirestore(app);
    const batch=db.batch();
    rows.forEach(({wholesalePriceInr,...product},position)=>{
      const retail={...product,position};
      batch.create(db.doc('products/'+product.id),retail);
      batch.create(db.doc('dealerProducts/'+product.id),{...retail,wholesalePriceInr});
    });
    await batch.commit();
    console.log('Created 52 retail and 52 restricted dealer records in '+projectId);
  } finally {await deleteApp(app);}
}
