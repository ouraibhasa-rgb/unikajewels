import '../library/library_controller.dart';
import 'transfer_api.dart';

TransferApi createTransferService(LibraryController library, {String deviceName = 'RetroWheel', String? appDir}) => UnsupportedTransfer();
