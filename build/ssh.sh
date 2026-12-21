#!/bin/sh
exec ssh -i "$(dirname "$0")/vm_key" -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR root@127.0.0.1 "$@"
