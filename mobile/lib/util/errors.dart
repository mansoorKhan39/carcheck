import '../api/api_client.dart';

/// Turns a server/network error into a message a buyer can understand.
String friendlyError(Object e) {
  if (e is! ApiException) return 'Something went wrong. Please try again.';
  if (e.status == 413) return 'That photo is too large. Please use a smaller one.';
  if (e.status == 429) return 'Too many requests. Please wait a minute and try again.';
  switch (e.code) {
    case 'NETWORK':
      return 'Cannot reach the server. Check your internet and the server address.';
    case 'TIMEOUT':
      return 'The server took too long. Please try again.';
    case 'UNAUTHORIZED':
      return 'Your session ended. Please log in again.';
    case 'INVALID_CREDENTIALS':
      return 'Wrong email or password.';
    case 'EMAIL_TAKEN':
      return 'This email is already registered. Try logging in.';
    case 'VALIDATION_ERROR':
      return 'Please check the details you entered.';
    case 'QUOTA_EXCEEDED':
      return 'Too many checks at once. Please try again in a moment.';
    case 'ML_UNAVAILABLE':
    case 'ML_NOT_CONFIGURED':
      return 'The price service is not available right now. Please try again later. Your check was not used.';
    case 'AI_UNAVAILABLE':
      return 'The AI service is busy or not available. Please try again. Your check was not used.';
    case 'AI_NOT_CONFIGURED':
      return 'AI is not set up on the server, so this feature is not available.';
    case 'LINK_NOT_FETCHED':
      return e.message ?? 'We do not open links. Please paste the listing text.';
    case 'PARSE_FAILED':
      return 'We could not read that listing. Please fill in the details by hand.';
    case 'REPORT_NOT_READY':
      return 'This report is not ready yet.';
    case 'PHOTO_LIMIT':
      return 'You can add up to 30 photos to one report.';
    case 'PERSONAL_DOCUMENT':
      return 'This looks like a personal document or a person. For your privacy it was not kept. Please photograph only the car.';
    case 'PHOTO_FAILED':
      return 'We could not read that photo. Try better light or another angle.';
    case 'NOT_FOUND':
      return 'Not found. It may have been deleted.';
    default:
      return 'Something went wrong (${e.code}). Please try again.';
  }
}
