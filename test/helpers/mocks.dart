import 'package:bloc_test/bloc_test.dart';
import 'package:cliplingo/features/clip_import/data/datasources/clip_picker_source.dart';
import 'package:cliplingo/features/clip_import/domain/repositories/clip_import_repository.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:mocktail/mocktail.dart';

// Shared mocks. Add new ones here instead of redeclaring them per file.

class MockClipPickerSource extends Mock implements ClipPickerSource {}

class MockClipImportRepository extends Mock implements ClipImportRepository {}

class MockClipImportCubit extends MockCubit<ClipImportState>
    implements ClipImportCubit {}
