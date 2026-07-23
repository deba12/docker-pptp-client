**Warning**: The PPTP protocol is inherently insecure

# VPN (PPTP) client for Docker

A minimal Docker image that dials a PPTP VPN server using `pptp-linux`/`pppd`. Built primarily
to test [docker-pptpd](../docker-pptpd)'s `SINGLE` (single-client point-to-point tunnel) mode,
but works against any MS-CHAPv2 + MPPE-128 PPTP server.

## Starting the VPN client

```
docker run -d --cap-add=NET_ADMIN --device=/dev/ppp --net=host \
  -e SERVER_IP=1.2.3.4 -e USER=test -e PASS=test --name=pptp-client deba12/pptp-client
docker logs -f pptp-client
```

`--net=host` is required so the container can reach the server the same way the host would, and
so the `ppp0` interface it creates is visible on the host. The peer config sets
`nodefaultroute` so the tunnel never replaces the host's real default route.

## Environment variables

* `SERVER_IP` (required) - address of the PPTP server to dial.
* `USER`, `PASS` (required) - client chap-secrets credentials, must match a user configured on
  the server.
* `RECONNECT_DELAY` - seconds to wait between reconnect attempts (`holdoff`). Default `3`.

The client is configured to `persist` indefinitely (`maxfail 0`), so a dropped tunnel (e.g. the
server killing the session in `SINGLE` mode when a new client connects) is retried
automatically without restarting the container.

## Testing against docker-pptpd's SINGLE mode

Run both containers with `--net=host` on the same Docker host:

```
docker run -d --cap-add=NET_ADMIN --device=/dev/ppp --net=host \
  -e SINGLE=1 -e USER=test -e PASS=test -e REMOTE_IP=172.31.255.100 \
  --name=pptpd-tun deba12/pptpd

docker run -d --cap-add=NET_ADMIN --device=/dev/ppp --net=host \
  -e SERVER_IP=127.0.0.1 -e USER=test -e PASS=test --name=pptp-client deba12/pptp-client

docker logs -f pptp-client
```

To confirm the server's "new connection preempts the old one" behavior, start a second client
container (or restart the first) while the first is still connected - the server should kill the
first session and the tunnel should re-establish.

## Troubleshooting

In case of permission denied inside the container, try running it with `--privileged` instead of
`--cap-add=NET_ADMIN --device=/dev/ppp`.
