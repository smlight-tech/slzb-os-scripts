# HTTP codes — Constants and Names of HTTP Results

> Available since: v3.5.0

The numbers a request of the [HTTP](http.md) module or an [`HTTP_CLIENT`](httpclient.md) can end with, as constants to compare a result with. `HTTP.errorName(code)` gives the name of any of them as text.

| Module | What it holds | Where the number comes from |
|--------|---------------|-----------------------------|
| `CONST_HTTP_STATUS` | HTTP status codes | `perform()`, 100 and above |
| `CONST_ESP_ERR` | Errors of the HTTP client and of the connection | `perform()` below 0 (negated), `esp` and `tls` of `getLastError()` |
| `CONST_MBEDTLS_ERR` | Errors of the TLS library, all below 0 | `mbedtls` of `getLastError()` |
| `CONST_MBEDTLS_X509` | What a certificate check found wrong, one bit each | `certFlags` of `getLastError()` |

The name `HTTP.errorName()` returns is the module without `CONST_`, an underscore and the constant: `CONST_MBEDTLS_ERR.X509_CERT_VERIFY_FAILED` is `MBEDTLS_ERR_X509_CERT_VERIFY_FAILED`. These are the names of ESP-IDF and Mbed TLS, as the device log and their documentation have them (`CONST_ESP_ERR.FAIL` is `ESP_FAIL`).

## Quick Example

```berry
import HTTP
import CONST_HTTP_STATUS
import CONST_ESP_ERR
import CONST_MBEDTLS_ERR
import CONST_MBEDTLS_X509

if HTTP.open("https://example.com/api/data", "get", 1024, false, true)
  var code = HTTP.perform()

  if code == CONST_HTTP_STATUS.OK
    SLZB.log("Response: " .. HTTP.getResponse())

  elif code > 0
    SLZB.log("the server answered " .. HTTP.errorName(code))   # HTTP_STATUS_NOT_FOUND

  else
    var err = HTTP.getLastError()

    if err["tls"] == CONST_ESP_ERR.ESP_TLS_CONNECTION_TIMEOUT
      SLZB.log("no answer in time")

    elif err["mbedtls"] == CONST_MBEDTLS_ERR.X509_CERT_VERIFY_FAILED || err["mbedtls"] == CONST_MBEDTLS_ERR.X509_FATAL_ERROR
      SLZB.log("the certificate was refused")

      if err["certFlags"] != nil && (err["certFlags"] & CONST_MBEDTLS_X509.BADCERT_CN_MISMATCH) != 0
        SLZB.log("it is not for this host")
      end

    else
      SLZB.log("failed: " .. HTTP.errorName(code) .. ", " .. HTTP.errorName(err["tls"]) .. ", " .. HTTP.errorName(err["mbedtls"]))
    end
  end
  HTTP.close()
end
```

## Constants

### CONST_HTTP_STATUS

The status code of an answer: what `perform()` returns when the server answered.

