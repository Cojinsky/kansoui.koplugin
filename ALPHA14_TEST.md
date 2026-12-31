# Alpha 14
- Cover jobs no longer wait for counts; partial repaint coalesced per job type. Counts start after cover extraction.
- Start queue on next UI tick.
- Use native file manager close method; close overlay before native exit.
- Rebuild native tab on menu opening outside Kanso; retain active menu table.
- Cache hit/miss/save diagnostics in KOReader log.
- Device acceptance: cold start, warm return, disk cache after restart, menu toggles, native logo, close Kanso, exit KOReader, one full refresh, reading progress.
- Runtime Lua and hardware tests not performed. Magnifier unchanged.
