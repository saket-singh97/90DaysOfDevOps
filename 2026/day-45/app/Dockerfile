FROM nginx:1.30-alpine
# the pipeline sends the short commit id, a build on my laptop says "local"
ARG COMMIT=local
COPY index.html /usr/share/nginx/html/index.html
RUN sed -i "s/__COMMIT__/$COMMIT/" /usr/share/nginx/html/index.html
