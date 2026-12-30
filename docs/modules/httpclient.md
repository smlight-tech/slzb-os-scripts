# HTTP_CLIENT — HTTP Client Class

> Available since: v3.5.0 · ESP32-S3 devices only (U series, Ultima)

HTTP/HTTPS clients of a script's own. The [HTTP](http.md) module has one client that all scripts share: a script waits while another one uses it. An `HTTP_CLIENT` waits for nobody, and one script can have several: a long-lived connection that streams events next to ordinary requests, or requests to two servers that must not wait for each other.

`HTTP_CLIENT` is a **class**: create an instance with `HTTP_CLIENT()`, each one is an independent client with the functions of the `HTTP` module.

## Quick Example

```berry
import NETWORK

NETWORK.waitReady(0xff)

var a = HTTP_CLIENT()
var b = HTTP_CLIENT()

# a waits for a slow answer, b is used meanwhile
# stream mode: the third argument is the size of the request body, 0 for a GET; the certificate is checked
if a.open("https://example.com/slow", "get", 0, true, true)
  a.setTimeout(30000)
  a.completeStreamConfig()

  if b.open("http://192.168.1.20/status", "get", 1024)
    if b.perform() == 200
      SLZB.log("status: " .. b.getResponse())
    end
    b.close()
  end

  if a.perform() == 200
    SLZB.log("slow answer: " .. a.streamReadString(256))
  end
  a.close()
end
```

## API Reference

### Class HTTP_CLIENT

An HTTP client of its own. Constructor: `HTTP_CLIENT()` — creates a client that is not open. Every function works as the one of the same name in the [HTTP](http.md) module, where the details are.

| Function | Description |
|----------|-------------|
| `HTTP_CLIENT.open(url:string, method:string, buffer:int, streamMode:bool?, cert:bool\|string?) -> bool` | Open the client. `method`: `"get"`, `"post"` or `"put"`. `buffer`: response buffer size in bytes; in stream mode the size of the request body instead (0 for a GET). `streamMode`: stream mode. `cert`: `true` checks the server's certificate against the built-in list of public certificate authorities, a PEM text against that certificate. Returns `false` when this client is open already (close it first) or when 4 `HTTP_CLIENT` instances are open on the device. |
| `HTTP_CLIENT.perform() -> int` | Execute the request. Returns: `int` (HTTP status code, 200 = OK; below 0: no connection, a timeout, or the certificate was refused). |
| `HTTP_CLIENT.getLastError() -> map` | What this client's last `perform()` or `completeStreamConfig()` failed with: the keys `esp`, `tls`, `mbedtls` and `certFlags` of [`HTTP.getLastError()`](http.md#httpgetlasterror---map). `HTTP.errorName(code)` names the numbers; the constants are on the page [HTTP codes](httpcodes.md). |
| `HTTP_CLIENT.getResponse() -> string` | Get the response text, up to `buffer` size. Not in stream mode. |
| `HTTP_CLIENT.setPostData(data:string) -> bool` | Set the request body of a POST or PUT request. Not in stream mode. |
| `HTTP_CLIENT.setHeader(name:string, value:string) -> bool` | Set a request header. Returns `false` when the client is not open or the header is too long: name and value up to 2041 bytes together (the log says so). |
| `HTTP_CLIENT.setTimeout(ms:int) -> bool` | How long the client waits for the connection and for every read or write: 100 to 60000 ms, 2000 after `open()`. It holds until `close()`. |
| `HTTP_CLIENT.setMethod(method:string) -> bool` | Change the method of an open client: `"get"`, `"post"` or `"put"`. |
| `HTTP_CLIENT.setUrl(url:string) -> bool` | Change the URL of an open client, for another request on the same connection. |
| `HTTP_CLIENT.isOpened() -> bool` | `true` while the client is open. |
| `HTTP_CLIENT.isStreamMode() -> bool` | `true` when the client was opened in stream mode. |
| `HTTP_CLIENT.close() -> nil` | Close the client and its connection. The instance stays usable: call `open()` again. |
| `HTTP_CLIENT.completeStreamConfig() -> int` | Stream mode: connect and send the request headers, after the headers and the timeout are set. Returns: `int` (1 connected, 0 not). |
| `HTTP_CLIENT.streamReadBytes(len:int, buffer:bytes) -> int` | Stream mode: read up to `len` bytes of the response into `buffer`. Returns: `int` (bytes read). |
| `HTTP_CLIENT.streamReadString(len:int) -> string` | Stream mode: read up to `len` bytes of the response as a string (at most 16384). |
| `HTTP_CLIENT.streamWriteString(data:string) -> int` | Stream mode: write a string to the request body. |
| `HTTP_CLIENT.streamWriteBytes(data:bytes) -> int` | Stream mode: write bytes to the request body. |
| `HTTP_CLIENT.streamFlush(count:int?) -> nil` | Stream mode: discard up to `count` bytes of the response that were not read. |
| `HTTP_CLIENT.streamGetLen() -> int` | Stream mode: response size from the `Content-Length` header, -1 for a chunked response. |

## Notes

- ESP32-S3 devices only (U series, MRU, Ultima).
- No `import` is needed — `HTTP_CLIENT` is a global class, just call `HTTP_CLIENT()`.
- At most 4 `HTTP_CLIENT` instances are open at a time on the device, for all scripts together; the shared client of the `HTTP` module is not counted. `open()` returns `false` above that, and the log says so. An HTTPS client holds about 50 KB of memory while it is open.
- A function other than `open()`, `isOpened()`, `isStreamMode()` and `close()` raises `value_error` (`please call open() first`) on a client that is not open.
- A client belongs to the script that opened it: other scripts cannot use or close it.
- Call `close()` as soon as a request is done. A client that is left open is closed by the garbage collector once nothing refers to its instance, at the latest when the script stops.
- A request made in a callback (a timer, a button, a webhook) holds the device up while it waits: keep the timeout short there.

## See Also

- [HTTP — HTTP Client](http.md) — The same functions on the client all scripts share, with all the details
- [TCP_CLIENT — Raw TCP Client Class](tcpclient.md) — For services that speak plain TCP instead of HTTP
