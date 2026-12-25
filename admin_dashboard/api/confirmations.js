import { endpoint, firebaseServices } from "../server/handler.js";
import { confirmations } from "../server/confirmations.js";

export default endpoint(confirmations, firebaseServices);
