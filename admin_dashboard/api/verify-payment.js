import { endpoint } from "../server/handler.js";
import { verifyCheckout } from "../server/payments.js";
import { confirm } from "../server/push.js";
export default endpoint(async (deps, uid, input) => {
  const result = await verifyCheckout(deps, uid, input);
  try {
    await confirm(deps, uid, result.id);
  } catch {
    console.warn("Verified order push unavailable");
  }
  return result;
});