| Constant | Value | Description |
|----------|-------|-------------|
| `CONST_HTTP_STATUS.CONTINUE` | 100 | Continue |
| `CONST_HTTP_STATUS.SWITCHING_PROTOCOLS` | 101 | Switching Protocols |
| `CONST_HTTP_STATUS.OK` | 200 | OK |
| `CONST_HTTP_STATUS.CREATED` | 201 | Created |
| `CONST_HTTP_STATUS.ACCEPTED` | 202 | Accepted |
| `CONST_HTTP_STATUS.NON_AUTHORITATIVE_INFORMATION` | 203 | Non-Authoritative Information |
| `CONST_HTTP_STATUS.NO_CONTENT` | 204 | No Content |
| `CONST_HTTP_STATUS.RESET_CONTENT` | 205 | Reset Content |
| `CONST_HTTP_STATUS.PARTIAL_CONTENT` | 206 | Partial Content |
| `CONST_HTTP_STATUS.MULTIPLE_CHOICES` | 300 | Multiple Choices |
| `CONST_HTTP_STATUS.MOVED_PERMANENTLY` | 301 | Moved Permanently |
| `CONST_HTTP_STATUS.FOUND` | 302 | Found |
| `CONST_HTTP_STATUS.SEE_OTHER` | 303 | See Other |
| `CONST_HTTP_STATUS.NOT_MODIFIED` | 304 | Not Modified |
| `CONST_HTTP_STATUS.TEMPORARY_REDIRECT` | 307 | Temporary Redirect |
| `CONST_HTTP_STATUS.PERMANENT_REDIRECT` | 308 | Permanent Redirect |
| `CONST_HTTP_STATUS.BAD_REQUEST` | 400 | Bad Request |
| `CONST_HTTP_STATUS.UNAUTHORIZED` | 401 | Unauthorized |
| `CONST_HTTP_STATUS.PAYMENT_REQUIRED` | 402 | Payment Required |
| `CONST_HTTP_STATUS.FORBIDDEN` | 403 | Forbidden |
| `CONST_HTTP_STATUS.NOT_FOUND` | 404 | Not Found |
| `CONST_HTTP_STATUS.METHOD_NOT_ALLOWED` | 405 | Method Not Allowed |
| `CONST_HTTP_STATUS.NOT_ACCEPTABLE` | 406 | Not Acceptable |
| `CONST_HTTP_STATUS.PROXY_AUTHENTICATION_REQUIRED` | 407 | Proxy Authentication Required |
| `CONST_HTTP_STATUS.REQUEST_TIMEOUT` | 408 | Request Timeout |
| `CONST_HTTP_STATUS.CONFLICT` | 409 | Conflict |
| `CONST_HTTP_STATUS.GONE` | 410 | Gone |
| `CONST_HTTP_STATUS.LENGTH_REQUIRED` | 411 | Length Required |
| `CONST_HTTP_STATUS.PRECONDITION_FAILED` | 412 | Precondition Failed |
| `CONST_HTTP_STATUS.CONTENT_TOO_LARGE` | 413 | Content Too Large |
| `CONST_HTTP_STATUS.URI_TOO_LONG` | 414 | URI Too Long |
| `CONST_HTTP_STATUS.UNSUPPORTED_MEDIA_TYPE` | 415 | Unsupported Media Type |
| `CONST_HTTP_STATUS.RANGE_NOT_SATISFIABLE` | 416 | Range Not Satisfiable |
| `CONST_HTTP_STATUS.EXPECTATION_FAILED` | 417 | Expectation Failed |
| `CONST_HTTP_STATUS.MISDIRECTED_REQUEST` | 421 | Misdirected Request |
| `CONST_HTTP_STATUS.UNPROCESSABLE_CONTENT` | 422 | Unprocessable Content |
| `CONST_HTTP_STATUS.TOO_EARLY` | 425 | Too Early |
| `CONST_HTTP_STATUS.UPGRADE_REQUIRED` | 426 | Upgrade Required |
| `CONST_HTTP_STATUS.PRECONDITION_REQUIRED` | 428 | Precondition Required |
| `CONST_HTTP_STATUS.TOO_MANY_REQUESTS` | 429 | Too Many Requests |
| `CONST_HTTP_STATUS.REQUEST_HEADER_FIELDS_TOO_LARGE` | 431 | Request Header Fields Too Large |
| `CONST_HTTP_STATUS.UNAVAILABLE_FOR_LEGAL_REASONS` | 451 | Unavailable For Legal Reasons |
| `CONST_HTTP_STATUS.INTERNAL_SERVER_ERROR` | 500 | Internal Server Error |
| `CONST_HTTP_STATUS.NOT_IMPLEMENTED` | 501 | Not Implemented |
| `CONST_HTTP_STATUS.BAD_GATEWAY` | 502 | Bad Gateway |
| `CONST_HTTP_STATUS.SERVICE_UNAVAILABLE` | 503 | Service Unavailable |
| `CONST_HTTP_STATUS.GATEWAY_TIMEOUT` | 504 | Gateway Timeout |
| `CONST_HTTP_STATUS.HTTP_VERSION_NOT_SUPPORTED` | 505 | HTTP Version Not Supported |

### CONST_ESP_ERR

Errors of the HTTP client (`HTTP_*`) and of the connection under it (`ESP_TLS_*`, `MBEDTLS_*`: also for plain `http://`). A failed `perform()` returns the client's error negated: `-28674` is `-CONST_ESP_ERR.HTTP_CONNECT`. `getLastError()` has them as they are here.

