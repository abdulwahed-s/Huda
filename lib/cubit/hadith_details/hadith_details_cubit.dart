import 'package:bloc/bloc.dart';
import 'package:huda/data/api/details_services.dart';
import 'package:huda/data/models/hadith_details_model.dart';
import 'package:huda/data/repository/details_repository.dart';
import 'package:meta/meta.dart';
import 'package:huda/core/mixins/safe_emit.dart';

part 'hadith_details_state.dart';

class HadithDetailsCubit extends Cubit<HadithDetailsState> with SafeEmit<HadithDetailsState> {
  HadithDetailsCubit() : super(HadithDetailsInitial());

  final DetailsRepository detailsRepository =
      DetailsRepository(detailsServices: DetailsServices());

  Future<void> fetchHadithDetails(
      String chapterNumber, String bookName, int pageNumber) async {
    emit(HadithDetailsLoading());
    try {
      final hadithDetail = await detailsRepository.getHadithDetails(
          chapterNumber, bookName, pageNumber);
      emit(HadithDetailsLoaded(hadithDetail));
    } catch (e) {
      emit(HadithDetailsError(e.toString()));
    }
  }
}
