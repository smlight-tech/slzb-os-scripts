# HTTP — HTTP Client

> Available since: v2.9.8. Stream mode since v3.1.6.dev3.

Make HTTP/HTTPS GET, POST and PUT requests from your scripts and process responses.

- HTTPS is supported. The server's certificate is checked only when you ask for it: the `cert` argument of `HTTP.open()` *(since v3.5.0.dev1)*, see [HTTPS with a certificate check](#https-with-a-certificate-check).
- **All scripts share one HTTP client** — only one script can use it at a time: while a script has it open, `HTTP.open()` of every script returns `false`. Call `HTTP.close()` as soon as a request is done. Only the script that opened the client can use and close it *(since v3.5.0: before, another script's `HTTP.close()` closed it in the middle of a request)*.
- A script that must not wait for other scripts, or needs several requests at the same time, creates clients of its own with [`HTTP_CLIENT()`](httpclient.md) *(since v3.5.0, U series and Ultima)*.
- A request waits 2 seconds for the connection and for every read. A server that is far away or slow may need more: `HTTP.setTimeout()` *(since v3.5.0)*.
- The name and the value of a request header may have up to 2041 bytes together on the U series and Ultima, 1017 on other models; the URL's path with its query about as much. `HTTP.setHeader()` returns `false` for a longer header *(since v3.5.0: before, the limit was 248 bytes, 505 in stream mode, and a request with a longer header timed out: `HTTP.perform()` returned -28679)*.

## Quick Example

```berry
import HTTP

if HTTP.open("https://example.com/api/data", "get", 1024, false)
  var code = HTTP.perform()
  if code == 200
    SLZB.log("Response: " .. HTTP.getResponse())
  end
  HTTP.close()
end
```
```berry
# best if you need to send or receive a small payload (up to 5kb for non-U devices and up to 30kb for U devices)
def http_example()
  # 1024 - response buffer size. false - stream mode disabled
  HTTP.open("https://echo.free.beeceptor.com/", "post", 1024, false)
  HTTP.setHeader("Test-header", "test value")
  HTTP.setHeader("Content-Type", "application/x-www-form-urlencoded")
  HTTP.setPostData("post_data=test&post_data2=test2")
  
  var code = HTTP.perform()
  SLZB.log("code: " .. code)
  SLZB.log("response: " .. HTTP.getResponse())
  HTTP.close()
end
```
```berry
# keep the client open and reuse it: one TLS handshake (~0.6 s over HTTPS), then every
# request on the same connection takes ~20 ms. Example: Philips Hue bridge, v1 API
var base = "https://192.168.1.20/api/<api key>/lights/1"

HTTP.open(base, "get", 2048, false)
HTTP.perform()
SLZB.log("light 1: " .. HTTP.getResponse())

HTTP.setUrl(base .. "/state")
HTTP.setMethod("put")
HTTP.setHeader("Content-Type", "application/json")
HTTP.setPostData('{"on":true,"bri":200}')
SLZB.log("on: " .. HTTP.perform())

HTTP.setPostData('{"xy":[0.3,0.3]}')  # same method and URL, new body
HTTP.perform()

HTTP.setUrl(base)
HTTP.setMethod("get")                 # drops the PUT body
HTTP.perform()

HTTP.close()                          # the client is shared by all scripts: close it when done
```

## HTTPS with a certificate check

Without the `cert` argument of `HTTP.open()` a request over HTTPS is encrypted, but the device talks to whoever answers: any certificate is accepted. With it the connection is made only to a server that proves who it is *(since v3.5.0.dev1)*:

- `true`: the certificate has to come from a public certificate authority (the list built into the firmware, the one browsers use) and be issued for the host of the URL. For servers on the Internet.
- a PEM text: the certificate has to be signed by the certificate you give, or be that very certificate when it is self-signed, and be issued for the host of the URL - a name, or an IP address when the URL has one. For a server with your own certificate authority or a self-signed certificate. The built-in list is not used then.

A server that does not pass is not contacted: `HTTP.perform()` returns a negative number (`HTTP.completeStreamConfig()` returns `false` in stream mode) and the log has the reason; a script gets it from `HTTP.getLastError()` *(since v3.5.0)*, see [Errors](#errors). The dates of a certificate are not checked: an expired one passes.

```berry
import HTTP

# a server on the Internet
if HTTP.open("https://example.com/api/data", "get", 1024, false, true)
  var code = HTTP.perform()  # below 0: no connection, or the certificate was refused
  if code == 200
    SLZB.log("Response: " .. HTTP.getResponse())
  end
  HTTP.close()
end
```
```berry
import HTTP
import FS

# a server with a self-signed certificate: its certificate, or the one of your own
# certificate authority, as a PEM file put on the device with the file manager
var f = FS.open("/be/server.pem")
var pem = f.read()
f.close()

if HTTP.open("https://192.168.1.20/api/status", "get", 1024, false, pem)
  SLZB.log("status: " .. HTTP.perform())
  HTTP.close()
end
```

To get the certificate of a server as PEM: `openssl s_client -connect 192.168.1.20:443 -showcerts` prints it between `-----BEGIN CERTIFICATE-----` and `-----END CERTIFICATE-----`. For a server whose certificate a certificate authority signed, give the authority's certificate (the next one in that output), not the server's own.

## Errors

`HTTP.perform()` returns the status code of the server's answer, or a number below 0 when there was no answer. That number is an error of the HTTP client, negated; for every failed connection it is the same one, `-28674` (`-CONST_ESP_ERR.HTTP_CONNECT`). Why the connection failed is in `HTTP.getLastError()` *(since v3.5.0)*:

| Case | `tls` | `mbedtls` | `certFlags` |
|------|-------|-----------|-------------|
| No answer within the timeout | `ESP_TLS_CONNECTION_TIMEOUT` | 0 | `nil` |
| The host name does not resolve | `ESP_TLS_CANNOT_RESOLVE_HOSTNAME` | 0 | `nil` |
| `cert` `true`: the certificate is not for this host | `MBEDTLS_SSL_HANDSHAKE_FAILED` | `X509_CERT_VERIFY_FAILED` | `BADCERT_CN_MISMATCH` |
| `cert` `true`: no public certificate authority issued the certificate | `MBEDTLS_SSL_HANDSHAKE_FAILED` | `X509_FATAL_ERROR` | `BADCERT_NOT_TRUSTED` |
| `cert` a PEM text: the certificate is refused | `MBEDTLS_SSL_HANDSHAKE_FAILED` | `X509_CERT_VERIFY_FAILED` | `nil` |

The names are constants of `CONST_ESP_ERR`, `CONST_MBEDTLS_ERR` and `CONST_MBEDTLS_X509`: all of them, with the status codes of `CONST_HTTP_STATUS`, are on the page [HTTP codes](httpcodes.md). `HTTP.errorName(code)` turns any of the numbers into its name:

```berry
import HTTP
import CONST_ESP_ERR
import CONST_MBEDTLS_ERR

if HTTP.open("https://example.com/api/data", "get", 1024, false, true)
  HTTP.setTimeout(10000)
  var code = HTTP.perform()

  if code < 0
    var err = HTTP.getLastError()
    # "ESP_ERR_HTTP_CONNECT: ESP_ERR_MBEDTLS_SSL_HANDSHAKE_FAILED, MBEDTLS_ERR_X509_CERT_VERIFY_FAILED"
    SLZB.log(HTTP.errorName(code) .. ": " .. HTTP.errorName(err["tls"]) .. ", " .. HTTP.errorName(err["mbedtls"]))

    if err["tls"] == CONST_ESP_ERR.ESP_TLS_CONNECTION_TIMEOUT
      # the server was too slow: try again later
    elif err["mbedtls"] == CONST_MBEDTLS_ERR.X509_CERT_VERIFY_FAILED || err["mbedtls"] == CONST_MBEDTLS_ERR.X509_FATAL_ERROR
      # the certificate was refused: do not send anything
    end
  end
  HTTP.close()
end
```

## API Reference

### Standard Mode

| Function | Description |
|----------|-------------|
| `HTTP.open(url:string, method:string, buffer:int, streamMode:bool?, cert:bool\|string?) -> bool` | Open the HTTP client. Returns `false` while the client is open: by this script (close it first) or by another one. `method`: `"get"`, `"post"` or `"put"` (**case sensitive**, `"put"` since v3.4.3.dev2). `buffer`: response buffer size in bytes (recommended max ~4096; U-series can use more). `streamMode`: set client to stream mode, optional `cert` *(since v3.5.0.dev1)*: `true` checks the server's certificate against the built-in list of public certificate authorities, a PEM text checks it against that certificate; left out or `false`, nothing is checked. A text that is no PEM certificate raises `value_error`. |
| `HTTP.perform() -> int` | Execute the request. Returns: `int` (HTTP status code, 200 = OK; below 0: no answer - an error of `CONST_ESP_ERR`, negated, see [Errors](#errors)). |
| `HTTP.getLastError() -> map` | What the last `HTTP.perform()` or `HTTP.completeStreamConfig()` failed with, see [details](#httpgetlasterror---map). Raises `value_error` when the client is not open: call it before `HTTP.close()`. Since v3.5.0. |
| `HTTP.errorName(code:int) -> string` | The name of a status code or an error code, whatever function it came from: `"HTTP_STATUS_NOT_FOUND"` for 404, `"ESP_ERR_HTTP_CONNECT"` for -28674 and for 28674, `"MBEDTLS_ERR_X509_CERT_VERIFY_FAILED"` for -9984. A number without a name comes back as text in hex. Needs no open client. The constants: [HTTP codes](httpcodes.md). Since v3.5.0. |
| `HTTP.getResponse() -> string` | Get the response text, up to `buffer` size. **Do not log responses longer than 1024 characters — this will crash!** |
| `HTTP.setPostData(data:string) -> bool` | Set the request body of a POST or PUT request. Without a `Content-Type` header set before, `application/x-www-form-urlencoded` is sent. |
| `HTTP.setHeader(name:string, value:string) -> bool` | Set a request header. Returns `false` when the client is not open or the header is too long (the limit is at the top of this page; the log says so) *(since v3.5.0)*. |
| `HTTP.setTimeout(ms:int) -> bool` | How long the client waits for the connection and for every read or write: 100 to 60000 ms, 2000 after `HTTP.open()`. Call it after `HTTP.open()`, before `HTTP.perform()` or `HTTP.completeStreamConfig()`; it holds until `HTTP.close()`. Raises `value_error` for a value outside the range or when the client is not open. A request made in a callback (a timer, a button, a webhook) holds the device up while it waits: keep the timeout short there. Since v3.5.0. |
| `HTTP.setMethod(method:string) -> bool` | Change method on an already-open client (**reuse API**): `"get"`, `"post"` or `"put"`. Switching to `"get"` drops the body set by `setPostData()` and the `Content-Type` header. |
| `HTTP.setUrl(url:string) -> bool` | Change URL on an already-open client (**reuse API**). |
| `HTTP.isOpened() -> bool` | Check if the client is currently open. |
| `HTTP.isStreamMode() -> bool` | Check if the client is in stream mode. |
| `HTTP.close() -> nil` | Close the client and free memory. |

### HTTP.getLastError() -> map

**Returns:** `map` with keys:

| Key | Type | Description |
|-----|------|-------------|
| `esp` | int | The error of the HTTP client, a value of `CONST_ESP_ERR` (`HTTP_CONNECT`, ...). `HTTP.perform()` returns this number negated. 0: the call worked. |
| `tls` | int | What the connection failed with, a value of `CONST_ESP_ERR` (`ESP_TLS_CONNECTION_TIMEOUT`, `MBEDTLS_SSL_HANDSHAKE_FAILED`, ...); also set for plain `http://`. 0: nothing. |
| `mbedtls` | int | The code of the TLS library behind `tls`, a value of `CONST_MBEDTLS_ERR` (below 0). 0: none. |
| `certFlags` | int | What the certificate check found wrong: bits of `CONST_MBEDTLS_X509`, 0 when the certificate passed. `nil` unless the certificate was checked against the built-in list (`cert` `true`) in that call. |

The map is about the last `HTTP.perform()` or `HTTP.completeStreamConfig()` of the open client; each of them starts it anew, with zeros.

### Stream Mode
Stream mode allows you to upload or download large amounts of data because it does not use internal buffer.

## Quick Example

```berry
import HTTP

# option if you need to send/receive a lot of data. Allows you to send/receive in small parts but is a bit more complicated to use
def stream_http_example()
  var payload = "post_data=test&post_data2=test2"

  # size(payload) - the amount of data to be sent. (for "get" it always 0)
  # We add 1 here because the string ends with a special terminator character that size() doesn't see.
  #
  # true - stream mode enabled
  HTTP.open("https://echo.free.beeceptor.com/", "post", size(payload), true)
  HTTP.setHeader("Test-header", "test value")
  HTTP.setHeader("Content-Type", "application/x-www-form-urlencoded")
  
  # HTTP.setPostData("post_data=test&post_data2=test2") does not work in stream mode
  
  HTTP.completeStreamConfig() # required in stream mode. call it after all headers set
  
  # here we write POST data
  # you can call this multiple times to send data in chunks but the total size must not be more than what you specified in open()
  HTTP.streamWriteString(payload)
  
  var code = HTTP.perform()
  SLZB.log("code: " .. code)
  
  if (code != 200)
    HTTP.close()
    return
  end
  
  # SLZB.log("response: " .. HTTP.getResponse()) does not work in stream mode
  
  var responseLen = HTTP.streamGetLen()
  SLZB.log("responseLen: " .. responseLen)
  
  if (responseLen == -1)
    SLZB.log("server returned chunked response! reading it in chunks...")
    var responseString = nil
    
    while (1)
      if (responseString != "")
        responseString = HTTP.streamReadString(128)
        SLZB.log("response chunk: " .. responseString)
        
      else
        break
      end
    end
    
    SLZB.log("done")
  
  else
    var responseString = HTTP.streamReadString(512)
    SLZB.log("response: " .. responseString)
    HTTP.streamFlush(0xff)
  end
  
  HTTP.close()
end

SLZB.log("Running stream example...")
stream_http_example()
```

| Function | Description |
|----------|-------------|
| `HTTP.streamReadBytes(count:int, buffer:bytes) -> int` | Read bytes from the stream into a `bytes` buffer. `buffer` size must be >= `count`. Returns actual bytes read. |
| `HTTP.streamReadString(count:int) -> string` | Read up to `count` bytes (max 16384 per call) from the stream as a string. May return fewer bytes than asked; returns `""` at the end of the response or on a read error — always check for `""` in read loops. |
| `HTTP.streamFlush(count:int?) -> nil` | Discard the rest of the response body. `count` is not used: everything that is left is discarded. |
| `HTTP.streamWriteString(data:string) -> nil` | Write string to stream. |
| `HTTP.streamWriteBytes(data:bytes) -> nil` | Write bytes to stream. |
| `HTTP.completeStreamConfig() -> nil` | Call this after the client settings are complete (headers and timeout are set): it connects and sends the request headers. For another request with the same client call `setUrl()` and this function again; what was not read of the previous response is discarded *(since v3.5.0.dev1: before, a response that was not read to its end restarted the device on the next request or came out in front of the next response)*. |
| `HTTP.streamGetLen() -> int` | Returns response size (from `Content-Length` header). Wil return -1 for chunked response. |

## See Also

- [HTTP_CLIENT — HTTP client class](httpclient.md) — Clients of a script's own: no waiting for other scripts, several requests at the same time
- [HTTP codes — constants and names](httpcodes.md) — Status codes and error codes as constants to compare a result with
- [WEBSERVER — Incoming HTTP requests](webserver.md) — For receiving requests *on* your device
- [MQTT — Messaging](mqtt.md) — Alternative communication channel
- [Example: HTTP GET](../../examples/http_client/http_get.be)
- [Example: HTTP POST](../../examples/http_client/http_post.be)
- [Example: Stream mode HTML parser](https://github.com/Tarik2142/slzb-outage-commander/blob/main/parser.be)
