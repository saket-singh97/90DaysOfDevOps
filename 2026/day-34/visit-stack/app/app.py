import os
import socket

import psycopg
import redis
from flask import Flask

MESSAGE = "Hello from Day 34, version 1"

app = Flask(__name__)
cache = redis.Redis(host="redis", port=6379)


@app.route("/")
def home():
    visits = cache.incr("visits")
    with psycopg.connect(
        host="postgres",
        dbname=os.environ["POSTGRES_DB"],
        user=os.environ["POSTGRES_USER"],
        password=os.environ["POSTGRES_PASSWORD"],
    ) as conn:
        db_time = conn.execute("SELECT now()::time(0)").fetchone()[0]
    return f"{MESSAGE} | visit {visits} | db time {db_time} | container {socket.gethostname()}\n"
