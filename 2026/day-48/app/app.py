import os

from flask import Flask, jsonify

app = Flask(__name__)

# the pipeline passes the commit in at build time, see the Dockerfile
COMMIT = os.environ.get("COMMIT", "local")


@app.get("/")
def home():
    return jsonify(message="Hello from my capstone pipeline", commit=COMMIT)


@app.get("/health")
def health():
    return jsonify(status="ok")
