import AVFoundation

/// Тихий постійно активний аудіовихід: дозволяє застосунку працювати й відтворювати на моніторі при заблокованому екрані.
final class BackgroundAudio {
    static let shared = BackgroundAudio()
    private let engine = AVAudioEngine()
    private var configured = false

    func setEnabled(_ on: Bool) {
        if on { start() } else { engine.stop() }
    }

    private func start() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? s.setActive(true)
        if !configured {
            let silence = AVAudioSourceNode { _, _, frames, abl -> OSStatus in
                for buf in UnsafeMutableAudioBufferListPointer(abl) {
                    memset(buf.mData, 0, Int(buf.mDataByteSize))
                }
                return noErr
            }
            engine.attach(silence)
            let fmt = engine.outputNode.inputFormat(forBus: 0)
            engine.connect(silence, to: engine.mainMixerNode, format: fmt)
            configured = true
        }
        if !engine.isRunning { try? engine.start() }
    }
}
