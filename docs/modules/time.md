# TIME — Date and Time

> Available since: v3.0.6

Get accurate date and time from the internal clock with NTP synchronization, respecting your configured time zone and daylight saving time.

## Quick Example

```berry
import TIME

TIME.waitSync(0xff)  # wait for NTP sync

var t = TIME.getAll()
SLZB.log("Time: " .. t["hour"] .. ":" .. t["min"] .. ":" .. t["sec"])
SLZB.log("Date: " .. t["year"] .. "-" .. t["month"] .. "-" .. t["day"])
```

## API Reference

| Function | Description |
|----------|-------------|
| `TIME.waitSync(timeout:int) -> bool` | Wait for NTP time synchronization. Max 254 seconds. Use `255` to wait forever. Returns instantly if already synced. Returns: `bool` (`false` if timed out). |
| `TIME.getAll() -> map` | Get full date and time. Returns `nil` if time is not yet synced. |
| `TIME.getTime() -> map` | Get time only. |
| `TIME.getEpoch() -> int` | Get Unix time: seconds since 1970-01-01 00:00 UTC, the same in every time zone. Returns `nil` if time is not yet synced. *(since v3.5.0.dev1)* |

### Return value structure

`TIME.getAll()` returns:
```
{year, month, day, hour, min, sec, weekday}
```

`TIME.getTime()` returns:
```
{hour, min, sec}
```

**Note:** `weekday` counts from Sunday (Sunday = 0).

## See Also

- [SLZB — Core Functions](slzb.md) — `SLZB.millis()` for relative timing (uptime)
- [Example: Reboot at 3 AM](../../examples/time/reboot_at_3am.be)
- [Example: Log date and time](../../examples/time/log_datetime.be)
- [Example: Wake-up alarm](../../examples/time/alarm.be) — gradual LED brightness + buzzer on a schedule
