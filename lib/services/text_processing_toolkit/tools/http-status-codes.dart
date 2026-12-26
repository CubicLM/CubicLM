part of '../../text_processing_toolkit_service.dart';

/// HTTP Status Codes — tool implementation (http-status-codes).

const List<List<String>> _tptHttpStatuses = [
  ['100', 'Continue', 'Server has received the request headers; client should proceed.'],
  ['101', 'Switching Protocols', 'Server is switching protocols as requested.'],
  ['102', 'Processing', 'Server has received and is processing the request.'],
  ['103', 'Early Hints', 'Return some response headers before the final HTTP message.'],
  ['200', 'OK', 'Standard successful HTTP response.'],
  ['201', 'Created', 'Request fulfilled and a new resource has been created.'],
  ['202', 'Accepted', 'Request accepted for processing but not yet completed.'],
  ['203', 'Non-Authoritative Information', 'Returned meta-information is from a cached copy.'],
  ['204', 'No Content', 'Server processed the request but returns no content.'],
  ['205', 'Reset Content', 'Tell the user agent to reset the document view.'],
  ['206', 'Partial Content', 'Server is delivering only part of the resource.'],
  ['207', 'Multi-Status', 'Provides status for multiple independent operations.'],
  ['208', 'Already Reported', 'Results of a previous enumeration were already reported.'],
  ['226', 'IM Used', 'Server fulfilled a GET request for the resource (instance manipulations).'],
  ['300', 'Multiple Choices', 'Multiple options for the resource that the client may follow.'],
  ['301', 'Moved Permanently', 'Resource has been permanently moved to a new URL.'],
  ['302', 'Found', 'Resource has been temporarily moved.'],
  ['303', 'See Other', 'Response can be found at another URI using GET.'],
  ['304', 'Not Modified', 'Resource has not been modified since the last request.'],
  ['305', 'Use Proxy', 'Requested resource must be accessed through a proxy.'],
  ['307', 'Temporary Redirect', 'Repeat the request to another URI with the same method.'],
  ['308', 'Permanent Redirect', 'Permanently redirect using the same HTTP method.'],
  ['400', 'Bad Request', 'Server cannot or will not process the request due to client error.'],
  ['401', 'Unauthorized', 'Authentication is required and has failed or not been provided.'],
  ['402', 'Payment Required', 'Reserved for future use; related to digital payment systems.'],
  ['403', 'Forbidden', 'Server understood the request but refuses to authorize it.'],
  ['404', 'Not Found', 'Server cannot find the requested resource.'],
  ['405', 'Method Not Allowed', 'Request method is known but not supported by the target resource.'],
  ['406', 'Not Acceptable', 'No acceptable content representation could be found.'],
  ['407', 'Proxy Authentication Required', 'Client must authenticate with the proxy first.'],
  ['408', 'Request Timeout', 'Server did not receive a complete request in time.'],
  ['409', 'Conflict', 'Request conflicts with the current state of the target resource.'],
  ['410', 'Gone', 'Requested resource is no longer available and will not return.'],
  ['411', 'Length Required', 'Content-Length header field is required.'],
  ['412', 'Precondition Failed', 'One or more conditions in the request headers failed.'],
  ['413', 'Payload Too Large', 'Request entity is larger than limits defined by the server.'],
  ['414', 'URI Too Long', 'Request URI is longer than the server is willing to interpret.'],
  ['415', 'Unsupported Media Type', 'Media format of the requested data is not supported.'],
  ['416', 'Range Not Satisfiable', 'Range specified in the Range header cannot be fulfilled.'],
  ['417', 'Expectation Failed', 'Expect header requirements cannot be met by the server.'],
  ['418', "I'm a Teapot", 'Refused brewing coffee because it is a teapot (RFC 2324).'],
  ['421', 'Misdirected Request', 'Request was directed at a server that cannot produce a response.'],
  ['422', 'Unprocessable Entity', 'Request was well-formed but contains semantic errors.'],
  ['423', 'Locked', 'Target resource is locked.'],
  ['424', 'Failed Dependency', 'Request failed because a previous request failed.'],
  ['425', 'Too Early', 'Server is unwilling to risk processing a request that might be replayed.'],
  ['426', 'Upgrade Required', 'Client should switch to a different protocol.'],
  ['428', 'Precondition Required', 'Origin server requires the request to be conditional.'],
  ['429', 'Too Many Requests', 'User has sent too many requests in a given amount of time.'],
  ['431', 'Request Header Fields Too Large', 'Header fields are too large for the server to process.'],
  ['451', 'Unavailable For Legal Reasons', 'Resource is unavailable due to legal demands.'],
  ['500', 'Internal Server Error', 'Server encountered an unexpected condition.'],
  ['501', 'Not Implemented', 'Request method is not supported by the server.'],
  ['502', 'Bad Gateway', 'Server acting as gateway received an invalid response.'],
  ['503', 'Service Unavailable', 'Server is not ready to handle the request (overload/maintenance).'],
  ['504', 'Gateway Timeout', 'Gateway did not receive a timely response from an upstream server.'],
  ['505', 'HTTP Version Not Supported', 'HTTP version used in the request is not supported.'],
  ['506', 'Variant Also Negotiates', 'Transparent content negotiation for the request is circular.'],
  ['507', 'Insufficient Storage', 'Server cannot store the representation needed to complete the request.'],
  ['508', 'Loop Detected', 'Server detected an infinite loop while processing the request.'],
  ['510', 'Not Extended', 'Further extensions to the request are required.'],
  ['511', 'Network Authentication Required', 'Client needs to authenticate to gain network access.'],
];

String _tptHttpCategory(String code) {
  switch (code[0]) {
    case '1':
      return 'Informational';
    case '2':
      return 'Success';
    case '3':
      return 'Redirection';
    case '4':
      return 'Client Error';
    case '5':
      return 'Server Error';
    default:
      return 'Other';
  }
}

TptResult _tptHttpStatusCodes(Map<String, dynamic> v) {
  final q = _s(v, 'search').trim().toLowerCase();
  final rows = _tptHttpStatuses
      .where((r) =>
          q.isEmpty ||
          r[0].contains(q) ||
          r[1].toLowerCase().contains(q) ||
          r[2].toLowerCase().contains(q) ||
          _tptHttpCategory(r[0]).toLowerCase().contains(q))
      .toList();
  final sb = StringBuffer();
  sb.writeln('HTTP STATUS CODES (${rows.length} of ${_tptHttpStatuses.length})');
  sb.writeln('─' * 64);
  for (final r in rows) {
    sb.writeln('${r[0]} ${r[1]}  [${_tptHttpCategory(r[0])}]');
    sb.writeln('     ${r[2]}');
  }
  if (rows.isEmpty) {
    sb.writeln('No status codes match "$q".');
  }
  return TptResult(
    output: sb.toString().trimRight(),
    detail: '${rows.length} HTTP status code${rows.length == 1 ? '' : 's'} listed.',
    meta: {'count': rows.length, 'total': _tptHttpStatuses.length},
  );
}

// ── JSON diff viewer ─────────────────────────────────────────────────────

/// Declarative fields for this tool.
List<TptField> _tptFieldsHttpStatusCodes() => [
        _txt('search', 'Search code or description', def: ''),
      ];
