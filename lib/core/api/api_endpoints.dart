class ApiEndpoints {
  static const String ping = '/api/v1/ping';
  static const String verifyToken = '/api/v1/verify-token';
  static const String checkHashes = '/api/v1/vault/check-hashes';
  static const String upload = '/api/v1/vault/upload';
  
  // Böyük videolar üçün hissəli yükləmə
  static const String uploadChunkInit = '/api/v1/vault/upload-chunk/init';
  static const String uploadChunkPart = '/api/v1/vault/upload-chunk/part';
  static const String uploadChunkComplete = '/api/v1/vault/upload-chunk/complete';
}
