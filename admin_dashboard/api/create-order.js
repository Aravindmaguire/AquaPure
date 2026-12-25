import { endpoint } from "../server/handler.js";
import { createCheckout } from "../server/payments.js";
export default endpoint(createCheckout);
