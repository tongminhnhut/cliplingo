# Test examples

## test/helpers/pump_app.dart
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpApp on WidgetTester {
  Future<void> pumpApp(Widget widget) {
    return pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: widget,
      ),
    );
  }
}
```

## test/helpers/mocks.dart
```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';

class MockOrderRepository extends Mock implements OrderRepository {}

class MockOrderApi extends Mock implements OrderApi {}

class MockOrdersCubit extends MockCubit<OrdersState> implements OrdersCubit {}
```

## Cubit test — orders_cubit_test.dart
```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

void main() {
  late MockOrderRepository repository;

  const order1 = Order(id: '1', total: 10, status: OrderStatus.paid);
  const order2 = Order(id: '2', total: 20, status: OrderStatus.pending);

  // A full page so hasReachedMax is false.
  final fullPage = List.generate(
    OrdersCubit.pageSize,
    (i) => Order(id: 'p$i', total: 1, status: OrderStatus.paid),
  );

  setUp(() => repository = MockOrderRepository());

  test('initial state is OrdersState()', () {
    expect(OrdersCubit(repository).state, const OrdersState());
  });

  group('load', () {
    blocTest<OrdersCubit, OrdersState>(
      'emits [loading, success] and hasReachedMax when page is shorter than pageSize',
      setUp: () => when(() => repository.getOrders(page: 1, limit: OrdersCubit.pageSize))
          .thenAnswer((_) async => const Ok<List<Order>>([order1, order2])),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.load(),
      expect: () => const [
        OrdersState(status: OrdersStatus.loading),
        OrdersState(
          status: OrdersStatus.success,
          orders: [order1, order2],
          page: 1,
          hasReachedMax: true,
        ),
      ],
      verify: (_) => verify(() => repository.getOrders(page: 1, limit: OrdersCubit.pageSize)).called(1),
    );

    blocTest<OrdersCubit, OrdersState>(
      'emits [loading, failure] when first load fails',
      setUp: () => when(() => repository.getOrders(page: 1, limit: OrdersCubit.pageSize))
          .thenAnswer((_) async => const Err<List<Order>>(NetworkFailure())),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.load(),
      expect: () => const [
        OrdersState(status: OrdersStatus.loading),
        OrdersState(status: OrdersStatus.failure, failure: NetworkFailure()),
      ],
    );

    blocTest<OrdersCubit, OrdersState>(
      'keeps existing orders and stays success when refresh fails',
      setUp: () => when(() => repository.getOrders(page: 1, limit: OrdersCubit.pageSize))
          .thenAnswer((_) async => const Err<List<Order>>(TimeoutFailure())),
      seed: () => const OrdersState(status: OrdersStatus.success, orders: [order1], page: 1),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.load(),
      expect: () => const [
        OrdersState(status: OrdersStatus.loading, orders: [order1], page: 1),
        OrdersState(
          status: OrdersStatus.success,
          orders: [order1],
          page: 1,
          failure: TimeoutFailure(),
        ),
      ],
    );

    blocTest<OrdersCubit, OrdersState>(
      'does nothing while already loading',
      seed: () => const OrdersState(status: OrdersStatus.loading),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.load(),
      expect: () => <OrdersState>[],
      verify: (_) => verifyNever(() => repository.getOrders(page: any(named: 'page'), limit: any(named: 'limit'))),
    );
  });

  group('loadMore', () {
    blocTest<OrdersCubit, OrdersState>(
      'appends the next page',
      setUp: () => when(() => repository.getOrders(page: 2, limit: OrdersCubit.pageSize))
          .thenAnswer((_) async => const Ok<List<Order>>([order2])),
      seed: () => OrdersState(status: OrdersStatus.success, orders: fullPage, page: 1),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.loadMore(),
      expect: () => [
        OrdersState(status: OrdersStatus.success, orders: fullPage, page: 1, isLoadingMore: true),
        OrdersState(
          status: OrdersStatus.success,
          orders: [...fullPage, order2],
          page: 2,
          hasReachedMax: true,
        ),
      ],
    );

    blocTest<OrdersCubit, OrdersState>(
      'does nothing when hasReachedMax',
      seed: () => const OrdersState(status: OrdersStatus.success, orders: [order1], page: 1, hasReachedMax: true),
      build: () => OrdersCubit(repository),
      act: (cubit) => cubit.loadMore(),
      expect: () => <OrdersState>[],
    );
  });
}
```

## Debounced Cubit — search_cubit_test.dart
```dart
blocTest<SearchCubit, SearchState>(
  'searches once after typing stops',
  setUp: () => when(() => repository.search('abc'))
      .thenAnswer((_) async => const Ok<List<Product>>([product])),
  build: () => SearchCubit(repository, debounce: Duration.zero),
  act: (cubit) => cubit
    ..queryChanged('a')
    ..queryChanged('ab')
    ..queryChanged('abc'),
  wait: const Duration(milliseconds: 10),
  expect: () => const [
    SearchState(query: 'a'),
    SearchState(query: 'ab'),
    SearchState(query: 'abc'),
    SearchState(query: 'abc', status: SearchStatus.loading),
    SearchState(query: 'abc', status: SearchStatus.success, results: [product]),
  ],
  verify: (_) => verify(() => repository.search('abc')).called(1),
);
```

## Mapper test — order_dto_test.dart
```dart
test('maps unknown status and missing fields safely', () {
  final dto = OrderDto.fromJson(const {'id': '7', 'status': 'refunded_v2'});

  final order = dto.toEntity();

  expect(order, const Order(id: '7', total: 0, status: OrderStatus.unknown));
});
```

## Repository test — order_repository_impl_test.dart
```dart
void main() {
  late MockOrderApi api;
  late OrderRepositoryImpl repository;

  setUp(() {
    api = MockOrderApi();
    repository = OrderRepositoryImpl(api);
  });

  test('returns NetworkFailure on connection error', () async {
    when(() => api.getOrders(page: 1, limit: 20)).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/orders'),
        type: DioExceptionType.connectionError,
      ),
    );

    final result = await repository.getOrders(page: 1);

    expect(result, isA<Err<List<Order>>>().having((e) => e.failure, 'failure', const NetworkFailure()));
  });

  test('returns UnauthorizedFailure on 401', () async {
    final options = RequestOptions(path: '/orders');
    when(() => api.getOrders(page: 1, limit: 20)).thenThrow(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 401),
      ),
    );

    final result = await repository.getOrders(page: 1);

    expect(result, isA<Err<List<Order>>>().having((e) => e.failure, 'failure', const UnauthorizedFailure()));
  });
}
```

## Widget test — orders_view_test.dart
```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

