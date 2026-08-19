class ApiEndpoints {
  static const String ping = '/api/v1/ping';
  static const String verifyToken = '/api/v1/verify-token';
  static const String checkHashes = '/api/v1/vault/check-hashes';
  static const String upload = '/api/v1/vault/upload';
  
  // Böyük videolar üçün hissəli yükləmə
  static const String uploadChunkInit = '/api/v1/vault/upload-chunk/init';
  static const String uploadChunkPart = '/api/v1/vault/upload-chunk/part';
  static const String uploadChunkComplete = '/api/v1/vault/upload-chunk/complete';
  static const String uploadChunkCancel = '/api/v1/vault/upload-chunk/cancel';

  // Serverdəki faylların siyahısı, miniatür, endirmə və silinməsi
  static const String files = '/api/v1/vault/files';
  static const String deleteBatch = '/api/v1/vault/files/delete-batch';
  static String deleteFile(int id) => '/api/v1/vault/files/$id';
  static String deleteFileByHash(String hash) => '/api/v1/vault/files/by-hash/$hash';
  static String fileThumbnail(int id) => '/api/v1/vault/files/$id/thumbnail';
  static String fileDownload(int id) => '/api/v1/vault/files/$id/download';
}
