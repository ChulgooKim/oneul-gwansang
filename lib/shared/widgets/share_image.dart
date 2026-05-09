import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io' show File;

import '../models/face_reading.dart';
import '../models/user_profile.dart';
import '../services/fortune_service.dart' show DailyFortune;
import 'fortune_card.dart';

/// 공유용 PNG 한 장의 논리 사이즈 (정사각형). pixelRatio로 곱해 1080x1080 출력.
const double _shareLogicalSize = 540;
const double _sharePixelRatio = 2.0; // 540 * 2 = 1080

/// `FortuneCard(variant: sharePreview)`를 오프스크린에서 그려 PNG로 캡처한 뒤
/// 임시 파일로 저장하고 share sheet를 띄운다.
///
/// 화면 트리에 직접 붙이지 않기 때문에 `BuildOwner`/`PipelineOwner`로 manual
/// build/layout/paint 파이프라인을 굴린다. 사용자가 보는 UI를 가리지 않고
/// 결과 화면에서 그대로 호출 가능.
class FortuneShareService {
  Future<void> shareFortuneCard({
    required DailyFortune fortune,
    FaceReading? faceReading,
    UserProfile? profile,
    String shareText = '오늘의 운세 결과 공유! #오늘의관상',
  }) async {
    final bytes = await captureFortuneCardPng(
      fortune: fortune,
      faceReading: faceReading,
      profile: profile,
    );

    final dir = await getTemporaryDirectory();
    final filename =
        'fortune_${DateTime.now().millisecondsSinceEpoch}.png';
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
      ),
    );
  }

  /// 오프스크린에서 sharePreview variant를 1080x1080 PNG로 캡처.
  Future<Uint8List> captureFortuneCardPng({
    required DailyFortune fortune,
    FaceReading? faceReading,
    UserProfile? profile,
  }) async {
    return _renderWidgetToPng(
      MediaQuery(
        // 다이내믹 폰트/패딩 영향을 막기 위해 고정 MediaQuery로 감쌈.
        data: const MediaQueryData(size: Size(_shareLogicalSize, _shareLogicalSize)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Theme(
            data: ThemeData(
              brightness: Brightness.dark,
              useMaterial3: true,
              fontFamily: null,
            ),
            child: SizedBox(
              width: _shareLogicalSize,
              height: _shareLogicalSize,
              child: FortuneCard(
                fortune: fortune,
                faceReading: faceReading,
                profile: profile,
                variant: FortuneCardVariant.sharePreview,
              ),
            ),
          ),
        ),
      ),
      logicalSize: const Size(_shareLogicalSize, _shareLogicalSize),
      pixelRatio: _sharePixelRatio,
    );
  }
}

/// 위젯 트리를 화면에 붙이지 않고 PNG로 렌더한다.
///
/// Flutter의 `RepaintBoundary.toImage()`는 일반적으로 attached element가 필요해서,
/// 보이지 않는 위치에 띄우는 hack 대신 manual `BuildOwner` + `RenderView`를 굴린다.
Future<Uint8List> _renderWidgetToPng(
  Widget widget, {
  required Size logicalSize,
  required double pixelRatio,
}) async {
  final repaintBoundary = RenderRepaintBoundary();
  final platformDispatcher = WidgetsBinding.instance.platformDispatcher;
  final view = platformDispatcher.views.first;

  final renderView = RenderView(
    view: view,
    configuration: ViewConfiguration(
      physicalConstraints: BoxConstraints.tight(logicalSize * pixelRatio),
      logicalConstraints: BoxConstraints.tight(logicalSize),
      devicePixelRatio: pixelRatio,
    ),
    child: RenderPositionedBox(
      alignment: Alignment.center,
      child: repaintBoundary,
    ),
  );

  final pipelineOwner = PipelineOwner();
  final buildOwner = BuildOwner(focusManager: FocusManager());

  pipelineOwner.rootNode = renderView;
  renderView.prepareInitialFrame();

  final rootElement = RenderObjectToWidgetAdapter<RenderBox>(
    container: repaintBoundary,
    child: widget,
  ).attachToRenderTree(buildOwner);

  buildOwner.buildScope(rootElement);
  buildOwner.finalizeTree();

  pipelineOwner.flushLayout();
  pipelineOwner.flushCompositingBits();
  pipelineOwner.flushPaint();

  final ui.Image image = await repaintBoundary.toImage(pixelRatio: pixelRatio);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();

  if (byteData == null) {
    throw StateError('운세 카드 이미지 인코딩 실패');
  }
  return byteData.buffer.asUint8List();
}
