FROM python:3.13-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app.py .

# the pipeline sends the short commit id, a build on my laptop says "local"
ARG COMMIT=local
ENV COMMIT=$COMMIT

EXPOSE 8000
CMD ["gunicorn", "-b", "0.0.0.0:8000", "app:app"]
