FROM python:3.13-slim

WORKDIR /app
COPY requirements.txt .
# pip is only needed to install. it carries its own old copies of
# msgpack, urllib3 and setuptools, and Trivy flags them. so remove it.
RUN pip install --no-cache-dir -r requirements.txt \
    && pip uninstall -y pip
COPY app.py .

# the pipeline sends the short commit id, a build on my laptop says "local"
ARG COMMIT=local
ENV COMMIT=$COMMIT

EXPOSE 8000
CMD ["gunicorn", "-b", "0.0.0.0:8000", "app:app"]
