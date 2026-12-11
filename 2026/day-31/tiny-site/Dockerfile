FROM alpine:3.23

# busybox httpd lives in busybox-extras on alpine
RUN apk add --no-cache busybox-extras

# the web root, httpd serves the current folder
WORKDIR /srv/site

COPY index.html .

# runs at build time, so this timestamp is frozen into the image
RUN date -u > built-at.txt

EXPOSE 3000

# -f keeps httpd in the foreground, -v logs each request
CMD ["busybox-extras", "httpd", "-f", "-v", "-p", "3000"]
