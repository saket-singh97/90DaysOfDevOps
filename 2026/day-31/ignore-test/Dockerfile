FROM alpine:3.23

# copy the whole build context, then show what actually arrived
COPY . /context

CMD ["find", "/context", "-maxdepth", "1"]
