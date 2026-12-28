import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import 'storage_service.dart';

const _imageExt = {'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'};
bool isImagePath(String path) => _imageExt.contains(p.extension(path).replaceFirst('.', '').toLowerCase());
bool isPdfPath(String path) => p.extension(path).toLowerCase() == '.pdf';

/// Re-encodes an image as a JPEG no larger than [maxSide] px.
/// Returns (jpegBytes, width, height). Runs in a background isolate.
Future<(Uint8List, int, int)?> _toJpeg(Uint8List bytes, {int maxSide = 2000, int quality = 85}) {
  return Isolate.run(() {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var im = img.bakeOrientation(decoded);
    if (im.width > maxSide || im.height > maxSide) {
      im = im.width >= im.height ? img.copyResize(im, width: maxSide) : img.copyResize(im, height: maxSide);
    }
    return (img.encodeJpg(im, quality: quality), im.width, im.height);
  });
}

Future<(Uint8List, int, int)?> _imageToJpeg(String path, {int maxSide = 2000, int quality = 85}) async {
  final bytes = await File(path).readAsBytes();
  final jpeg = await _toJpeg(bytes, maxSide: maxSide, quality: quality);
  if (jpeg != null) return jpeg;
  try {
    // The image package can't read HEIC; the phone can.
    final frame = await (await ui.instantiateImageCodec(bytes)).getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    return await _toJpeg(png!.buffer.asUint8List(), maxSide: maxSide, quality: quality);
  } catch (_) {
    return null;
  }
}

/// Pickers, PDF tools, sharing and export. Stateless.
class FileService {
  static const _uuid = Uuid();
  final _picker = ImagePicker();

  bool get canUseCamera => Platform.isAndroid || Platform.isIOS;

  Future<List<XFile>> pickFiles({bool imagesOnly = false, bool pdfOnly = false, bool zipOnly = false}) async {
    final files = await FilePicker.pickFiles(
      type: imagesOnly ? FileType.image : (pdfOnly || zipOnly ? FileType.custom : FileType.any),
      allowedExtensions: pdfOnly ? ['pdf'] : (zipOnly ? ['zip'] : null),
    );
    return files.map((f) => f.xFile).toList();
  }

  Future<XFile?> takePhoto() => _picker.pickImage(source: ImageSource.camera, imageQuality: 90, maxWidth: 2400);

