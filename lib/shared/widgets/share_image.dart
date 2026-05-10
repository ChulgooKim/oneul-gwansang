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

/// 공유용 PNG 논리 사이즈. 9:16 (Instagram Story·KakaoTalk·X 호환) 비율로
/// 풀 콘텐츠(관상 카테고리·설명·운세 본문·점수)가 잘림 없이 모두 들어가게.
const double _shareLogicalWidth = 540;
const double _shareLogicalHeight = 960; // 9:16 ratio
const double _sharePixelRatio = 2.0; // → 1080×1920 PNG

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
    bool hideDailyFortune = false,
    String shareText = '오늘의 운세 결과 공유! #오늘의관상',
  }) async {
    final bytes = await captureFortuneCardPng(
      fortune: fortune,
      faceReading: faceReading,
      profile: profile,
      hideDailyFortune: hideDailyFortune,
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

  /// 오프스크린에서 sharePreview variant를 1080x1920 PNG로 캡처.
  Future<Uint8List> captureFortuneCardPng({
    required DailyFortune fortune,
    FaceReading? faceReading,
    UserProfile? profile,
    bool hideDailyFortune = false,
  }) async {
    const size = Size(_shareLogicalWidth, _shareLogicalHeight);
    return _renderWidgetToPng(
      MediaQuery(
        data: const MediaQueryData(size: size),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Theme(
            data: ThemeData(
              brightness: Brightness.dark,
              useMaterial3: true,
              fontFamily: null,
            ),
            child: SizedBox(
              width: _shareLogicalWidth,
              height: _shareLogicalHeight,
              child: FortuneCard(
                fortune: fortune,
                faceReading: faceReading,
                profile: profile,
                variant: FortuneCardVariant.sharePreview,
                hideDailyFortune: hideDailyFortune,
              ),
            ),
          ),
        ),
      ),
      logicalSize: size,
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
