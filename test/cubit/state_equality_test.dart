import 'package:flutter_test/flutter_test.dart';
import 'package:huda/cubit/audios/audios_cubit.dart';
import 'package:huda/cubit/books/books_cubit.dart';

void main() {
  test('states of different types are never equal', () {
    expect(BooksInitial(), isNot(BooksLoading()));
    expect(BooksOfflineEmpty(), isNot(BooksOfflineLoading()));
    expect(AudiosInitial(), isNot(AudiosLoading()));
    expect(BooksLoading(), BooksLoading());
  });
}
