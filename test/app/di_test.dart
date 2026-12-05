import 'package:cliplingo/app/di.dart';
import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/features/clip_import/data/datasources/clip_picker_source.dart';
import 'package:cliplingo/features/clip_import/data/repositories/clip_import_repository_impl.dart';
import 'package:cliplingo/features/clip_import/domain/repositories/clip_import_repository.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(
    () => configureDependencies(
      const AppConfig(baseUrl: '', flavor: 'test'),
    ),
  );

  tearDown(getIt.reset);

  test('registers AppConfig', () {
    expect(getIt<AppConfig>().flavor, 'test');
  });

  test('ClipPickerSource and ClipImportRepository are singletons', () {
    expect(getIt<ClipPickerSource>(), same(getIt<ClipPickerSource>()));
    expect(getIt<ClipImportRepository>(), isA<ClipImportRepositoryImpl>());
    expect(
      getIt<ClipImportRepository>(),
      same(getIt<ClipImportRepository>()),
    );
  });

  test('ClipImportCubit is a factory with initial state', () async {
    final first = getIt<ClipImportCubit>();
    final second = getIt<ClipImportCubit>();

    expect(first, isNot(same(second)));
    expect(first.state, const ClipImportState());

    await first.close();
    await second.close();
  });
}
