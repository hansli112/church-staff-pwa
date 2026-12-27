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
let languages = ["zh-Hant", "zh-Hans", "ja-JP", "ko-KR", "en-US", "de-DE", "es-ES", "it-IT", "pt-BR"]
// The first language decides how the rest is read (Hangul comes out as
// gibberish, "Kommende" as "Kommenae"), so the words' own comes first.
let scalars = args[2].unicodeScalars.map(\.value)
let first =
  scalars.contains { (0xAC00...0xD7A3).contains($0) } ? ["ko-KR"]
  : scalars.allSatisfy { $0 < 0x250 } ? ["de-DE", "es-ES", "it-IT", "pt-BR", "en-US"]
  : []
request.recognitionLanguages = first + languages.filter { !first.contains($0) }
// Vision now and then fails with nilError on a busy machine: try again.
for attempt in 1...4 {
  do {
    try VNImageRequestHandler(cgImage: image).perform([request])
    break
  } catch {
    if attempt == 4 { throw error }
    Thread.sleep(forTimeInterval: 3)
  }
}
let read = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
func plain(_ s: String) -> String { s.lowercased().filter { !$0.isWhitespace } }
if !plain(read.joined()).contains(plain(args[2])) {
  print(read.joined(separator: " | "))
  exit(1)
}
