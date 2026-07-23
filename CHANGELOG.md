# Changelog

## Unreleased

### Added

- Initial `deba12/pptp-client` Docker image (Debian 13 + `pptp-linux`/`ppp`/`iproute2`): dials a
  PPTP VPN server from `SERVER_IP`/`USER`/`PASS` env vars, with `persist`/`maxfail
  0`/`RECONNECT_DELAY` for automatic reconnection. Built to test docker-pptpd's `SINGLE`
  (single-client point-to-point tunnel) mode.
