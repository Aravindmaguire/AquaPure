import { endpoint, firebaseServices } from "../server/handler.js";
import { push } from "../server/push.js";
export default endpoint(push, firebaseServices);
