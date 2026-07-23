# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A minimal Docker image (`deba12/pptp-client`, based on Debian 13 "trixie") that dials a PPTP VPN
server using `pptp-linux`/`pppd`. Built primarily to test
[docker-pptpd](../docker-pptpd)'s `SINGLE` (single-client point-to-point tunnel) mode, but works
against any MS-CHAPv2 + MPPE-128 PPTP server. There is no application code to build/lint/test —
the repo consists of a Dockerfile and an entrypoint shell script.

## Architecture

- `Dockerfile` — installs `pptp-linux`, `ppp`, and `iproute2` (pppd's `ip-up` scripts call
  `/bin/ip`; without it, pppd's IPv6 setup steps fail with `sh: 1: /bin/ip: not found`) via apt,
  copies `docker-entrypoint.sh` to `/`.
- `docker-entrypoint.sh` — runs at container start:
  - Requires `SERVER_IP`, `USER`, `PASS` env vars (exits via `: "${VAR:?...}"` if unset).
  - Renders `/etc/ppp/peers/pptp-client` from those env vars: `pty "pptp ${SERVER_IP}
    --nolaunchpppd"`, MS-CHAPv2 + MPPE-128 only (mirrors the server's `options.pptp`),
    `nodefaultroute` (critical under `--net=host` — without it pppd would replace the *host's*
    real default route, since the container shares the host network namespace), and
    `persist`/`maxfail 0`/`holdoff ${RECONNECT_DELAY}` so a dropped tunnel (e.g. the server
    killing the session in `SINGLE` mode) reconnects automatically without restarting the
    container.
  - Appends a `chap-secrets` line for `USER`/`PASS` (skips if the user already exists), same
    idempotency pattern as the server's entrypoint.
  - If invoked with `client_run` (the default `CMD`): `exec pppd call pptp-client nodetach`;
    otherwise execs whatever command was passed (allows overriding the container command).
  - Runs under `/bin/sh` (dash on Debian) — avoid bashisms like `[[ ]]` or `echo -e`.

## Runtime configuration (env vars, see entrypoint)

- `SERVER_IP` (required) — address of the PPTP server to dial.
- `USER`, `PASS` (required) — client chap-secrets credentials, must match a user configured on
  the server.
- `RECONNECT_DELAY` — seconds between reconnect attempts (`holdoff`). Default `3`.

## Required container privileges

`--cap-add=NET_ADMIN` alone is **not** sufficient — pppd fails with `Couldn't set tty to PPP
discipline: Operation not permitted`. Verified in testing: `--cap-add=NET_ADMIN
--cap-add=SYS_ADMIN --device=/dev/ppp` works without needing full `--privileged`.

## Testing changes

There's no test suite. To validate changes, build the image and run it against a docker-pptpd
server (see `../docker-pptpd/CLAUDE.md`), both with `--net=host` on the same Docker host so the
client can reach the server and `ppp0` is visible on the host:

```
docker build -t deba12/pptp-client .

docker run -d --cap-add=NET_ADMIN --cap-add=SYS_ADMIN --device=/dev/ppp --net=host \
  -e SERVER_IP=127.0.0.1 -e USER=test -e PASS=test --name=pptp-client deba12/pptp-client
docker logs -f pptp-client
docker exec pptp-client ip -4 addr show ppp0
```

## Upstream issues found and fixed (docker-pptpd, not this repo)

Testing this client against docker-pptpd's `SINGLE` mode surfaced bugs where the documented "a
new client connection preempts/kills the previous session" behavior did not actually work — all
fixed in `../docker-pptpd` (see its CLAUDE.md "Single-client tunnel mode" section for the full
detail):

1. `pptpd` rejects a new call at the control-channel level (before `pppd`/`ip-up` ever runs) if
   its `remoteip` pool has no free address, so with a single-address pool the kill hook never got
   a chance to fire.
2. Debian's `/etc/ppp/ip-up` clears the environment before running `ip-up.d/` scripts, so the
   kill hook's `SINGLE` env var check was always false and the hook silently never ran, in any
   mode, ever. Fixed by checking a marker file instead.
3. An initial fix for #1 (giving pptpd a 2-address pool) worked but let the client's assigned IP
   alternate between `REMOTE_IP` and `REMOTE_IP + 1` across reconnects. Replaced with pptpd's
   `delegate` option + a pinned IP in `chap-secrets`, which removes the pool-based admission
   check entirely and always assigns the exact same `REMOTE_IP`/`LOCAL_IP` pair.

Re-verified end-to-end with two `pptp-client` containers dialing the same `SINGLE` server: the
second connection reliably kills the first (`LCP terminated by peer`, `Modem hangup` in the first
client's log), exactly one session remains once only one client keeps retrying, and repeated
fresh reconnects all land on the identical `REMOTE_IP`/`LOCAL_IP` pair.
