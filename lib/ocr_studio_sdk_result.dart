import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'ffi/ocr_bindings_generated.dart';
import 'ffi/native_library.dart';
import 'ocr_studio_sdk_image.dart';
import 'utils.dart';

/// Native `ocrstudio::OCRStudioSDKResult`, borrowed from a session.
///
/// Valid while the owning `OCRStudioSDKSession` is alive. [dispose] only
/// releases the reference box; the native result belongs to the session.
final class OCRStudioSDKResult {
  OCRStudioSDKResult._(this._box);

  final Pointer<COCRStudioSDKResult> _box;

  /// `ResultGetRef`.
  OCRStudioSDKResultRef getRef() {
    final out = calloc<COCRStudioSDKResultRef>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKResultGetRef(_box, out, err));
      return OCRStudioSDKResultRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// `ResultDestroy`.
  void dispose() {
    try {
      Utils.run((err) => bindings.COCRStudioSDKResultDestroy(_box, err));
    } finally {
      calloc.free(_box);
    }
  }
}

/// Borrowed `COCRStudioSDKResultRef` (e.g. from [OCRStudioSDKSession.currentResult]).
/// No native destroy — belongs to the session until the next process call.
final class OCRStudioSDKResultRef {
  /// Wraps a native `COCRStudioSDKResultRef`.
  OCRStudioSDKResultRef(this._h);

  final COCRStudioSDKResultRef _h;

  COCRStudioSDKResultRef get handle => _h;

  /// `ResultSerialize`.
  String serialize() => Utils.runOwnedString(
    (out, err) => bindings.COCRStudioSDKResultSerialize(_h, out, err),
  );

  int get targetsCount => Utils.runInt(
    (out, err) => bindings.COCRStudioSDKResultTargetsCount(_h, out, err),
  );

  /// Native flag: every stored target can be considered final.
  /// It is also `true` for a result with no targets.
  bool get allTargetsFinal =>
      Utils.runInt(
        (out, err) => bindings.COCRStudioSDKResultAllTargetsFinal(_h, out, err),
      ) ==
      1;

  /// Borrowed target by 0-based index. Valid while this result is alive.
  /// Caller must dispose the returned object.
  OCRStudioSDKTargetRef targetByIndex(int index) {
    final out = calloc<COCRStudioSDKTargetRef>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKResultTargetByIndex(_h, index, out, err),
      );
      return OCRStudioSDKTargetRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// `ResultDeepCopy` → owned [OCRStudioSDKResult]. Caller must dispose it.
  OCRStudioSDKResult deepCopy() {
    final box = calloc<COCRStudioSDKResult>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKResultDeepCopy(_h, box, err));
      return OCRStudioSDKResult._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }
}

/// Borrowed `COCRStudioSDKTargetRef`. No native destroy.
final class OCRStudioSDKTargetRef {
  /// Wraps a native `COCRStudioSDKTargetRef`.
  OCRStudioSDKTargetRef(this._h);

  final COCRStudioSDKTargetRef _h;

  COCRStudioSDKTargetRef get handle => _h;

  /// `TargetDescription`.
  String description() => Utils.runString(
    (out, err) => bindings.COCRStudioSDKTargetDescription(_h, out, err),
  );

  /// `true` when the SDK finished this target.
  bool get isFinal =>
      Utils.runInt(
        (out, err) => bindings.COCRStudioSDKTargetIsFinal(_h, out, err),
      ) ==
      1;

  int itemsCountByType(String type) => Utils.withString(
    type,
    (typePointer) => Utils.runInt(
      (out, err) => bindings.COCRStudioSDKTargetItemsCountByType(
        _h,
        typePointer,
        out,
        err,
      ),
    ),
  );

  bool hasItem(String type, String name) => Utils.withString(
    type,
    (typePointer) => Utils.withString(
      name,
      (namePointer) =>
          Utils.runInt(
            (out, err) => bindings.COCRStudioSDKTargetHasItem(
              _h,
              typePointer,
              namePointer,
              out,
              err,
            ),
          ) ==
          1,
    ),
  );

