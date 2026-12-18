FROM alpine:3.25
# the same tar file, put in the image two ways
COPY note.tar.gz /by-copy/
ADD note.tar.gz /by-add/
CMD ["sh", "-c", "ls /by-copy /by-add && cat /by-add/note.txt"]
