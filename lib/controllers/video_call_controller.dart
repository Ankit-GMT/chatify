// import 'dart:async';
// import 'package:chatify/Screens/main_screen.dart';
// import 'package:chatify/constants/apis.dart';
// import 'package:chatify/controllers/message_controller.dart';
// import 'package:chatify/services/notification_service.dart';
// import 'package:chatify/sound_manager.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
// import 'package:get/get.dart';
// import 'package:agora_rtc_engine/agora_rtc_engine.dart';
// import 'package:get_storage/get_storage.dart';
//
// class VideoCallController extends GetxController {
//   final String channelId;
//   final String token;
//   final String callerId;
//   final String receiverId;
//   final String name;
//
//   VideoCallController({
//     required this.channelId,
//     required this.token,
//     required this.callerId,
//     required this.receiverId,
//     required this.name,
//   });
//
//   late RtcEngine _engine;
//   int? remoteUid;
//   // final profileController = Get.find<ProfileController>();
//   final messageController = Get.put(MessageController());
//
//   // State variables
//   var isMuted = false.obs;
//   var isVideoOff = false.obs;
//   var isRemoteVideoOff = false.obs;
//   var localUserJoined = false.obs;
//   var isConnected = false.obs;
//   var callDuration = Duration.zero.obs;
//   var showControls = true.obs;
//   var isLocalMain = false.obs;
//   RxDouble localVideoX = 20.0.obs;
//   RxDouble localVideoY = 50.0.obs;
//
//   Timer? _timer;
//   Timer? _hideTimer;
//   final callUIState = CallUIState.calling.obs;
//   final box = GetStorage();
//
//
//   @override
//   void onInit() {
//     super.onInit();
//     SoundManager().playOutgoing();
//     _initAgora();
//   }
//
//   Future<void> _initAgora() async {
//     _engine = createAgoraRtcEngine();
//     await _engine.initialize(
//       const RtcEngineContext(
//         appId: appId,
//         channelProfile: ChannelProfileType.channelProfileCommunication,
//       ),
//     );
//     await _engine.enableVideo();
//     await _engine.startPreview();
//
//     _engine.registerEventHandler(
//       RtcEngineEventHandler(
//         onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
//           localUserJoined.value = true;
//         },
//         onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
//           this.remoteUid = remoteUid;
//           isRemoteVideoOff.value = false;
//           isConnected.value = true;
//           callUIState.value = CallUIState.connected;
//           SoundManager().stop();
//           _startTimer();
//         },
//         onUserOffline: (RtcConnection connection, int remoteUid,
//             UserOfflineReasonType reason) {
//           if (this.remoteUid == remoteUid) {
//             this.remoteUid = null;
//             isRemoteVideoOff.value = false;
//           }
//           endCallForBoth();
//         },
//         onUserMuteVideo: (RtcConnection connection, int remoteUid, bool muted) {
//           if (this.remoteUid == remoteUid) {
//             isRemoteVideoOff.value = muted;
//           }
//         },
//       ),
//     );
//
//     await _engine.joinChannel(
//       token: token,
//       channelId: channelId,
//       options: const ChannelMediaOptions(
//         autoSubscribeVideo: true,
//         autoSubscribeAudio: true,
//         publishCameraTrack: true,
//         publishMicrophoneTrack: true,
//         clientRoleType: ClientRoleType.clientRoleBroadcaster,
//       ),
//       uid: box.read("userId"),
//     );
//   }
//
//   void swapVideos() {
//     isLocalMain.value = !isLocalMain.value;
//   }
//
//   void toggleMute() async {
//     isMuted.value = !isMuted.value;
//     await _engine.muteLocalAudioStream(isMuted.value);
//   }
//
//   void toggleVideo() async {
//     isVideoOff.value = !isVideoOff.value;
//     await _engine.updateChannelMediaOptions(
//       ChannelMediaOptions(publishCameraTrack: !isVideoOff.value),
//     );
//   }
//
//   void switchCamera() async => await _engine.switchCamera();
//
//   void _startTimer() {
//     _timer?.cancel();
//     _timer = Timer.periodic(const Duration(seconds: 1), (_) {
//       callDuration.value = callDuration.value + const Duration(seconds: 1);
//     });
//   }
//
//   String formatDuration(Duration d) {
//     String two(int n) => n.toString().padLeft(2, '0');
//     return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
//   }
//
//   void startHideTimer() {
//     _hideTimer?.cancel();
//     _hideTimer = Timer(const Duration(seconds: 4), () {
//       showControls.value = false;
//     });
//   }
//
//   void toggleControls() {
//     showControls.value = !showControls.value;
//     if (showControls.value) startHideTimer();
//   }
//
//   Future<void> endCallForBoth() async {
//     _timer?.cancel();
//     await messageController.endCall(
//       channelId: channelId,
//       // callerId: callerId,
//       // receiverId: receiverId,
//       endReason: 'call_end'
//     );
//     await _engine.leaveChannel();
//     await _engine.release();
//     FlutterCallkitIncoming.endAllCalls();
//
//     // for reset everything
//     Get.delete<VideoCallController>(force: true);
//
//     if (Navigator.canPop(Get.context!)) {
//       Navigator.pop(Get.context!);
//     }
//     else{
//       Get.offAll(()=> MainScreen());
//     }
//     NotificationService().localNotifications.cancel(999);
//
//   }
//
//   void onCallTimeout() async {
//     // If already connected, ignore
//     if (callUIState.value == CallUIState.connected) return;
//
//     callUIState.value = CallUIState.timeout;
//
//     //
//     SoundManager().stop();
//
//     _timer?.cancel();
//
//     try {
//       await _engine.leaveChannel();
//     } catch (_) {}
//
//     // End system call UI
//     FlutterCallkitIncoming.endAllCalls();
//   }
//
//   var isScreenSharing = false.obs;
//
//   Future<void> startScreenShare() async {
//     try {
//       // 1. Disable PiP as it can conflict with media projection overlays
//       MethodChannel("chatify/pip").invokeMethod("disablePip");
//
//       // 2. Start screen capture
//       await _engine.startScreenCapture(
//         const ScreenCaptureParameters2(
//           captureAudio: true,
//           captureVideo: true,
//           videoParams: ScreenVideoParameters(
//             frameRate: 15,
//             bitrate: 2000,
//             dimensions: VideoDimensions(width: 720, height: 1280),
//           ),
//         ),
//       );
//
//       // 3. Update Channel Media Options (Corrected field names for v6.x)
//       await _engine.updateChannelMediaOptions(
//         const ChannelMediaOptions(
//           publishCameraTrack: false,         // Turn off camera
//           publishMicrophoneTrack: true,      // Keep mic on
//           publishScreenCaptureVideo: true,   // IMPORTANT: Switch to screen
//           publishScreenCaptureAudio: true,   // IMPORTANT
//         ),
//       );
//
//       isScreenSharing.value = true;
//     } catch (e) {
//       debugPrint("Error starting screen share: $e");
//     }
//   }
//
//   Future<void> stopScreenShare() async {
//     try {
//       await _engine.stopScreenCapture();
//
//       // Revert media options back to camera
//       await _engine.updateChannelMediaOptions(
//         const ChannelMediaOptions(
//           publishCameraTrack: true,
//           publishMicrophoneTrack: true,
//           publishScreenCaptureVideo: false,
//           publishScreenCaptureAudio: false,
//         ),
//       );
//
//       isScreenSharing.value = false;
//       MethodChannel("chatify/pip").invokeMethod("enablePip");
//     } catch (e) {
//       debugPrint("Error stopping screen share: $e");
//     }
//   }
//
//   Future<void> retryCall() async {
//     callUIState.value = CallUIState.calling;
//     isConnected.value = false;
//     callDuration.value = Duration.zero;
//
//     await messageController.retryCall(
//       name: name,
//       receiverId: receiverId,
//       channelId: channelId,
//       isVideo: true,
//     );
//   }
//
//
//
//   @override
//   void onClose() {
//     SoundManager().stop();
//     _timer?.cancel();
//     _hideTimer?.cancel();
//     _engine.leaveChannel();
//     _engine.release();
//     super.onClose();
//   }
//
//   RtcEngine get engine => _engine;
// }
// enum CallUIState {
//   calling,
//   connected,
//   timeout,
// }