  /// `TargetItem` → [OCRStudioSDKItemRef].
  OCRStudioSDKItemRef item(String type, String name) {
    final out = calloc<COCRStudioSDKItemRef>();
    try {
      Utils.withString(
        type,
        (typePointer) => Utils.withString(
          name,
          (namePointer) => Utils.run(
            (err) => bindings.COCRStudioSDKTargetItem(
              _h,
              typePointer,
              namePointer,
              out,
              err,
            ),
          ),
        ),
      );
      return OCRStudioSDKItemRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// Caller must dispose the returned object.
  OCRStudioSDKItemIterator itemsBegin(String type) =>
      _iterator(bindings.COCRStudioSDKTargetItemsBegin, type);

  /// Caller must dispose the returned object.
  OCRStudioSDKItemIterator itemsEnd(String type) =>
      _iterator(bindings.COCRStudioSDKTargetItemsEnd, type);

  OCRStudioSDKItemIterator _iterator(
    int Function(
      COCRStudioSDKTargetRef,
      Pointer<COCRStudioSDKItemIterator>,
      Pointer<Char>,
      Pointer<COCRStudioSDKErrorMessage>,
    )
    fn,
    String type,
  ) {
    final box = calloc<COCRStudioSDKItemIterator>();
    try {
      Utils.withString(
        type,
        (typePointer) => Utils.run((err) => fn(_h, box, typePointer, err)),
      );
      return OCRStudioSDKItemIterator(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }
}

/// Owned native `COCRStudioSDKItem` (`ItemDeepCopy` / `ItemDestroy`).
final class OCRStudioSDKItem {
  OCRStudioSDKItem._(this._box);

  final Pointer<COCRStudioSDKItem> _box;

  /// `ItemGetRef`.
  OCRStudioSDKItemRef getRef() {
    final out = calloc<COCRStudioSDKItemRef>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemGetRef(_box, out, err));
      return OCRStudioSDKItemRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// `ItemDestroy`.
  void dispose() {
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemDestroy(_box, err));
    } finally {
      calloc.free(_box);
    }
  }
}

/// Borrowed `COCRStudioSDKItemRef`. No native destroy.
final class OCRStudioSDKItemRef {
  /// Wraps a native `COCRStudioSDKItemRef`.
  OCRStudioSDKItemRef(this._h);

  final COCRStudioSDKItemRef _h;

  COCRStudioSDKItemRef get handle => _h;

  String get type => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemType(_h, out, err),
  );

  String get name => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemName(_h, out, err),
  );

  String get value => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemValue(_h, out, err),
  );

  /// JSON map of the item attributes.
  String get attributes => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemAttributes(_h, out, err),
  );

  /// JSON description of the item.
  String get description => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemDescription(_h, out, err),
  );

  /// Confidence in the range `[0.0, 1.0]`.
  double get confidence {
    final out = calloc<Double>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemConfidence(_h, out, err));
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  bool get accepted =>
      Utils.runInt(
        (out, err) => bindings.COCRStudioSDKItemAccepted(_h, out, err),
      ) ==
      1;

  bool get hasImage =>
      Utils.runInt(
        (out, err) => bindings.COCRStudioSDKItemHasImage(_h, out, err),
      ) ==
      1;

  /// `ItemImage` → [OCRStudioSDKImageRef] (borrowed from the item).
  OCRStudioSDKImage image() {
    final out = calloc<COCRStudioSDKImageRef>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemImage(_h, out, err));
      return OCRStudioSDKImage(out);
    } finally {
      calloc.free(out);
    }
  }

  /// `ItemDeepCopy` → owned [OCRStudioSDKItem]. Caller must dispose it.
  OCRStudioSDKItem deepCopy() {
    final box = calloc<COCRStudioSDKItem>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemDeepCopy(_h, box, err));
      return OCRStudioSDKItem._(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }
}

/// Owned `COCRStudioSDKItemIterator` (`ItemIteratorDestroy`).
final class OCRStudioSDKItemIterator {
  /// Wraps a native iterator pointer box (from `ItemsBegin` / `Next` / …).
  OCRStudioSDKItemIterator(this._box);

  final Pointer<COCRStudioSDKItemIterator> _box;
  COCRStudioSDKItemIterator get _h => _box.value;

  /// Advances the iterator to the next item.
  void step() =>
      Utils.run((err) => bindings.COCRStudioSDKItemIteratorStep(_h, err));

  /// `ItemIteratorNext` → new owned iterator. Caller must dispose it.
  OCRStudioSDKItemIterator next() {
    final box = calloc<COCRStudioSDKItemIterator>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKItemIteratorNext(_h, box, err),
      );
      return OCRStudioSDKItemIterator(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ItemIteratorCopy` → new owned iterator. Caller must dispose it.
  OCRStudioSDKItemIterator copy() {
    final box = calloc<COCRStudioSDKItemIterator>();
    try {
      Utils.run(
        (err) => bindings.COCRStudioSDKItemIteratorCopy(_h, box, err),
      );
      return OCRStudioSDKItemIterator(box);
    } catch (_) {
      calloc.free(box);
      rethrow;
    }
  }

  /// `ItemIteratorAssign`.
  void assign(OCRStudioSDKItemIterator other) => Utils.run(
    (err) => bindings.COCRStudioSDKItemIteratorAssign(_h, other._h, err),
  );

  /// `ItemIteratorIsEqual`.
  bool isEqual(OCRStudioSDKItemIterator other) =>
      Utils.runInt(
        (out, err) =>
            bindings.COCRStudioSDKItemIteratorIsEqual(_h, other._h, out, err),
      ) ==
      1;

  /// Key of the item the iterator points to.
  String get key => Utils.runString(
    (out, err) => bindings.COCRStudioSDKItemIteratorKey(_h, out, err),
  );

  /// `ItemIteratorItem` → [OCRStudioSDKItemRef].
  OCRStudioSDKItemRef item() {
    final out = calloc<COCRStudioSDKItemRef>();
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemIteratorItem(_h, out, err));
      return OCRStudioSDKItemRef(out.value);
    } finally {
      calloc.free(out);
    }
  }

  /// Releases the native iterator object.
  void dispose() {
    try {
      Utils.run((err) => bindings.COCRStudioSDKItemIteratorDestroy(_box, err));
    } finally {
      calloc.free(_box);
    }
  }
}
