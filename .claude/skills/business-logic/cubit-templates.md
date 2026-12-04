# Cubit + State templates

Imports of entities, `Result`, `Failure` and repositories are omitted for brevity. Cubits import `package:bloc/bloc.dart` (or `flutter_bloc`) and `package:equatable/equatable.dart` — never `material.dart`.

---

## 1. List with refresh + pagination — `OrdersCubit`

### presentation/cubit/orders_state.dart
```dart
part of 'orders_cubit.dart';

enum OrdersStatus { initial, loading, success, failure }

final class OrdersState extends Equatable {
  const OrdersState({
    this.status = OrdersStatus.initial,
    this.orders = const [],
    this.page = 0,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
    this.failure,
  });

  final OrdersStatus status;
  final List<Order> orders;
  final int page;
  final bool hasReachedMax;
  final bool isLoadingMore;

  /// Last error. With [OrdersStatus.failure] it replaces the screen;
  /// with [OrdersStatus.success] it is shown as a snackbar over existing data.
  final Failure? failure;

  bool get isEmpty => status == OrdersStatus.success && orders.isEmpty;

  OrdersState copyWith({
    OrdersStatus? status,
    List<Order>? orders,
    int? page,
    bool? hasReachedMax,
    bool? isLoadingMore,
    Failure? Function()? failure,
  }) {
    return OrdersState(
      status: status ?? this.status,
      orders: orders ?? this.orders,
      page: page ?? this.page,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [status, orders, page, hasReachedMax, isLoadingMore, failure];
}
```

### presentation/cubit/orders_cubit.dart
```dart
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

part 'orders_state.dart';

class OrdersCubit extends Cubit<OrdersState> {
  OrdersCubit(this._repository) : super(const OrdersState());

  static const pageSize = 20;
  final OrderRepository _repository;

  /// First load and pull-to-refresh. Existing orders stay visible while refreshing.
  Future<void> load() async {
    if (state.status == OrdersStatus.loading) return;
    emit(state.copyWith(status: OrdersStatus.loading, failure: () => null));

    final result = await _repository.getOrders(page: 1, limit: pageSize);
    if (isClosed) return;

    switch (result) {
      case Ok(value: final orders):
        emit(state.copyWith(
          status: OrdersStatus.success,
          orders: orders,
          page: 1,
          hasReachedMax: orders.length < pageSize,
        ));
      case Err(:final failure):
        emit(state.copyWith(
          // Keep showing old data if we have it; the UI shows a snackbar instead.
          status: state.orders.isEmpty ? OrdersStatus.failure : OrdersStatus.success,
          failure: () => failure,
        ));
    }
  }

  Future<void> loadMore() async {
    if (state.status != OrdersStatus.success || state.hasReachedMax || state.isLoadingMore) {
      return;
    }
    emit(state.copyWith(isLoadingMore: true, failure: () => null));

    final nextPage = state.page + 1;
    final result = await _repository.getOrders(page: nextPage, limit: pageSize);
    if (isClosed) return;

    switch (result) {
      case Ok(value: final more):
        emit(state.copyWith(
          orders: [...state.orders, ...more],
          page: nextPage,
          hasReachedMax: more.length < pageSize,
          isLoadingMore: false,
        ));
      case Err(:final failure):
        emit(state.copyWith(isLoadingMore: false, failure: () => failure));
    }
  }
}
```

---

## 2. Form with validation + submit — `LoginCubit`

### domain/validators.dart
```dart
enum EmailError { empty, invalid }

enum PasswordError { empty, tooShort }

abstract final class EmailValidator {
  static final _pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static EmailError? validate(String value) {
    final v = value.trim();
    if (v.isEmpty) return EmailError.empty;
    if (!_pattern.hasMatch(v)) return EmailError.invalid;
    return null;
  }
}

abstract final class PasswordValidator {
  static const minLength = 8;

  static PasswordError? validate(String value) {
    if (value.isEmpty) return PasswordError.empty;
    if (value.length < minLength) return PasswordError.tooShort;
    return null;
  }
}
```

### presentation/cubit/login_state.dart
```dart
part of 'login_cubit.dart';

enum FormStatus { editing, submitting, success, failure }

final class LoginState extends Equatable {
  const LoginState({
    this.email = '',
    this.password = '',
    this.emailError,
    this.passwordError,
    this.status = FormStatus.editing,
    this.failure,
  });

  final String email;
  final String password;
  final EmailError? emailError;
  final PasswordError? passwordError;
  final FormStatus status;
  final Failure? failure;

  bool get isSubmitting => status == FormStatus.submitting;

  LoginState copyWith({
    String? email,
    String? password,
    EmailError? Function()? emailError,
    PasswordError? Function()? passwordError,
    FormStatus? status,
    Failure? Function()? failure,
  }) {
    return LoginState(
      email: email ?? this.email,
      password: password ?? this.password,
      emailError: emailError != null ? emailError() : this.emailError,
      passwordError: passwordError != null ? passwordError() : this.passwordError,
      status: status ?? this.status,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => [email, password, emailError, passwordError, status, failure];
}
```