| Constant | Value | Description |
|----------|-------|-------------|
| `CONST_ESP_ERR.FAIL` | -1 | A failure without a code of its own |
| `CONST_ESP_ERR.NO_MEM` | 0x0101 | Out of memory |
| `CONST_ESP_ERR.INVALID_ARG` | 0x0102 | Invalid argument |
| `CONST_ESP_ERR.INVALID_STATE` | 0x0103 | The client is not in a state for this call |
| `CONST_ESP_ERR.INVALID_SIZE` | 0x0104 | Invalid size |
| `CONST_ESP_ERR.NOT_FOUND` | 0x0105 | Not found |
| `CONST_ESP_ERR.NOT_SUPPORTED` | 0x0106 | Not supported |
| `CONST_ESP_ERR.TIMEOUT` | 0x0107 | Timed out |
| `CONST_ESP_ERR.INVALID_RESPONSE` | 0x0108 | The response was not valid |
| `CONST_ESP_ERR.NOT_FINISHED` | 0x010C | The operation is not finished |
| `CONST_ESP_ERR.HTTP_MAX_REDIRECT` | 0x7001 | Too many redirects |
| `CONST_ESP_ERR.HTTP_CONNECT` | 0x7002 | No connection: no route to the server, a timeout, a name that does not resolve, or a refused certificate. `tls` of `getLastError()` tells which |
| `CONST_ESP_ERR.HTTP_WRITE_DATA` | 0x7003 | The request could not be sent |
| `CONST_ESP_ERR.HTTP_FETCH_HEADER` | 0x7004 | The response headers could not be read |
| `CONST_ESP_ERR.HTTP_INVALID_TRANSPORT` | 0x7005 | The URL's scheme is neither `http` nor `https` |
| `CONST_ESP_ERR.HTTP_CONNECTING` | 0x7006 | The connection is still being made |
| `CONST_ESP_ERR.HTTP_EAGAIN` | 0x7007 | Nothing arrived within the timeout |
| `CONST_ESP_ERR.HTTP_CONNECTION_CLOSED` | 0x7008 | The server closed the connection |
| `CONST_ESP_ERR.HTTP_NOT_MODIFIED` | 0x7009 | The server answered 304 Not Modified |
| `CONST_ESP_ERR.HTTP_RANGE_NOT_SATISFIABLE` | 0x700A | The server answered 416 Range Not Satisfiable |
| `CONST_ESP_ERR.HTTP_READ_TIMEOUT` | 0x700B | The response did not arrive within the timeout |
| `CONST_ESP_ERR.HTTP_INCOMPLETE_DATA` | 0x700C | The response ended before its announced length |
| `CONST_ESP_ERR.ESP_TLS_CANNOT_RESOLVE_HOSTNAME` | 0x8001 | The host name did not resolve (DNS) |
| `CONST_ESP_ERR.ESP_TLS_CANNOT_CREATE_SOCKET` | 0x8002 | No socket could be made: too many connections are open on the device |
| `CONST_ESP_ERR.ESP_TLS_UNSUPPORTED_PROTOCOL_FAMILY` | 0x8003 | The address family is not supported |
| `CONST_ESP_ERR.ESP_TLS_FAILED_CONNECT_TO_HOST` | 0x8004 | The server did not take the connection: refused, or not reachable |
| `CONST_ESP_ERR.ESP_TLS_SOCKET_SETOPT_FAILED` | 0x8005 | A socket option could not be set |
| `CONST_ESP_ERR.ESP_TLS_CONNECTION_TIMEOUT` | 0x8006 | The connection, with its TLS handshake, was not made within the timeout. Nothing was decided about the certificate |
| `CONST_ESP_ERR.ESP_TLS_SE_FAILED` | 0x8007 | The secure element failed |
| `CONST_ESP_ERR.ESP_TLS_TCP_CLOSED_FIN` | 0x8008 | The server closed the connection |
| `CONST_ESP_ERR.ESP_TLS_SERVER_HANDSHAKE_TIMEOUT` | 0x8009 | A TLS handshake of a server on the device timed out |
| `CONST_ESP_ERR.MBEDTLS_CERT_PARTLY_OK` | 0x8010 | Some certificates of a PEM text could not be read |
| `CONST_ESP_ERR.MBEDTLS_CTR_DRBG_SEED_FAILED` | 0x8011 | The random number generator could not be started |
| `CONST_ESP_ERR.MBEDTLS_SSL_SET_HOSTNAME_FAILED` | 0x8012 | The host name could not be set for the TLS connection |
| `CONST_ESP_ERR.MBEDTLS_SSL_CONFIG_DEFAULTS_FAILED` | 0x8013 | The TLS configuration could not be made |
| `CONST_ESP_ERR.MBEDTLS_SSL_CONF_ALPN_PROTOCOLS_FAILED` | 0x8014 | The ALPN protocols could not be set |
| `CONST_ESP_ERR.MBEDTLS_X509_CRT_PARSE_FAILED` | 0x8015 | A certificate could not be read |
| `CONST_ESP_ERR.MBEDTLS_SSL_CONF_OWN_CERT_FAILED` | 0x8016 | The client certificate could not be set |
| `CONST_ESP_ERR.MBEDTLS_SSL_SETUP_FAILED` | 0x8017 | The TLS connection could not be set up (usually no memory) |
| `CONST_ESP_ERR.MBEDTLS_SSL_WRITE_FAILED` | 0x8018 | Writing to the TLS connection failed |
| `CONST_ESP_ERR.MBEDTLS_PK_PARSE_KEY_FAILED` | 0x8019 | A private key could not be read |
| `CONST_ESP_ERR.MBEDTLS_SSL_HANDSHAKE_FAILED` | 0x801A | The TLS handshake failed: a refused certificate, or the server ended it. `mbedtls` of `getLastError()` tells which |
| `CONST_ESP_ERR.MBEDTLS_SSL_CONF_PSK_FAILED` | 0x801B | The pre-shared key could not be set |
| `CONST_ESP_ERR.MBEDTLS_SSL_TICKET_SETUP_FAILED` | 0x801C | Session tickets could not be set up |
| `CONST_ESP_ERR.MBEDTLS_SSL_READ_FAILED` | 0x801D | Reading from the TLS connection failed |

