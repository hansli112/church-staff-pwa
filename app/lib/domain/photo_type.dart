/// The type of the image in [bytes], by how the file begins: one the
/// backend reads (functions/src/photo.ts), or null. What another app calls
/// a file it shares is not to be trusted.
String? photoMimeType(List<int> bytes) {
  bool at(int offset, String text) {
    if (bytes.length < offset + text.length) return false;
    for (var i = 0; i < text.length; i++) {
      if (bytes[offset + i] != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (at(0, '\u00FF\u00D8\u00FF')) return 'image/jpeg';
  if (at(0, '\u0089PNG\r\n\u001A\n')) return 'image/png';
  if (at(0, 'RIFF') && at(8, 'WEBP')) return 'image/webp';
  if (at(4, 'ftyp') && const ['heic', 'heix', 'mif1', 'msf1'].any((brand) => at(8, brand))) return 'image/heic';
  return null;
}