void main() {
  late MockOrdersCubit cubit;

  setUp(() => cubit = MockOrdersCubit());

  Future<void> pumpView(WidgetTester tester) => tester.pumpApp(
        BlocProvider<OrdersCubit>.value(value: cubit, child: const OrdersView()),
      );

  testWidgets('shows LoadingView on initial state', (tester) async {
    when(() => cubit.state).thenReturn(const OrdersState());
    await pumpView(tester);
    expect(find.byType(LoadingView), findsOneWidget);
  });

  testWidgets('shows EmptyView when there are no orders', (tester) async {
    when(() => cubit.state).thenReturn(const OrdersState(status: OrdersStatus.success));
    await pumpView(tester);
    expect(find.byType(EmptyView), findsOneWidget);
  });

  testWidgets('retry on ErrorView calls load', (tester) async {
    when(() => cubit.state).thenReturn(
      const OrdersState(status: OrdersStatus.failure, failure: NetworkFailure()),
    );
    when(() => cubit.load()).thenAnswer((_) async {});
    await pumpView(tester);

    await tester.tap(find.byKey(const Key('error_view_retry')));

    verify(() => cubit.load()).called(1);
  });

  testWidgets('shows snackbar when refresh fails over existing data', (tester) async {
    const loaded = OrdersState(status: OrdersStatus.success, orders: [order1], page: 1);
    whenListen(
      cubit,
      Stream.fromIterable([loaded.copyWith(failure: () => const TimeoutFailure())]),
      initialState: loaded,
    );
    await pumpView(tester);
    await tester.pump();

    expect(find.byType(SnackBar), findsOneWidget);
  });
}
```
(`ErrorView` should give its retry button `key: const Key('error_view_retry')`.)
