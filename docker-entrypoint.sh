#!/bin/sh
set -e

: "${SERVER_IP:?SERVER_IP env var is required (pptpd server address)}"
: "${USER:?USER env var is required (chap-secrets client name)}"
: "${PASS:?PASS env var is required (chap-secrets password)}"
: "${RECONNECT_DELAY:=3}"

PEER_NAME="pptp-client"

cat > /etc/ppp/peers/${PEER_NAME} <<EOF
pty "pptp ${SERVER_IP} --nolaunchpppd"
name ${USER}
remotename pptpd
require-mppe-128
require-mschap-v2
refuse-pap
refuse-chap
refuse-mschap
nodefaultroute
noauth
lock
nobsdcomp
novj
novjccomp
persist
maxfail 0
holdoff ${RECONNECT_DELAY}
EOF

if ! grep -q -E "^${USER}[[:space:]]" /etc/ppp/chap-secrets 2>/dev/null; then
    printf "%s\tpptpd\t%s\t*\n" "${USER}" "${PASS}" >> /etc/ppp/chap-secrets
fi

printf "\n## Connecting to %s as %s (peer: %s) ##\n\n" "${SERVER_IP}" "${USER}" "${PEER_NAME}"

if [ "$1" = "client_run" ]; then
    exec pppd call "${PEER_NAME}" nodetach
else
    exec "$@"
fi
