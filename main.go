package main

import (
	"bytes"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"embed"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

//go:embed public/app.css
//go:embed public/app.js
//go:embed public/catalog.js
//go:embed public/core.js
//go:embed public/events.js
//go:embed public/identity.js
//go:embed public/index.html
//go:embed public/lobe-license.txt
//go:embed public/logo.svg
//go:embed public/lucide-license.txt
//go:embed public/navigation.js
//go:embed public/phone.js
//go:embed public/resources.js
//go:embed public/transfer.js
//go:embed public/views.js
//go:embed public/wall.svg
var files embed.FS
var dir, code string
var mu sync.Mutex
var sessions = map[string]time.Time{}
var failures []time.Time

const limit = 16 << 20

func random() string {
	b := make([]byte, 24)
	rand.Read(b)
	return base64.RawURLEncoding.EncodeToString(b)
}
func atomic(name string, b []byte) error {
	f, e := os.CreateTemp(dir, ".write-")
	if e != nil {
		return e
	}
	defer os.Remove(f.Name())
	_, e = f.Write(b)
	if e == nil {
		e = f.Sync()
	}
	ce := f.Close()
	if e != nil {
		return e
	}
	if ce != nil {
		return ce
	}
	if e = os.Rename(f.Name(), filepath.Join(dir, name)); e != nil {
		return e
	}
	if d, err := os.Open(dir); err == nil {
		d.Sync()
		d.Close()
	}
	return nil
}
func env(k, d string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return d
}
func initStore() {
	dir = env("DATA_DIR", "/data")
	if err := os.MkdirAll(dir, 0700); err != nil {
		log.Fatal(err)
	}
	code = os.Getenv("MIMAJI_ACCESS")
	if code == "" {
		b, err := os.ReadFile(filepath.Join(dir, "access.txt"))
		if os.IsNotExist(err) {
			code = random()
			if err := atomic("access.txt", []byte(code+"\n")); err != nil {
				log.Fatal(err)
			}
		} else if err != nil {
			log.Fatal(err)
		} else {
			code = strings.TrimSpace(string(b))
		}
		log.Println("Access code is in the mounted data directory: access.txt")
	}
	if len(code) < 20 {
		log.Fatal("Access code requires at least 20 bytes")
	}
}

type Box struct {
	Format string `json:"format"`
	Salt   string `json:"salt"`
	IV     string `json:"iv"`
	CT     string `json:"ct"`
}

func valid(body []byte) bool {
	var box Box
	d := json.NewDecoder(bytes.NewReader(body))
	d.DisallowUnknownFields()
	if d.Decode(&box) != nil || d.Decode(&struct{}{}) != io.EOF || box.Format != "mimaji-1" {
		return false
	}
	size := func(s string) int {
		b, e := base64.StdEncoding.DecodeString(s)
		if e != nil {
			return -1
		}
		return len(b)
	}
	return size(box.Salt) == 16 && size(box.IV) == 12 && size(box.CT) > 16
}
func tag(b []byte) string { return fmt.Sprintf("\"%x\"", sha256.Sum256(b)) }
func api(w http.ResponseWriter, r *http.Request) {
	fail := func(status int) { http.Error(w, http.StatusText(status), status) }
	if r.Header.Get("X-Mimaji") != "1" || r.Header.Get("Sec-Fetch-Site") == "cross-site" {
		fail(403)
		return
	}
	mu.Lock()
	defer mu.Unlock()
	now := time.Now()
	for s, t := range sessions {
		if !now.Before(t) {
			delete(sessions, s)
		}
	}
	cookie := func(value string, age int) {
		http.SetCookie(w, &http.Cookie{Name: "mmj", Value: value, Path: "/", HttpOnly: true, Secure: true, SameSite: http.SameSiteStrictMode, MaxAge: age})
	}
	sid := ""
	if c, e := r.Cookie("mmj"); e == nil {
		sid = c.Value
	}
	if r.URL.Path == "/api/connect" && r.Method == "POST" {
		for len(failures) > 0 && now.Sub(failures[0]) > time.Minute {
			failures = failures[1:]
		}
		if len(failures) >= 10 {
			fail(429)
			return
		}
		data, err := io.ReadAll(http.MaxBytesReader(w, r.Body, 512))
		if err != nil || subtle.ConstantTimeCompare(data, []byte(code)) != 1 {
			failures = append(failures, now)
			fail(401)
			return
		}
		delete(sessions, sid)
		id := random()
		sessions[id] = now.Add(7 * 24 * time.Hour)
		cookie(id, 604800)
		w.WriteHeader(204)
		return
	}
	if _, ok := sessions[sid]; !ok {
		fail(401)
		return
	}
	if r.URL.Path == "/api/logout" && r.Method == "POST" {
		delete(sessions, sid)
		cookie("", -1)
		w.WriteHeader(204)
		return
	}
	if r.URL.Path != "/api/vault" {
		fail(404)
		return
	}
	current, err := os.ReadFile(filepath.Join(dir, "vault.json"))
	missing := os.IsNotExist(err)
	if !missing && (err != nil || !valid(current)) {
		fail(500)
		return
	}
	switch r.Method {
	case "GET":
		if missing {
			w.WriteHeader(204)
			return
		}
		et := tag(current)
		w.Header().Set("ETag", et)
		if r.Header.Get("If-None-Match") == et {
			w.WriteHeader(304)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(current)
	case "PUT":
		if missing && r.Header.Get("If-None-Match") != "*" || !missing && r.Header.Get("If-Match") != tag(current) {
			fail(412)
			return
		}
		b, e := io.ReadAll(http.MaxBytesReader(w, r.Body, limit))
		if e != nil {
			fail(413)
			return
		}
		if !valid(b) {
			fail(400)
			return
		}
		if !missing {
			n := fmt.Sprintf("previous-%019d.json", now.UnixNano())
			if atomic(n, current) != nil {
				fail(500)
				return
			}
		}
		if atomic("vault.json", b) != nil {
			fail(500)
			return
		}
		old, _ := filepath.Glob(filepath.Join(dir, "previous-*.json"))
		for len(old) > 10 {
			os.Remove(old[0])
			old = old[1:]
		}
		w.Header().Set("ETag", tag(b))
		w.WriteHeader(204)
	default:
		fail(405)
	}
}
func main() {
	initStore()
	root, _ := fs.Sub(files, "public")
	static := http.FileServer(http.FS(root))
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("Cache-Control", "no-store")
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("X-Frame-Options", "DENY")
		h.Set("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'; object-src 'none'")
		if r.URL.Path == "/healthz" {
			io.WriteString(w, "ok")
			return
		}
		if strings.HasPrefix(r.URL.Path, "/api/") {
			api(w, r)
			return
		}
		static.ServeHTTP(w, r)
	})
	s := http.Server{Addr: env("LISTEN", ":8080"), Handler: handler, ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 25 * time.Second, WriteTimeout: 40 * time.Second, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 16384}
	log.Println("Mimaji 1.0.6", s.Addr)
	if cert := os.Getenv("TLS_CERT"); cert != "" {
		log.Fatal(s.ListenAndServeTLS(cert, os.Getenv("TLS_KEY")))
	}
	log.Fatal(s.ListenAndServe())
}
