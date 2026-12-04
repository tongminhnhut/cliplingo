# Data-layer templates — Order example

## domain/entities/order.dart
```dart
import 'package:equatable/equatable.dart';

enum OrderStatus {
  pending,
  paid,
  shipped,
  cancelled,
  unknown;

  static OrderStatus fromApi(String? value) => OrderStatus.values.firstWhere(
        (s) => s.name == value,
        orElse: () => OrderStatus.unknown,
      );
}

final class Order extends Equatable {
  const Order({
    required this.id,
    required this.total,
    required this.status,
    this.createdAt,
  });

  final String id;
  final double total;
  final OrderStatus status;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, total, status, createdAt];
}
```

## domain/repositories/order_repository.dart
```dart
abstract interface class OrderRepository {
  Future<Result<List<Order>>> getOrders({required int page, int limit = 20});
  Future<Result<Order>> getOrder(String id);
}
```

## data/models/order_dto.dart
```dart
import 'package:json_annotation/json_annotation.dart';

part 'order_dto.g.dart';

@JsonSerializable(createToJson: false)
class OrderDto {
  const OrderDto({
    required this.id,
    this.totalAmount,
    this.status,
    this.createdAt,
  });

  factory OrderDto.fromJson(Map<String, dynamic> json) => _$OrderDtoFromJson(json);

  final String id;
  @JsonKey(name: 'total_amount')
  final num? totalAmount;
  final String? status;
  @JsonKey(name: 'created_at')
  final String? createdAt;
}

extension OrderDtoMapper on OrderDto {
  Order toEntity() => Order(
        id: id,
        total: (totalAmount ?? 0).toDouble(),
        status: OrderStatus.fromApi(status),
        createdAt: createdAt == null ? null : DateTime.tryParse(createdAt!)?.toUtc(),
      );
}
```

## data/datasources/order_api.dart
```dart
import 'package:dio/dio.dart';

class OrderApi {
  OrderApi(this._dio);
  final Dio _dio;

  Future<List<OrderDto>> getOrders({required int page, required int limit}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/orders',
      queryParameters: {'page': page, 'limit': limit},
    );
    final items = response.data?['items'] as List<dynamic>? ?? const [];
    return items.map((e) => OrderDto.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<OrderDto> getOrder(String id) async {
    final response = await _dio.get<Map<String, dynamic>>('/orders/$id');
    return OrderDto.fromJson(response.data!);
  }
}
```

## data/repositories/order_repository_impl.dart
```dart
import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

class OrderRepositoryImpl implements OrderRepository {
  OrderRepositoryImpl(this._api, {Logger? logger}) : _logger = logger ?? Logger();

  final OrderApi _api;
  final Logger _logger;

  @override
  Future<Result<List<Order>>> getOrders({required int page, int limit = 20}) =>
      _guard(() async {
        final dtos = await _api.getOrders(page: page, limit: limit);
        return dtos.map((dto) => dto.toEntity()).toList();
      });

  @override
  Future<Result<Order>> getOrder(String id) =>
      _guard(() async => (await _api.getOrder(id)).toEntity());

  Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Ok(await call());
    } on DioException catch (e) {
      return Err(mapDioException(e));
    } on Object catch (e, s) {
      // Parse errors (TypeError, FormatException, CheckedFromJsonException) land here.
      _logger.e('OrderRepository parse/unknown error', error: e, stackTrace: s);
      return Err(const UnknownFailure()); // not `const Err(...)`: Err<T> uses a type parameter
    }
  }
}
```
Move `_guard` to `core/network/` once two repositories need it.
