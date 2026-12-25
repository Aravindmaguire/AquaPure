import {checkPriceTypes} from './checkout-wire.mjs';
import {initializeTestEnvironment,assertSucceeds as allow,assertFails as deny} from '@firebase/rules-unit-testing';
import {doc,getDoc,getDocs,collection,setDoc,updateDoc,deleteDoc,serverTimestamp,Timestamp,setLogLevel} from 'firebase/firestore';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
setLogLevel('silent');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8181');
const env=await initializeTestEnvironment({projectId:'demo-aquapure',firestore:{host:'127.0.0.1',port:8181,rules:readFileSync('firestore.rules','utf8')}});
try{
 const client=id=>env.authenticatedContext(id,{email:id+'@example.com'}).firestore();
 const db=client('alice'),bob=client('bob'),anon=env.unauthenticatedContext().firestore();
 const user=doc(db,'users/alice');
 const profile={id:'alice',name:'Alice',email:'alice@example.com',phone:'9876543210',role:'customer',
 address:'A street',city:'Kochi',businessName:'Shop',gstNumber:'',isSimulated:false,dealerStatus:'pending'};
 await deny(getDocs(collection(anon,'products')));
 await deny(setDoc(user,{...profile,role:'admin'}));
 await deny(setDoc(user,{...profile,role:'dealer',dealerStatus:'approved'}));
 await deny(setDoc(user,{...profile,admin:true}));
 await allow(setDoc(user,profile));
 await allow(setDoc(doc(bob,'users/bob'),{...profile,id:'bob',email:'bob@example.com',businessName:null,gstNumber:null,dealerStatus:'none'}));
 await deny(getDoc(doc(bob,'users/alice')));
 await deny(getDocs(collection(db,'users')));
 await deny(updateDoc(user,{role:'admin'}));
 await deny(updateDoc(user,{dealerStatus:'approved',role:'dealer'}));
 await allow(updateDoc(user,{city:'Mumbai'}));
 await deny(deleteDoc(user));
 const products=(await allow(getDocs(collection(db,'products')))).docs.map(d=>d.data());
 assert.equal(products.length,52);
 assert(products.every(p=>!('wholesalePriceInr' in p)));
 await deny(updateDoc(doc(db,'products/'+products[0].id),{retailPriceInr:1}));
 await deny(getDocs(collection(db,'dealerProducts')));
 const makeOrder=(id,rows,dealer=false)=>({id,userId:'alice',roleAtOrder:dealer?'dealer':'customer',
 productIds:rows.map(p=>p.id),items:rows.map(p=>({productId:p.id,productName:p.name,imagePath:p.imagePath,
 quantity:1,unitPriceInr:dealer?p.wholesalePriceInr:p.retailPriceInr,retailPriceInr:p.retailPriceInr})),
 deliveryAddress:'A street',paymentMethod:'Simulated UPI',status:'requested',isSimulated:true,createdAt:serverTimestamp()});
 await checkPriceTypes(products.find(p=>p.id==='AQ-PUR-001'));
 const order=makeOrder('first',products.slice(0,8));
 for(const path of ['pushUsers/alice/devices/test','pushEvents/test','notificationContacts/alice','confirmationEvents/test','confirmationLimits/test']){
  await deny(getDoc(doc(db,path)));
  await deny(setDoc(doc(db,path),{token:'fake'}));
 }
 const ref=doc(db,'users/alice/orders/first');
 await deny(setDoc(ref,{...order,status:'delivered'}));
 await deny(setDoc(ref,{...order,roleAtOrder:'dealer'}));
 await deny(setDoc(ref,{...order,totalInr:1}));
 await deny(setDoc(ref,makeOrder('first',[products[0],products[0]])));
 for(const fields of [{quantity:0},{quantity:1.5},{quantity:999999},{unitPriceInr:1},{retailPriceInr:1},{productId:'AQ-INVALID'}]){
 const bad=makeOrder('first',[products[0]]);
 Object.assign(bad.items[0],fields);
 await deny(setDoc(ref,bad));
 }
 await deny(setDoc(ref,{...order,payment:{status:'verified'}}));
 await deny(setDoc(ref,{...order,isSimulated:false,paymentMethod:'Razorpay (test)'}));
 await deny(setDoc(doc(db,'paymentIntents/alice/attempts/fake'),{state:'paid'}));
 await deny(setDoc(doc(db,'verifiedPayments/fake'),{uid:'alice'}));
 for (const pin of [{latitude:1},{longitude:1},{latitude:null,longitude:0},{latitude:91,longitude:0},{latitude:0,longitude:-181},{latitude:'10',longitude:0}]) await deny(setDoc(ref,{...order,...pin}));
 await allow(setDoc(ref,{...order,latitude:13.08,longitude:80.27}));
 await deny(updateDoc(ref,{status:'confirmed'}));
 await deny(getDoc(doc(bob,ref.path)));
 await allow(getDocs(collection(db,'users/alice/orders')));
 await env.withSecurityRulesDisabled(async ctx=>updateDoc(doc(ctx.firestore(),'users/alice'),{role:'dealer',dealerStatus:'approved'}));
 const dealer=(await allow(getDocs(collection(db,'dealerProducts')))).docs.map(d=>d.data());
 assert.equal(dealer.length,52);
 await checkPriceTypes(dealer.find(p=>p.id==='AQ-PUR-001'),true);
 await allow(setDoc(doc(db,'users/alice/orders/bulk'),makeOrder('bulk',dealer.slice(0,8),true)));
 const booking=doc(db,'users/alice/bookings/visit');
 const visit={id:'visit',userId:'alice',serviceType:'installation',productModel:'Aura Pro',address:'Main Street',
 phone:'9876543210',notes:'',timeSlot:'10:00 AM - 12:00 PM',preferredDate:Timestamp.fromMillis(Date.now()+86400000),
 status:'requested',createdAt:serverTimestamp()};
 await deny(setDoc(booking,{...visit,status:'completed'}));
 await deny(setDoc(booking,{...visit,userId:'bob'}));
 await allow(setDoc(booking,visit));
 await deny(updateDoc(booking,{status:'completed'}));
 await deny(getDoc(doc(bob,booking.path)));
 await deny(setDoc(doc(db,'admins/alice'),{role:'admin'}));
 await env.withSecurityRulesDisabled(async ctx=>updateDoc(doc(ctx.firestore(),'users/alice'),{dealerStatus:'revoked'}));
 await deny(getDocs(collection(db,'dealerProducts')));
 console.log('All Firestore rule checks passed.');
} finally {await env.cleanup();}






