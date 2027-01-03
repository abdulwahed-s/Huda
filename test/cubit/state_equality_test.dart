import 'package:flutter_test/flutter_test.dart';
import 'package:huda/cubit/audios/audios_cubit.dart';
import 'package:huda/cubit/books/books_cubit.dart';

void main() {
  // A cubit skips an emit when the new state equals the current one, so two
  // kinds of state without fields must never compare equal.
  test('states of different types are never equal', () {
    expect(BooksInitial(), isNot(BooksLoading()));
    expect(BooksOfflineEmpty(), isNot(BooksOfflineLoading()));
    expect(AudiosInitial(), isNot(AudiosLoading()));
    expect(BooksLoading(), BooksLoading());
  });
}
