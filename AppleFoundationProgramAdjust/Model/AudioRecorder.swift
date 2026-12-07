//
//  AudioRecorder.swift
//  AppleFoundationProgramAdjust
//
//  Records voice messages for the group chat. While recording it does
//  three jobs at once: writes the audio to a temporary file, feeds the
//  microphone buffers to live speech-to-text (so the words appear as
//  you talk), and measures loudness to drive the animated waveform.
//  AudioPlayer at the bottom plays voice messages back.
//

import AVFoundation
import Combine
import Speech
import SwiftUI

final class AudioRecorder: ObservableObject {
    @Published var isRecording = false
    @Published var elapsedSeconds: Int = 0
    @Published var audioLevels: [CGFloat] = Array(repeating: 8, count: 20)
    @Published var transcribedText = ""

    private var audioFile: AVAudioFile?
    private var recordedFileURL: URL?
    private var timer: Timer?

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    func startRecording() {
        transcribedText = ""
        elapsedSeconds = 0

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard status == .authorized else { return }
                self?.beginSession()
            }
        }
    }

    private func beginSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
        } catch {
            return
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("caf")
        recordedFileURL = url

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { return }
        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        do {
            audioFile = try AVAudioFile(forWriting: url, settings: recordingFormat.settings)
        } catch {
            return
        }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            try? self?.audioFile?.write(from: buffer)

            // Average the buffer's samples into a rough loudness value,
            // then push it onto the rolling list that draws the waveform bars.
            guard let self else { return }
            let channelData = buffer.floatChannelData?[0]
            let frameLength = Int(buffer.frameLength)
            if let channelData, frameLength > 0 {
                var sum: Float = 0
                for i in 0..<frameLength { sum += abs(channelData[i]) }
                let avg = sum / Float(frameLength)
                let normalized = min(max(CGFloat(avg) * 8, 0), 1)
                let height = 8 + normalized * 60
                DispatchQueue.main.async {
                    var levels = self.audioLevels
                    levels.removeFirst()
                    levels.append(height)
                    self.audioLevels = levels
                }
            }
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            return
        }

        isRecording = true

        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            DispatchQueue.main.async {
                self?.elapsedSeconds += 1
            }
        }

        guard let speechRecognizer, speechRecognizer.isAvailable else { return }

        recognitionTask = speechRecognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self else { return }
            if let result {
                DispatchQueue.main.async {
                    self.transcribedText = result.bestTranscription.formattedString
                }
            }
            if error != nil || (result?.isFinal ?? false) {
                // Recognition ended naturally; don't tear down the engine here
            }
        }
    }

    func stopRecording() {
        timer?.invalidate()
        timer = nil

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil

        audioFile = nil
        isRecording = false
    }

    func cancelRecording() {
        stopRecording()
        if let url = recordedFileURL { try? FileManager.default.removeItem(at: url) }
        recordedFileURL = nil
        transcribedText = ""
    }

    var formattedDuration: String {
        let m = elapsedSeconds / 60
        let s = elapsedSeconds % 60
        return String(format: "%d:%02d", m, s)
    }
}

final class AudioPlayer: ObservableObject {
    @Published var isPlaying = false
    @Published var playingMessageId: UUID?

    private var player: AVAudioPlayer?

    func play(url: URL, messageId: UUID) {
        stop()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.delegate = delegateHandler
            delegateHandler.onFinish = { [weak self] in
                DispatchQueue.main.async {
                    self?.isPlaying = false
                    self?.playingMessageId = nil
                }
            }
            player?.play()
            isPlaying = true
            playingMessageId = messageId
        } catch {
            return
        }
    }

    func stop() {
        player?.stop()
        isPlaying = false
        playingMessageId = nil
    }

    private let delegateHandler = PlayerDelegate()
}

private class PlayerDelegate: NSObject, AVAudioPlayerDelegate {
    var onFinish: (() -> Void)?

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        onFinish?()
    }
}
