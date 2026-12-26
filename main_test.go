package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
	"time"
)

// Deliberately synthetic envelopes. The server never sees a master password.
func sampleBox(value byte) []byte {
	field := func(n int) string { return base64.StdEncoding.EncodeToString(bytes.Repeat([]byte{value}, n)) }
	buf, _ := json.Marshal(Box{"mimaji-1", field(16), field(12), field(64)})
	return buf
}

func testSession(t *testing.T) *http.Cookie {
	t.Helper()
	t.Setenv("DATA_DIR", t.TempDir())
	t.Setenv("MIMAJI_ACCESS", "")
	sessions = map[string]time.Time{}
	failures = nil
	initStore()
	r := httptest.NewRequest("POST", "/api/connect", bytes.NewBufferString(code))
	r.Header.Set("X-Mimaji", "1")
	w := httptest.NewRecorder()
	api(w, r)
	cookies := w.Result().Cookies()
	if w.Code != 204 || len(cookies) != 1 || !cookies[0].HttpOnly || !cookies[0].Secure || cookies[0].SameSite != http.SameSiteStrictMode {
		t.Fatal("session creation or cookie flags")
	}
	return cookies[0]
}

func requestVault(c *http.Cookie, method string, data []byte, match string) *httptest.ResponseRecorder {
	r := httptest.NewRequest(method, "/api/vault", bytes.NewReader(data))
	r.AddCookie(c)
	r.Header.Set("X-Mimaji", "1")
	if match == "*" || method == "GET" {
		r.Header.Set("If-None-Match", match)
	} else {
		r.Header.Set("If-Match", match)
	}
	w := httptest.NewRecorder()
	api(w, r)
	return w
}

func TestSessionLifecycle(t *testing.T) {
	c := testSession(t)
	if requestVault(c, "GET", nil, "").Code != 204 {
		t.Fatal("expected an empty store")
	}
	r := httptest.NewRequest("POST", "/api/logout", nil)
	r.AddCookie(c)
	r.Header.Set("X-Mimaji", "1")
	w := httptest.NewRecorder()
	api(w, r)
	if w.Code != 204 || requestVault(c, "GET", nil, "").Code != 401 {
		t.Fatal("logout must invalidate the previous session")
	}
}

func TestConcurrentEditing(t *testing.T) {
	c := testSession(t)
	first := sampleBox(1)
	if requestVault(c, "PUT", first, "*").Code != 204 || requestVault(c, "GET", nil, tag(first)).Code != 304 {
		t.Fatal("create and conditional fetch")
	}
	if requestVault(c, "PUT", []byte("{}"), tag(first)).Code != 400 || !bytes.Equal(requestVault(c, "GET", nil, "").Body.Bytes(), first) {
		t.Fatal("invalid write changed the store")
	}
	out := make(chan *httptest.ResponseRecorder, 2)
	for _, v := range []byte{2, 3} {
		go func(v byte) { out <- requestVault(c, "PUT", sampleBox(v), tag(first)) }(v)
	}
	a, b := <-out, <-out
	if a.Code == 412 {
		a, b = b, a
	}
	saved := requestVault(c, "GET", nil, "")
	if a.Code != 204 || b.Code != 412 || saved.Code != 200 || tag(saved.Body.Bytes()) != a.Header().Get("ETag") {
		t.Fatal("expected one successful edit and one conflict")
	}
}

func TestSnapshotRetentionAndRestart(t *testing.T) {
	c := testSession(t)
	match := "*"
	for i := byte(1); i <= 13; i++ {
		w := requestVault(c, "PUT", sampleBox(i), match)
		if w.Code != 204 {
			t.Fatalf("save %d: %d", i, w.Code)
		}
		match = w.Header().Get("ETag")
	}
	files, err := filepath.Glob(filepath.Join(dir, "previous-*.json"))
	if err != nil || len(files) != 10 {
		t.Fatalf("snapshot count %d", len(files))
	}
	for i, name := range files {
		b, err := os.ReadFile(name)
		if err != nil || !bytes.Equal(b, sampleBox(byte(i+3))) {
			t.Fatalf("snapshot %d", i)
		}
	}
	previous := code
	sessions = map[string]time.Time{}
	initStore()
	buf, err := os.ReadFile(filepath.Join(dir, "vault.json"))
	if err != nil || previous != code || !bytes.Equal(buf, sampleBox(13)) || requestVault(c, "GET", nil, "").Code != 401 {
		t.Fatal("unexpected restart state")
	}
}