import 'dart:async';
import 'package:chatify/Screens/main_screen.dart';
import 'package:chatify/constants/apis.dart';
import 'package:chatify/controllers/message_controller.dart';
import 'package:chatify/services/notification_service.dart';
import 'package:chatify/sound_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:get/get.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:get_storage/get_storage.dart';

class VideoCallController extends GetxController {
  final String channelId;
  final String token;
  final String callerId;
  final String receiverId;
  final String name;

  VideoCallController({
    required this.channelId,
    required this.token,
    required this.callerId,
    required this.receiverId,
    required this.name,
  });

  static const _pipChannel = MethodChannel("chatify/pip");

  late RtcEngine _engine;
  int? remoteUid;
  final messageController = Get.put(MessageController());

  // State variables
  var isMuted = false.obs;
  var isVideoOff = false.obs;
  var isRemoteVideoOff = false.obs;
  var localUserJoined = false.obs;
  var isConnected = false.obs;
  var callDuration = Duration.zero.obs;
  var showControls = true.obs;
  var isLocalMain = false.obs;
  RxDouble localVideoX = 20.0.obs;
  RxDouble localVideoY = 50.0.obs;

  Timer? _timer;
  Timer? _hideTimer;
  final callUIState = CallUIState.calling.obs;
  final box = GetStorage();

  // Guards against leaveChannel()/release() being invoked twice
  // (once explicitly, once via onClose() when the controller is deleted).
  bool _isEnded = false;

  @override
  void onInit() {
    super.onInit();
    SoundManager().playOutgoing();
    _initAgora();
  }

