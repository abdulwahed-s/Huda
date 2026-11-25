class ConsentLock {
  ConsentLock(String path) {
    throw UnsupportedError('Diagnostics consent lock unavailable');
  }

  bool tryAcquire() => false;
  void close() {}
}