### presentation/cubit/login_cubit.dart
```dart
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

part 'login_state.dart';

class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._auth) : super(const LoginState());

  final AuthRepository _auth;

  // Re-validate on change only if an error is already shown, so errors clear as the user fixes them.
  void emailChanged(String value) => emit(state.copyWith(
        email: value,
        emailError: () => state.emailError == null ? null : EmailValidator.validate(value),
        status: FormStatus.editing,
        failure: () => null,
      ));

  void passwordChanged(String value) => emit(state.copyWith(
        password: value,
        passwordError: () => state.passwordError == null ? null : PasswordValidator.validate(value),
        status: FormStatus.editing,
        failure: () => null,
      ));

  Future<void> submit() async {
    if (state.isSubmitting) return;

    final emailError = EmailValidator.validate(state.email);
    final passwordError = PasswordValidator.validate(state.password);
    if (emailError != null || passwordError != null) {
      emit(state.copyWith(emailError: () => emailError, passwordError: () => passwordError));
      return;
    }

    emit(state.copyWith(status: FormStatus.submitting, failure: () => null));
    final result = await _auth.login(email: state.email.trim(), password: state.password);
    if (isClosed) return;

    switch (result) {
      case Ok():
        emit(state.copyWith(status: FormStatus.success));
      case Err(:final failure):
        emit(state.copyWith(status: FormStatus.failure, failure: () => failure));
    }
  }
}
```
UI navigates in a `BlocListener` with `listenWhen: (p, c) => p.status != c.status && c.status == FormStatus.success`.

---

## 3. Load-once detail with sealed states — `OrderDetailCubit`

```dart
// order_detail_state.dart
part of 'order_detail_cubit.dart';

sealed class OrderDetailState extends Equatable {
  const OrderDetailState();

  @override
  List<Object?> get props => [];
}

final class OrderDetailLoading extends OrderDetailState {
  const OrderDetailLoading();
}

final class OrderDetailLoaded extends OrderDetailState {
  const OrderDetailLoaded(this.order);
  final Order order;

  @override
  List<Object?> get props => [order];
}

final class OrderDetailError extends OrderDetailState {
  const OrderDetailError(this.failure);
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
```
```dart
// order_detail_cubit.dart
class OrderDetailCubit extends Cubit<OrderDetailState> {
  OrderDetailCubit(this._repository, {required this.orderId}) : super(const OrderDetailLoading());

  final OrderRepository _repository;
  final String orderId;

  Future<void> load() async {
    emit(const OrderDetailLoading());
    final result = await _repository.getOrder(orderId);
    if (isClosed) return;
    emit(switch (result) {
      Ok(value: final order) => OrderDetailLoaded(order),
      Err(:final failure) => OrderDetailError(failure),
    });
  }
}
```
DI: `getIt.registerFactoryParam<OrderDetailCubit, String, void>((id, _) => OrderDetailCubit(getIt(), orderId: id));`
Page: `BlocProvider(create: (_) => getIt<OrderDetailCubit>(param1: id)..load(), ...)`.

---

## 4. Search with debounce and stale-response guard — `SearchCubit`

```dart
import 'dart:async';

enum SearchStatus { idle, loading, success, failure }

final class SearchState extends Equatable {
  const SearchState({
    this.query = '',
    this.results = const [],
    this.status = SearchStatus.idle,
    this.failure,
  });

  final String query;
  final List<Product> results;
  final SearchStatus status;
  final Failure? failure;

  SearchState copyWith({
    String? query,
    List<Product>? results,
    SearchStatus? status,
    Failure? Function()? failure,
  }) =>
      SearchState(
        query: query ?? this.query,
        results: results ?? this.results,
        status: status ?? this.status,
        failure: failure != null ? failure() : this.failure,
      );

  @override
  List<Object?> get props => [query, results, status, failure];
}

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository, {this.debounce = const Duration(milliseconds: 300)})
      : super(const SearchState());

  final ProductRepository _repository;
  final Duration debounce;
  Timer? _timer;

  void queryChanged(String input) {
    final query = input.trim();
    _timer?.cancel();
    if (query.isEmpty) {
      emit(const SearchState());
      return;
    }
    emit(state.copyWith(query: query));
    _timer = Timer(debounce, () => _search(query));
  }

  Future<void> _search(String query) async {
    emit(state.copyWith(status: SearchStatus.loading, failure: () => null));
    final result = await _repository.search(query);
    if (isClosed || query != state.query) return; // drop stale responses

    switch (result) {
      case Ok(value: final products):
        emit(state.copyWith(status: SearchStatus.success, results: products));
      case Err(:final failure):
        emit(state.copyWith(status: SearchStatus.failure, failure: () => failure));
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
```

---

## 5. Value from a repository stream — `CartBadgeCubit`

```dart
import 'dart:async';

class CartBadgeCubit extends Cubit<int> {
  CartBadgeCubit(CartRepository repository) : super(0) {
    _subscription = repository.watchItemCount().listen(emit);
  }

  late final StreamSubscription<int> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
```
