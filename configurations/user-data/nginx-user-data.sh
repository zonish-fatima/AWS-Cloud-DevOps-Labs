#!/bin/bash
set -euxo pipefail
yum update -y
yum install -y nginx
systemctl enable --now nginx
echo "<h1>Hello from Nginx</h1>" > /usr/share/nginx/html/index.html
