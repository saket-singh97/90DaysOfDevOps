#!/bin/bash
set -e

echo "before the error"
ls /does-not-exist
echo "after the error (this never prints)"
