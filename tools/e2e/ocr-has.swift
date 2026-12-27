// Exits 0 if the picture's text has the words, 1 (printing what was read)
// if not: ios-shots.sh checks 首頁 with it.
//
//   swift ocr-has.swift <picture> <words>
import AppKit
import Vision

let args = CommandLine.arguments
guard args.count == 3, let image = NSImage(contentsOfFile: args[1])?.cgImage(forProposedRect: nil, context: nil, hints: nil)
else {
  FileHandle.standardError.write(Data("usage: swift ocr-has.swift <picture> <words>\n".utf8))
  exit(2)
}
let request = VNRecognizeTextRequest()
request.recognitionLevel = .accurate
request.recognitionLanguages = ["zh-Hant", "zh-Hans", "ja-JP", "ko-KR", "en-US", "de-DE", "es-ES", "it-IT", "pt-BR"]
try VNImageRequestHandler(cgImage: image).perform([request])
let read = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
func plain(_ s: String) -> String { s.lowercased().filter { !$0.isWhitespace } }
if !plain(read.joined()).contains(plain(args[2])) {
  print(read.joined(separator: " | "))
  exit(1)
}
