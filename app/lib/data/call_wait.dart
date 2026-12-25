/// The slowest upload a call still waits out, in bytes a second (1 Mbps).
const _uploadBytesPerSecond = 1000000 ~/ 8;

/// [base], as long as a function may run, and the time [bytes] take to send:
/// a call's timeout counts its upload too, and one given up on while the
/// function goes on says 離線中 and is still counted.
Duration waitWithUpload(Duration base, int bytes) =>
    base + Duration(microseconds: bytes * Duration.microsecondsPerSecond ~/ _uploadBytesPerSecond);
