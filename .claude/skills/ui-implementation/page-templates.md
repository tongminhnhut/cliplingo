# Page / View templates

## presentation/pages/orders_page.dart
```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<OrdersCubit>()..load(),
      child: const OrdersView(),
    );
  }
}

class OrdersView extends StatelessWidget {
  const OrdersView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ordersTitle)),
      body: BlocConsumer<OrdersCubit, OrdersState>(
        // Snackbar only for errors that happen while data is already on screen.
        listenWhen: (previous, current) =>
            previous.failure != current.failure &&
            current.failure != null &&
            current.status == OrdersStatus.success,
        listener: (context, state) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.failure!.toMessage(context.l10n))));
        },
        builder: (context, state) => switch (state.status) {
          OrdersStatus.initial || OrdersStatus.loading when state.orders.isEmpty =>
            const LoadingView(),
          OrdersStatus.failure => ErrorView(
              message: state.failure?.toMessage(l10n) ?? l10n.errorGeneric,
              onRetry: () => context.read<OrdersCubit>().load(),
            ),
          _ when state.isEmpty => EmptyView(
              title: l10n.ordersEmptyTitle,
              actionLabel: l10n.commonRefresh,
              onAction: () => context.read<OrdersCubit>().load(),
            ),
          _ => RefreshIndicator(
              onRefresh: () => context.read<OrdersCubit>().load(),
              child: OrdersList(
                orders: state.orders,
                isLoadingMore: state.isLoadingMore,
                onEndReached: () => context.read<OrdersCubit>().loadMore(),
                onTap: (order) => context.push('/orders/${order.id}'),
              ),
            ),
        },
      ),
    );
  }
}
```

## presentation/widgets/orders_list.dart
```dart
class OrdersList extends StatefulWidget {
  const OrdersList({
    required this.orders,
    required this.isLoadingMore,
    required this.onEndReached,
    required this.onTap,
    super.key,
  });

  final List<Order> orders;
  final bool isLoadingMore;
  final VoidCallback onEndReached;
  final ValueChanged<Order> onTap;

  @override
  State<OrdersList> createState() => _OrdersListState();
}

class _OrdersListState extends State<OrdersList> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  void _onScroll() {
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 200) widget.onEndReached();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: _controller,
      physics: const AlwaysScrollableScrollPhysics(), // keeps pull-to-refresh working on short lists
      itemCount: widget.orders.length + (widget.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= widget.orders.length) {
          return const Padding(
            padding: EdgeInsets.all(Spacing.s16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final order = widget.orders[index];
        return OrderTile(key: ValueKey(order.id), order: order, onTap: () => widget.onTap(order));
      },
    );
  }
}
```
(`loadMore()` already ignores repeated calls, so calling it on every scroll event near the end is safe.)

## Form screen — login_page.dart (View part)
```dart
class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocListener<LoginCubit, LoginState>(
      listenWhen: (p, c) => p.status != c.status,
      listener: (context, state) {
        switch (state.status) {
          case FormStatus.success:
            context.go('/home');
          case FormStatus.failure:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.failure?.toMessage(l10n) ?? l10n.errorGeneric)),
            );
          case FormStatus.editing:
          case FormStatus.submitting:
            break;
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.loginTitle)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(Spacing.s16),
            children: const [
              _EmailField(),
              SizedBox(height: Spacing.s12),
              _PasswordField(),
              SizedBox(height: Spacing.s24),
              _SubmitButton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmailField extends StatelessWidget {
  const _EmailField();

  @override
  Widget build(BuildContext context) {
    final error = context.select((LoginCubit c) => c.state.emailError);
    final l10n = context.l10n;
    return TextField(
      key: const Key('login_email'),
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      onChanged: context.read<LoginCubit>().emailChanged,
      decoration: InputDecoration(
        labelText: l10n.loginEmailLabel,
        errorText: switch (error) {
          EmailError.empty => l10n.validationRequired,
          EmailError.invalid => l10n.validationEmailInvalid,
          null => null,
        },
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  const _PasswordField();

  @override
  Widget build(BuildContext context) {
    final error = context.select((LoginCubit c) => c.state.passwordError);
    final l10n = context.l10n;
    return TextField(
      key: const Key('login_password'),
      obscureText: true,
      autofillHints: const [AutofillHints.password],
      onChanged: context.read<LoginCubit>().passwordChanged,
      decoration: InputDecoration(
        labelText: l10n.loginPasswordLabel,
        errorText: switch (error) {
          PasswordError.empty => l10n.validationRequired,
          PasswordError.tooShort => l10n.validationPasswordTooShort(PasswordValidator.minLength),
          null => null,
        },
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  const _SubmitButton();

  @override
  Widget build(BuildContext context) {
    final isSubmitting = context.select((LoginCubit c) => c.state.isSubmitting);
    return FilledButton(
      key: const Key('login_submit'),
      onPressed: isSubmitting ? null : context.read<LoginCubit>().submit,
      child: isSubmitting
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(context.l10n.loginSubmit),
    );
  }
}
```

## Sealed-state screen
```dart
BlocBuilder<OrderDetailCubit, OrderDetailState>(
  builder: (context, state) => switch (state) {
    OrderDetailLoading() => const LoadingView(),
    OrderDetailError(:final failure) => ErrorView(
        message: failure.toMessage(context.l10n),
        onRetry: () => context.read<OrderDetailCubit>().load(),
      ),
    OrderDetailLoaded(:final order) => OrderDetailContent(order: order),
  },
)
```