  Future<void> _initAgora() async {
    _engine = createAgoraRtcEngine();
    await _engine.initialize(
      const RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );
    await _engine.enableVideo();
    await _engine.startPreview();

    _engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          localUserJoined.value = true;
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          this.remoteUid = remoteUid;
          isRemoteVideoOff.value = false;
          isConnected.value = true;
          callUIState.value = CallUIState.connected;
          SoundManager().stop();
          _startTimer();
        },
        onUserOffline: (RtcConnection connection, int remoteUid,
            UserOfflineReasonType reason) {
          if (this.remoteUid == remoteUid) {
            this.remoteUid = null;
            isRemoteVideoOff.value = false;
          }
          // Only actually end the call for a real departure. Other reasons
          // (e.g. becomeAudience) shouldn't hang up on a role change.
          if (reason == UserOfflineReasonType.userOfflineQuit ||
              reason == UserOfflineReasonType.userOfflineDropped) {
            endCallForBoth();
          }
        },
        onUserMuteVideo: (RtcConnection connection, int remoteUid, bool muted) {
          if (this.remoteUid == remoteUid) {
            isRemoteVideoOff.value = muted;
          }
        },
      ),
    );

    final int uid = box.read<int>("userId") ?? 0;

    await _engine.joinChannel(
      token: token,
      channelId: channelId,
      options: const ChannelMediaOptions(
        autoSubscribeVideo: true,
        autoSubscribeAudio: true,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
      ),
      uid: uid,
    );
  }

  void swapVideos() {
    isLocalMain.value = !isLocalMain.value;
  }

  void toggleMute() async {
    isMuted.value = !isMuted.value;
    await _engine.muteLocalAudioStream(isMuted.value);
  }

  void toggleVideo() async {
    isVideoOff.value = !isVideoOff.value;
    await _engine.updateChannelMediaOptions(
      ChannelMediaOptions(publishCameraTrack: !isVideoOff.value),
    );
  }

  void switchCamera() async => await _engine.switchCamera();

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      callDuration.value = callDuration.value + const Duration(seconds: 1);
    });
  }

  String formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.inMinutes.remainder(60))}:${two(d.inSeconds.remainder(60))}';
  }

  void startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      showControls.value = false;
    });
  }

  void toggleControls() {
    showControls.value = !showControls.value;
    if (showControls.value) startHideTimer();
  }

  Future<void> endCallForBoth() async {
    if (_isEnded) return;
    _isEnded = true;

    _timer?.cancel();
    await messageController.endCall(
      channelId: channelId,
      endReason: 'call_end',
    );

    FlutterCallkitIncoming.endAllCalls();

    // Deleting the controller triggers onClose(), which does the
    // leaveChannel()/release() cleanup — don't duplicate it here.
    Get.delete<VideoCallController>(force: true);

    if (Navigator.canPop(Get.context!)) {
      Navigator.pop(Get.context!);
    } else {
      Get.offAll(() => MainScreen());
    }
    NotificationService().localNotifications.cancel(999);
  }

  void onCallTimeout() async {
    if (callUIState.value == CallUIState.connected) return;

    callUIState.value = CallUIState.timeout;
    SoundManager().stop();
    _timer?.cancel();

    try {
      await _engine.leaveChannel();
    } catch (_) {}

    FlutterCallkitIncoming.endAllCalls();
  }

  var isScreenSharing = false.obs;

  Future<void> startScreenShare() async {
    try {
      // Awaited: screen capture must not start until PiP is actually
      // disabled, or the two can conflict.
      await _pipChannel.invokeMethod("disablePip");

      await _engine.startScreenCapture(
        const ScreenCaptureParameters2(
          captureAudio: true,
          captureVideo: true,
          videoParams: ScreenVideoParameters(
            frameRate: 15,
            bitrate: 2000,
            dimensions: VideoDimensions(width: 720, height: 1280),
          ),
        ),
      );

      await _engine.updateChannelMediaOptions(
        const ChannelMediaOptions(
          publishCameraTrack: false,
          publishMicrophoneTrack: true,
          publishScreenCaptureVideo: true,
          publishScreenCaptureAudio: true,
        ),
      );

      isScreenSharing.value = true;
    } catch (e) {
      debugPrint("Error starting screen share: $e");
    }
  }

  Future<void> stopScreenShare() async {
    try {
      await _engine.stopScreenCapture();

      await _engine.updateChannelMediaOptions(
        const ChannelMediaOptions(
          publishCameraTrack: true,
          publishMicrophoneTrack: true,
          publishScreenCaptureVideo: false,
          publishScreenCaptureAudio: false,
        ),
      );

      isScreenSharing.value = false;
      await _pipChannel.invokeMethod("enablePip");
    } catch (e) {
      debugPrint("Error stopping screen share: $e");
    }
  }

  Future<void> retryCall() async {
    callUIState.value = CallUIState.calling;
    isConnected.value = false;
    callDuration.value = Duration.zero;

    await messageController.retryCall(
      name: name,
      receiverId: receiverId,
      channelId: channelId,
      isVideo: true,
    );
  }

  @override
  void onClose() {
    SoundManager().stop();
    _timer?.cancel();
    _hideTimer?.cancel();
    if (!_isEnded) {
      _isEnded = true;
      _engine.leaveChannel();
      _engine.release();
    }
    super.onClose();
  }

  RtcEngine get engine => _engine;
}

enum CallUIState {
  calling,
  connected,
  timeout,
}