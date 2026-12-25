import '../models/order_model.dart';

/// Firebase-ready order repository contract.
abstract class OrderService {
  Future<List<OrderModel>> fetchOrders(String userId);
  Future<OrderModel> placeOrder(OrderModel order);
}
