const os = require("os");
const express = require("express");
const { MongoClient } = require("mongodb");

const client = new MongoClient(process.env.MONGO_URL);
const app = express();
app.use(express.urlencoded({ extended: false }));

let books;

// keep user input from being read as HTML
const safe = (text) =>
  String(text).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

app.get("/", async (req, res) => {
  const list = await books.find().sort({ _id: -1 }).toArray();
  const items = list.map((b) => `<li>${safe(b.title)}</li>`).join("");
  res.send(`<!doctype html>
<title>Book Shelf</title>
<h1>My Book Shelf</h1>
<form method="post" action="/add">
  <input name="title" placeholder="Book title" required>
  <button>Add</button>
</form>
<ul>${items}</ul>
<p>${list.length} books, served by container ${os.hostname()}</p>
`);
});

app.post("/add", async (req, res) => {
  const title = (req.body.title || "").trim().slice(0, 200);
  if (title) await books.insertOne({ title, added: new Date() });
  res.redirect("/");
});

client.connect().then(() => {
  books = client.db("shelf").collection("books");
  app.listen(3000, () => console.log("book-shelf is running on port 3000"));
});