  /// The photo taken when Android closed the app behind the camera. Handed over once, and not always at the first ask:
  /// image_picker stores it only after the restarted app is already running.
  Future<List<XFile>> lostPhotos() async {
    for (var i = 0; i < 10; i++) {
      final lost = await _picker.retrieveLostData();
      if (!lost.isEmpty) return lost.files ?? const [];
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return const [];
  }

  // The replacement returns a content:// address on Android; the vault is a real folder path.
  Future<String?> pickFolder(String title) =>
      FilePicker.getDirectoryPath(dialogTitle: title); // ignore: deprecated_member_use

  Future<Directory> _tempRoot() async => Directory(p.join((await getTemporaryDirectory()).path, 'docvault'));

  /// Copies made for sharing, zipping and PDF work hold real documents, so none should outlive a session.
  Future<void> clearTemp() async {
    final dir = await _tempRoot();
    if (await dir.exists()) await dir.delete(recursive: true);
    // image_picker leaves every photo it took straight in the app's cache folder. (On a computer that folder is shared.)
    if (canUseCamera && await dir.parent.exists()) {
      await for (final f in dir.parent.list()) {
        if (f is File && p.extension(f.path) == '.jpg') await f.delete();
      }
    }
    if (Platform.isAndroid || Platform.isIOS) await FilePicker.clearTemporaryFiles();
  }

  Future<String> tempPath(String fileName) async {
    final dir = Directory(p.join((await _tempRoot()).path, _uuid.v4()));
    await dir.create(recursive: true);
    return p.join(dir.path, fileName);
  }

  /// Copies a picked file to a temp path so we always work with a real file.
  Future<String> materialize(XFile f) async {
    final out = await tempPath(f.name.isEmpty ? 'file' : f.name);
    await f.saveTo(out);
    return out;
  }

  Future<int> pageCount(String path) async {
    if (!isPdfPath(path)) return 1;
    try {
      final doc = await PdfDocument.openFile(path);
      final n = doc.pages.length;
      await doc.dispose();
      return n;
    } catch (_) {
      return 1;
    }
  }

  /// Combines images and PDFs (in order) into a single PDF at [outPath].
  /// PDF pages are copied as-is, so text stays sharp and selectable.
  Future<String> combineToPdf(List<String> inputs, String outPath) async {
    await pdfrxFlutterInitialize();
    final opened = <PdfDocument>[];
    try {
      final pages = <PdfPage>[];
      for (final path in inputs) {
        PdfDocument doc;
        if (isPdfPath(path)) {
          doc = await PdfDocument.openFile(path);
        } else {
          final jpeg = await _imageToJpeg(path);
          if (jpeg == null) throw FormatException('Could not read image ${p.basename(path)}');
          final (bytes, w, h) = jpeg;
          // Fit to A4 width (595pt) keeping the aspect ratio.
          doc = await PdfDocument.createFromJpegData(
            bytes,
            width: 595,
            height: 595 * h / w,
            sourceName: 'img-${_uuid.v4()}',
          );
        }
        opened.add(doc);
        pages.addAll(doc.pages);
      }
      final out = await PdfDocument.createNew(sourceName: 'out-${_uuid.v4()}');
      opened.add(out);
      out.pages = pages;
      await File(outPath).writeAsBytes(await out.encodePdf(), flush: true);
      return outPath;
    } finally {
      for (final d in opened) {
        await d.dispose();
      }
    }
  }

  /// Picked photos/PDFs -> one PDF called [name]. Returns its temp path.
  Future<String> combinePicked(List<XFile> picked, String name) async {
    final paths = [for (final f in picked) await materialize(f)];
    return combineToPdf(paths, await tempPath('${StorageService.sanitize(name)}.pdf'));
  }

  /// Copies the chosen 1-based [pageNumbers] of a PDF into a new PDF.
  Future<String> extractPages(String pdfPath, List<int> pageNumbers, String outPath) async {
    await pdfrxFlutterInitialize();
    final src = await PdfDocument.openFile(pdfPath);
    final out = await PdfDocument.createNew(sourceName: 'extract-${_uuid.v4()}');
    try {
      out.pages = [for (final n in pageNumbers) src.pages[n - 1]];
      await File(outPath).writeAsBytes(await out.encodePdf(), flush: true);
      return outPath;
    } finally {
      await out.dispose();
      await src.dispose();
    }
  }

  /// Smaller JPEG copy for sharing. Returns the new path.
  Future<String> compressImage(String path, {int quality = 70, int maxSide = 1600}) async {
    final jpeg = await _imageToJpeg(path, maxSide: maxSide, quality: quality);
    if (jpeg == null) throw FormatException('Could not read image ${p.basename(path)}');
    final out = await tempPath('${p.basenameWithoutExtension(path)} (small).jpg');
    await File(out).writeAsBytes(jpeg.$1, flush: true);
    return out;
  }

  Future<void> share(List<String> paths, {String? text}) async {
    await SharePlus.instance.share(ShareParams(files: paths.map(XFile.new).toList(), text: text));
  }

  /// Lets the person choose where to save a copy (Downloads, Drive, ...).
  /// Returns false when they cancel.
  Future<bool> saveCopy(String path, {String? fileName}) async {
    final name = fileName ?? p.basename(path);
    final mimeType = isPdfPath(path)
        ? 'application/pdf'
        : (p.extension(path) == '.zip' ? 'application/zip' : 'application/octet-stream');
    // Streamed where possible: a backup zip can be bigger than the memory the app is allowed.
    final uri = FilePicker.supportsSaveFileFromStream
        ? await FilePicker.saveFileFromStream(
            fileName: name,
            data: File(path).openRead().cast<Uint8List>(),
            mimeType: mimeType,
          )
        : await FilePicker.saveFile(fileName: name, bytes: await File(path).readAsBytes(), mimeType: mimeType);
    return uri != null;
  }

  // Zipping a whole vault takes seconds: off the UI thread, so the spinner keeps turning.
  Future<String> zipFiles(Map<String, String> pathToName, String outPath) => Isolate.run(() async {
    final enc = ZipFileEncoder()..create(outPath);
    for (final e in pathToName.entries) {
      await enc.addFile(File(e.key), e.value);
    }
    await enc.close();
    return outPath;
  });

  Future<String> zipFolder(String dir, String outPath) => Isolate.run(() async {
    final enc = ZipFileEncoder()..create(outPath);
    await enc.addDirectory(Directory(dir), includeDirName: true);
    await enc.close();
    return outPath;
  });

  Future<void> unzip(String zipPath, String outDir) => Isolate.run(() async {
    await extractFileToDisk(zipPath, outDir, verify: true, throwOnError: false);
    final out = Directory(outDir);
    if (!await out.exists()) return;
    // DocVault never makes links, and one from a backup could lead a later delete anywhere on the phone.
    for (final link in out.listSync(recursive: true, followLinks: false).whereType<Link>()) {
      link.deleteSync();
    }
  });

  /// Opens with the system's default app. Returns an error message or null.
  Future<String?> openExternal(String path) async {
    final r = await OpenFilex.open(path);
    return r.type == ResultType.done ? null : r.message;
  }
}
