import {createMockUserToken} from '@firebase/util';
import assert from 'node:assert/strict';

// The JS SDK encodes whole-valued numbers as integers. Force the two
// wire types explicitly to exercise the Android checkout representation.
export async function checkPriceTypes(product, dealer=false) {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST,'127.0.0.1:8181');
  const db='projects/demo-aquapure/databases/(default)/documents';
  const url='http://127.0.0.1:8181/v1/'+db+':commit';
  const token=createMockUserToken({sub:'alice',email:'alice@example.com'},'demo-aquapure');
  const str=stringValue=>({stringValue});
  for (const type of ['doubleValue','integerValue']) {
    const id='wire-'+type+'-'+dealer;
    const price=n=>type==='integerValue'?{integerValue:String(n)}:{doubleValue:n};
    const line={productId:str(product.id),productName:str(product.name),imagePath:str(product.imagePath),
      quantity:{integerValue:'1'},retailPriceInr:price(product.retailPriceInr),
      unitPriceInr:price(dealer?product.wholesalePriceInr:product.retailPriceInr)};
    const fields={id:str(id),userId:str('alice'),roleAtOrder:str(dealer?'dealer':'customer'),
      deliveryAddress:str('A street'),paymentMethod:str(dealer?'Dealer Net-30 Credit (Simulated)':'Simulated UPI'),
      status:str('requested'),isSimulated:{booleanValue:true},
      productIds:{arrayValue:{values:[str(product.id)]}},items:{arrayValue:{values:[{mapValue:{fields:line}}]}}};
    const response=await fetch(url,{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},
      body:JSON.stringify({writes:[{update:{name:db+'/users/alice/orders/'+id,fields},
        updateTransforms:[{fieldPath:'createdAt',setToServerValue:'REQUEST_TIME'}]}]})});
    const result=await response.json();
    assert.equal(response.status,type==='integerValue'?200:403,JSON.stringify(result.error));
    if(type==='doubleValue')assert.equal(result.error.status,'PERMISSION_DENIED');
    console.log(id,response.status,result.error?.status??'accepted');
  }
}