### CONST_MBEDTLS_ERR

The codes of the TLS library, the reason behind `CONST_ESP_ERR.MBEDTLS_SSL_HANDSHAKE_FAILED` and the other `MBEDTLS_*` errors: `SSL_*` the TLS connection, `X509_*` certificates, `NET_*` the network, `PK_*` / `RSA_*` / `ECP_*` keys and signatures. Two of them mean a refused certificate:

- `X509_CERT_VERIFY_FAILED`: the certificate is not valid for this connection. With `cert` `true` it is the host name as a rule; with a certificate of your own also a certificate that yours did not sign.
- `X509_FATAL_ERROR`: with `cert` `true`, no certificate authority of the built-in list issued the chain the server sent.

| Constant | Value | Description |
|----------|-------|-------------|
| `CONST_MBEDTLS_ERR.SSL_CRYPTO_IN_PROGRESS` | -0x7000 | A cryptographic operation is in progress. Try again later |
| `CONST_MBEDTLS_ERR.SSL_FEATURE_UNAVAILABLE` | -0x7080 | The requested feature is not available |
| `CONST_MBEDTLS_ERR.SSL_BAD_INPUT_DATA` | -0x7100 | Bad input parameters to function |
| `CONST_MBEDTLS_ERR.SSL_INVALID_MAC` | -0x7180 | Verification of the message MAC failed |
| `CONST_MBEDTLS_ERR.SSL_INVALID_RECORD` | -0x7200 | An invalid SSL record was received |
| `CONST_MBEDTLS_ERR.SSL_CONN_EOF` | -0x7280 | The connection indicated an EOF |
| `CONST_MBEDTLS_ERR.SSL_DECODE_ERROR` | -0x7300 | A message could not be parsed due to a syntactic error |
| `CONST_MBEDTLS_ERR.SSL_NO_RNG` | -0x7400 | No RNG was provided to the SSL module |
| `CONST_MBEDTLS_ERR.SSL_NO_CLIENT_CERTIFICATE` | -0x7480 | No client certification received from the client, but required by the authentication mode |
| `CONST_MBEDTLS_ERR.SSL_UNSUPPORTED_EXTENSION` | -0x7500 | Client received an extended server hello containing an unsupported extension |
| `CONST_MBEDTLS_ERR.SSL_NO_APPLICATION_PROTOCOL` | -0x7580 | No ALPN protocols supported that the client advertises |
| `CONST_MBEDTLS_ERR.SSL_PRIVATE_KEY_REQUIRED` | -0x7600 | The own private key or pre-shared key is not set, but needed |
| `CONST_MBEDTLS_ERR.SSL_CA_CHAIN_REQUIRED` | -0x7680 | No CA Chain is set, but required to operate |
| `CONST_MBEDTLS_ERR.SSL_UNEXPECTED_MESSAGE` | -0x7700 | An unexpected message was received from our peer |
| `CONST_MBEDTLS_ERR.SSL_FATAL_ALERT_MESSAGE` | -0x7780 | A fatal alert message was received from our peer |
| `CONST_MBEDTLS_ERR.SSL_UNRECOGNIZED_NAME` | -0x7800 | No server could be identified matching the client's SNI |
| `CONST_MBEDTLS_ERR.SSL_PEER_CLOSE_NOTIFY` | -0x7880 | The peer notified us that the connection is going to be closed |
| `CONST_MBEDTLS_ERR.SSL_BAD_CERTIFICATE` | -0x7A00 | Processing of the Certificate handshake message failed |
| `CONST_MBEDTLS_ERR.SSL_RECEIVED_NEW_SESSION_TICKET` | -0x7B00 | A TLS 1.3 NewSessionTicket message has been received |
| `CONST_MBEDTLS_ERR.SSL_CANNOT_READ_EARLY_DATA` | -0x7B80 | Not possible to read early data |
| `CONST_MBEDTLS_ERR.SSL_RECEIVED_EARLY_DATA` | -0x7C00 | Early data has been received as part of an on-going handshake |
| `CONST_MBEDTLS_ERR.SSL_CANNOT_WRITE_EARLY_DATA` | -0x7C80 | Not possible to write early data |
| `CONST_MBEDTLS_ERR.SSL_CACHE_ENTRY_NOT_FOUND` | -0x7E80 | Cache entry not found |
| `CONST_MBEDTLS_ERR.SSL_ALLOC_FAILED` | -0x7F00 | Memory allocation failed |
| `CONST_MBEDTLS_ERR.SSL_HW_ACCEL_FAILED` | -0x7F80 | Hardware acceleration function returned with error |
| `CONST_MBEDTLS_ERR.SSL_HW_ACCEL_FALLTHROUGH` | -0x6F80 | Hardware acceleration function skipped / left alone data |
| `CONST_MBEDTLS_ERR.SSL_BAD_PROTOCOL_VERSION` | -0x6E80 | Handshake protocol not within min/max boundaries |
| `CONST_MBEDTLS_ERR.SSL_HANDSHAKE_FAILURE` | -0x6E00 | The handshake negotiation failed |
| `CONST_MBEDTLS_ERR.SSL_SESSION_TICKET_EXPIRED` | -0x6D80 | Session ticket has expired |
| `CONST_MBEDTLS_ERR.SSL_PK_TYPE_MISMATCH` | -0x6D00 | Public key type mismatch (eg, asked for RSA key exchange and presented EC key) |
| `CONST_MBEDTLS_ERR.SSL_UNKNOWN_IDENTITY` | -0x6C80 | Unknown identity received (eg, PSK identity) |
| `CONST_MBEDTLS_ERR.SSL_INTERNAL_ERROR` | -0x6C00 | Internal error (eg, unexpected failure in lower-level module) |
| `CONST_MBEDTLS_ERR.SSL_COUNTER_WRAPPING` | -0x6B80 | A counter would wrap (eg, too many messages exchanged) |
| `CONST_MBEDTLS_ERR.SSL_WAITING_SERVER_HELLO_RENEGO` | -0x6B00 | Unexpected message at ServerHello in renegotiation |
| `CONST_MBEDTLS_ERR.SSL_HELLO_VERIFY_REQUIRED` | -0x6A80 | DTLS client must retry for hello verification |
| `CONST_MBEDTLS_ERR.SSL_BUFFER_TOO_SMALL` | -0x6A00 | A buffer is too small to receive or write a message |
| `CONST_MBEDTLS_ERR.SSL_WANT_READ` | -0x6900 | No data of requested type currently available on underlying transport |
| `CONST_MBEDTLS_ERR.SSL_WANT_WRITE` | -0x6880 | Connection requires a write call |
| `CONST_MBEDTLS_ERR.SSL_TIMEOUT` | -0x6800 | The operation timed out |
| `CONST_MBEDTLS_ERR.SSL_CLIENT_RECONNECT` | -0x6780 | The client initiated a reconnect from the same port |
| `CONST_MBEDTLS_ERR.SSL_UNEXPECTED_RECORD` | -0x6700 | Record header looks valid but is not expected |
| `CONST_MBEDTLS_ERR.SSL_NON_FATAL` | -0x6680 | The alert message received indicates a non-fatal error |
| `CONST_MBEDTLS_ERR.SSL_ILLEGAL_PARAMETER` | -0x6600 | A field in a message was incorrect or inconsistent with other fields |
| `CONST_MBEDTLS_ERR.SSL_CONTINUE_PROCESSING` | -0x6580 | Internal-only message signaling that further message-processing should be done |
| `CONST_MBEDTLS_ERR.SSL_ASYNC_IN_PROGRESS` | -0x6500 | The asynchronous operation is not completed yet |
| `CONST_MBEDTLS_ERR.SSL_EARLY_MESSAGE` | -0x6480 | Internal-only message signaling that a message arrived early |
| `CONST_MBEDTLS_ERR.SSL_UNEXPECTED_CID` | -0x6000 | An encrypted DTLS-frame with an unexpected CID was received |
| `CONST_MBEDTLS_ERR.SSL_VERSION_MISMATCH` | -0x5F00 | An operation failed due to an unexpected version or configuration |
| `CONST_MBEDTLS_ERR.SSL_BAD_CONFIG` | -0x5E80 | Invalid value in SSL config |
| `CONST_MBEDTLS_ERR.SSL_CERTIFICATE_VERIFICATION_WITHOUT_HOSTNAME` | -0x5D80 | Attempt to verify a certificate without an expected hostname |
| `CONST_MBEDTLS_ERR.X509_FEATURE_UNAVAILABLE` | -0x2080 | Unavailable feature, e.g. RSA hashing/encryption combination |
| `CONST_MBEDTLS_ERR.X509_UNKNOWN_OID` | -0x2100 | Requested OID is unknown |
| `CONST_MBEDTLS_ERR.X509_INVALID_FORMAT` | -0x2180 | The CRT/CRL/CSR format is invalid, e.g. different type expected |
| `CONST_MBEDTLS_ERR.X509_INVALID_VERSION` | -0x2200 | The CRT/CRL/CSR version element is invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_SERIAL` | -0x2280 | The serial tag or value is invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_ALG` | -0x2300 | The algorithm tag or value is invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_NAME` | -0x2380 | The name tag or value is invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_DATE` | -0x2400 | The date tag or value is invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_SIGNATURE` | -0x2480 | The signature tag or value invalid |
| `CONST_MBEDTLS_ERR.X509_INVALID_EXTENSIONS` | -0x2500 | The extension tag or value is invalid |
| `CONST_MBEDTLS_ERR.X509_UNKNOWN_VERSION` | -0x2580 | CRT/CRL/CSR has an unsupported version number |
| `CONST_MBEDTLS_ERR.X509_UNKNOWN_SIG_ALG` | -0x2600 | Signature algorithm (oid) is unsupported |
| `CONST_MBEDTLS_ERR.X509_SIG_MISMATCH` | -0x2680 | Signature algorithms do not match. (see \c ::mbedtls_x509_crt sig_oid) |
| `CONST_MBEDTLS_ERR.X509_CERT_VERIFY_FAILED` | -0x2700 | Certificate verification failed, e.g. CRL, CA or signature check failed |
| `CONST_MBEDTLS_ERR.X509_CERT_UNKNOWN_FORMAT` | -0x2780 | Format not recognized as DER or PEM |
| `CONST_MBEDTLS_ERR.X509_BAD_INPUT_DATA` | -0x2800 | Input invalid |
| `CONST_MBEDTLS_ERR.X509_ALLOC_FAILED` | -0x2880 | Allocation of memory failed |
| `CONST_MBEDTLS_ERR.X509_FILE_IO_ERROR` | -0x2900 | Read/write of file failed |
| `CONST_MBEDTLS_ERR.X509_BUFFER_TOO_SMALL` | -0x2980 | Destination buffer is too small |
| `CONST_MBEDTLS_ERR.X509_FATAL_ERROR` | -0x3000 | A fatal error occurred, eg the chain is too long or the vrfy callback failed |
| `CONST_MBEDTLS_ERR.NET_SOCKET_FAILED` | -0x0042 | Failed to open a socket |
| `CONST_MBEDTLS_ERR.NET_CONNECT_FAILED` | -0x0044 | The connection to the given server / port failed |
| `CONST_MBEDTLS_ERR.NET_BIND_FAILED` | -0x0046 | Binding of the socket failed |
| `CONST_MBEDTLS_ERR.NET_LISTEN_FAILED` | -0x0048 | Could not listen on the socket |
| `CONST_MBEDTLS_ERR.NET_ACCEPT_FAILED` | -0x004A | Could not accept the incoming connection |
| `CONST_MBEDTLS_ERR.NET_RECV_FAILED` | -0x004C | Reading information from the socket failed |
| `CONST_MBEDTLS_ERR.NET_SEND_FAILED` | -0x004E | Sending information through the socket failed |
| `CONST_MBEDTLS_ERR.NET_CONN_RESET` | -0x0050 | Connection was reset by peer |
| `CONST_MBEDTLS_ERR.NET_UNKNOWN_HOST` | -0x0052 | Failed to get an IP address for the given hostname |
| `CONST_MBEDTLS_ERR.NET_BUFFER_TOO_SMALL` | -0x0043 | Buffer is too small to hold the data |
| `CONST_MBEDTLS_ERR.NET_INVALID_CONTEXT` | -0x0045 | The context is invalid, eg because it was free()ed |
| `CONST_MBEDTLS_ERR.NET_POLL_FAILED` | -0x0047 | Polling the net context failed |
| `CONST_MBEDTLS_ERR.NET_BAD_INPUT_DATA` | -0x0049 | Input invalid |
| `CONST_MBEDTLS_ERR.PK_ALLOC_FAILED` | -0x3F80 | Memory allocation failed |
| `CONST_MBEDTLS_ERR.PK_TYPE_MISMATCH` | -0x3F00 | Type mismatch, eg attempt to encrypt with an ECDSA key |
| `CONST_MBEDTLS_ERR.PK_BAD_INPUT_DATA` | -0x3E80 | Bad input parameters to function |
| `CONST_MBEDTLS_ERR.PK_FILE_IO_ERROR` | -0x3E00 | Read/write of file failed |
| `CONST_MBEDTLS_ERR.PK_KEY_INVALID_VERSION` | -0x3D80 | Unsupported key version |
| `CONST_MBEDTLS_ERR.PK_KEY_INVALID_FORMAT` | -0x3D00 | Invalid key tag or value |
| `CONST_MBEDTLS_ERR.PK_UNKNOWN_PK_ALG` | -0x3C80 | Key algorithm is unsupported (only RSA and EC are supported) |
| `CONST_MBEDTLS_ERR.PK_PASSWORD_REQUIRED` | -0x3C00 | Private key password can't be empty |
| `CONST_MBEDTLS_ERR.PK_PASSWORD_MISMATCH` | -0x3B80 | Given private key password does not allow for correct decryption |
| `CONST_MBEDTLS_ERR.PK_INVALID_PUBKEY` | -0x3B00 | The pubkey tag or value is invalid (only RSA and EC are supported) |
| `CONST_MBEDTLS_ERR.PK_INVALID_ALG` | -0x3A80 | The algorithm tag or value is invalid |
| `CONST_MBEDTLS_ERR.PK_UNKNOWN_NAMED_CURVE` | -0x3A00 | Elliptic curve is unsupported (only NIST curves are supported) |
| `CONST_MBEDTLS_ERR.PK_FEATURE_UNAVAILABLE` | -0x3980 | Unavailable feature, e.g. RSA disabled for RSA key |
| `CONST_MBEDTLS_ERR.PK_SIG_LEN_MISMATCH` | -0x3900 | The buffer contains a valid signature followed by more data |
| `CONST_MBEDTLS_ERR.PK_BUFFER_TOO_SMALL` | -0x3880 | The output buffer is too small |
| `CONST_MBEDTLS_ERR.RSA_BAD_INPUT_DATA` | -0x4080 | Bad input parameters to function |
| `CONST_MBEDTLS_ERR.RSA_INVALID_PADDING` | -0x4100 | Input data contains invalid padding and is rejected |
| `CONST_MBEDTLS_ERR.RSA_KEY_GEN_FAILED` | -0x4180 | Something failed during generation of a key |
| `CONST_MBEDTLS_ERR.RSA_KEY_CHECK_FAILED` | -0x4200 | Key failed to pass the validity check of the library |
| `CONST_MBEDTLS_ERR.RSA_PUBLIC_FAILED` | -0x4280 | The public key operation failed |
| `CONST_MBEDTLS_ERR.RSA_PRIVATE_FAILED` | -0x4300 | The private key operation failed |
| `CONST_MBEDTLS_ERR.RSA_VERIFY_FAILED` | -0x4380 | The PKCS#1 verification failed |
| `CONST_MBEDTLS_ERR.RSA_OUTPUT_TOO_LARGE` | -0x4400 | The output buffer for decryption is not large enough |
| `CONST_MBEDTLS_ERR.RSA_RNG_FAILED` | -0x4480 | The random generator failed to generate non-zeros |
| `CONST_MBEDTLS_ERR.ECP_BAD_INPUT_DATA` | -0x4F80 | Bad input parameters to function |
| `CONST_MBEDTLS_ERR.ECP_BUFFER_TOO_SMALL` | -0x4F00 | The buffer is too small to write to |
| `CONST_MBEDTLS_ERR.ECP_FEATURE_UNAVAILABLE` | -0x4E80 | The requested feature is not available, for example, the requested curve is not supported |
| `CONST_MBEDTLS_ERR.ECP_VERIFY_FAILED` | -0x4E00 | The signature is not valid |
| `CONST_MBEDTLS_ERR.ECP_ALLOC_FAILED` | -0x4D80 | Memory allocation failed |
| `CONST_MBEDTLS_ERR.ECP_RANDOM_FAILED` | -0x4D00 | Generation of random value, such as ephemeral key, failed |
| `CONST_MBEDTLS_ERR.ECP_INVALID_KEY` | -0x4C80 | Invalid private or public key |
| `CONST_MBEDTLS_ERR.ECP_SIG_LEN_MISMATCH` | -0x4C00 | The buffer contains a valid signature followed by more data |
| `CONST_MBEDTLS_ERR.ECP_IN_PROGRESS` | -0x4B00 | Operation in progress, call again with the same parameters to continue |

### CONST_MBEDTLS_X509

The bits of `certFlags`: what the check of the server's certificate found wrong. Test one with `&`. The device does not check the dates of a certificate and asks no revocation list, so `BADCERT_EXPIRED`, `BADCERT_FUTURE`, `BADCERT_REVOKED` and the `BADCRL_*` bits are never set.

| Constant | Value | Description |
|----------|-------|-------------|
| `CONST_MBEDTLS_X509.BADCERT_EXPIRED` | 0x01 | The certificate validity has expired |
| `CONST_MBEDTLS_X509.BADCERT_REVOKED` | 0x02 | The certificate has been revoked (is on a CRL) |
| `CONST_MBEDTLS_X509.BADCERT_CN_MISMATCH` | 0x04 | The certificate Common Name (CN) does not match with the expected CN |
| `CONST_MBEDTLS_X509.BADCERT_NOT_TRUSTED` | 0x08 | The certificate is not correctly signed by the trusted CA |
| `CONST_MBEDTLS_X509.BADCERT_MISSING` | 0x40 | Certificate was missing |
| `CONST_MBEDTLS_X509.BADCERT_SKIP_VERIFY` | 0x80 | Certificate verification was skipped |
| `CONST_MBEDTLS_X509.BADCERT_OTHER` | 0x0100 | Other reason (can be used by verify callback) |
| `CONST_MBEDTLS_X509.BADCERT_FUTURE` | 0x0200 | The certificate validity starts in the future |
| `CONST_MBEDTLS_X509.BADCERT_KEY_USAGE` | 0x0800 | Usage does not match the keyUsage extension |
| `CONST_MBEDTLS_X509.BADCERT_EXT_KEY_USAGE` | 0x1000 | Usage does not match the extendedKeyUsage extension |
| `CONST_MBEDTLS_X509.BADCERT_NS_CERT_TYPE` | 0x2000 | Usage does not match the nsCertType extension |
| `CONST_MBEDTLS_X509.BADCERT_BAD_MD` | 0x4000 | The certificate is signed with an unacceptable hash |
| `CONST_MBEDTLS_X509.BADCERT_BAD_PK` | 0x8000 | The certificate is signed with an unacceptable PK alg (eg RSA vs ECDSA) |
| `CONST_MBEDTLS_X509.BADCERT_BAD_KEY` | 0x010000 | The certificate is signed with an unacceptable key (eg bad curve, RSA too short) |
| `CONST_MBEDTLS_X509.BADCRL_NOT_TRUSTED` | 0x10 | The CRL is not correctly signed by the trusted CA |
| `CONST_MBEDTLS_X509.BADCRL_EXPIRED` | 0x20 | The CRL is expired |
| `CONST_MBEDTLS_X509.BADCRL_FUTURE` | 0x0400 | The CRL is from the future |
| `CONST_MBEDTLS_X509.BADCRL_BAD_MD` | 0x020000 | The CRL is signed with an unacceptable hash |
| `CONST_MBEDTLS_X509.BADCRL_BAD_PK` | 0x040000 | The CRL is signed with an unacceptable PK alg (eg RSA vs ECDSA) |
| `CONST_MBEDTLS_X509.BADCRL_BAD_KEY` | 0x080000 | The CRL is signed with an unacceptable key (eg bad curve, RSA too short) |

## Notes

- Each module is imported by its name: `import CONST_ESP_ERR`.
- The numbers are those of ESP-IDF and Mbed TLS in this firmware. Compare with the constants, not with numbers written into a script.
- `HTTP.errorName()` knows every `ESP_ERR_*` code of the firmware, also those that are not constants here. A number without a name comes back as text in hex (`"0x12b"`).

## See Also

- [HTTP — HTTP Client](http.md) — `HTTP.perform()`, `HTTP.getLastError()`, `HTTP.errorName()`
- [HTTP_CLIENT — HTTP Client Class](httpclient.md) — `getLastError()` of a client of a script's own
