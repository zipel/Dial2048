/* The rules of Dial 2048 in C, as the reference for the watch app, and four computer players.
     clang -O2 -o /tmp/rules tools/rules.c
     /tmp/rules balance            how far each player gets
     /tmp/rules games > resources-test/games.json   random games with a checksum per move, replayed by source/Tests.mc
   Six spokes, three rings, stacks grow from the rim inwards. A number is kept as its power of two: 1 is 2, 11 is 2048. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { SPOKES = 6, RINGS = 3 };
typedef struct { int c[SPOKES][RINGS + 1], n[SPOKES], now, next, drops; long score, seed; } Dial;

static int draw(Dial *d, int n) { d->seed = d->seed * 48271 % 2147483647; return (int)(d->seed % n); }

/* 2, 4 and 8 at first, 16 after 40 numbers, 32 after 100. Small ones come more often. The same for everyone with the same seed. */
static int pick(Dial *d) {
  int high = d->drops < 40 ? 3 : d->drops < 100 ? 4 : 5, all = 0;
  for (int i = 1; i <= high; i++) all += high - i + 2;
  int x = draw(d, all);
  for (int i = 1; i < high; i++) { x -= high - i + 2; if (x < 0) return i; }
  return high;
}
static void begin(Dial *d, long seed) { memset(d, 0, sizeof *d); d->seed = seed; for (int i = 0; i < 5; i++) draw(d, 2); d->now = pick(d); d->next = pick(d); }
static int takes(const Dial *d, int s) { return d->n[s] < RINGS || d->c[s][RINGS - 1] == d->now; }
static void drop_out(Dial *d, int s, int r) { for (int k = r; k < d->n[s] - 1; k++) d->c[s][k] = d->c[s][k + 1]; d->n[s]--; }
static int same(const Dial *d, int s, int r, int v) { return r >= 0 && r < d->n[s] && d->c[s][r] == v; }

/* Puts the number on a spoke and joins until nothing equal touches. Returns how many numbers went into others. */
static int put(Dial *d, int s) {
  int r, joined = 0;
  if (d->n[s] < RINGS) { r = d->n[s]++; d->c[s][r] = d->now; }
  else { r = RINGS - 1; d->c[s][r]++; d->score += 1L << d->c[s][r]; joined = 1; }
  d->drops++; d->now = d->next; d->next = pick(d);
  for (;;) {
    int v = d->c[s][r], left = (s + SPOKES - 1) % SPOKES, right = (s + 1) % SPOKES;
    int l = same(d, left, r, v), e = same(d, right, r, v), in = same(d, s, r + 1, v), out = same(d, s, r - 1, v), k = l + e + in + out;
    if (k) {
      d->c[s][r] = v + k; d->score += 1L << (v + k); joined += k;
      if (l) drop_out(d, left, r);
      if (e) drop_out(d, right, r);
      if (in) drop_out(d, s, r + 1);
      if (out) { drop_out(d, s, r - 1); r--; }
      continue;
    }
    int found = 0;
    for (int a = 0; a < SPOKES && !found; a++) for (int b = 0; b < d->n[a] && !found; b++)
      if (same(d, a, b + 1, d->c[a][b]) || same(d, (a + 1) % SPOKES, b, d->c[a][b])) { s = a; r = b; found = 1; }
    if (!found) return joined;
  }
}
static int biggest(const Dial *d) { int m = 0; for (int s = 0; s < SPOKES; s++) for (int r = 0; r < d->n[s]; r++) if (d->c[s][r] > m) m = d->c[s][r]; return m; }

static double worth(const Dial *d) {
  double e = 0;
  for (int s = 0; s < SPOKES; s++) {
    int q = (s + 1) % SPOKES; e -= 6.0 * d->n[s] + (d->n[s] == RINGS ? 6 : 0);
    for (int r = 0; r < d->n[s]; r++) { int w = d->c[s][r];
      if (r + 1 < d->n[s]) { int x = w - d->c[s][r + 1]; e += x == 1 ? 1.6 : x < 0 ? 1.2 * x : x > 3 ? -0.3 * (x - 3) : 0; }
      if (r < d->n[q]) { int x = abs(w - d->c[q][r]); e += x == 1 ? 0.8 : -0.15 * x; } }
  }
  return e;
}
static int choose(const Dial *d, int who) {
  int best = -1; double top = -1e18;
  for (int s = 0; s < SPOKES; s++) {
    if (!takes(d, s)) continue;
    double x = (rand() % 100) / 1000.0; Dial t = *d; int j = put(&t, s);
    if (who == 0) x = rand(); else if (who == 1) x += j * 10 - t.n[s]; else if (who == 2) x += worth(&t);
    else { double y = -1e9; for (int z = 0; z < SPOKES; z++) if (takes(&t, z)) { Dial u = t; put(&u, z); if (worth(&u) > y) y = worth(&u); } x += y; }
    if (x > top) { top = x; best = s; }
  }
  return best;
}
static int up(const void *a, const void *b) { return *(const int *)a - *(const int *)b; }

int main(int argc, char **argv) {
  if (argc > 1 && !strcmp(argv[1], "games")) {
    /* Pieces of 25 moves, from the start of a game to its end: the state before them, the moves, a checksum, the state after. */
    printf("{\"games\":["); int out = 0;
    for (int g = 0; out < 40; g++) {
      Dial d; srand(g + 1); begin(&d, g < 6 ? 20261223 + g : 1 + (g * 7919L * 104729L) % 2147483646L);
      for (int part = 0, s = 0; s >= 0 && out < 40; part++) {
        Dial from = d; char way[26]; int n = 0; long sum = 1;
        while (n < 25 && (s = choose(&d, g % 3)) >= 0) {
          put(&d, s); way[n++] = (char)('0' + s);
          for (int a = 0; a < SPOKES; a++) { for (int b = 0; b < d.n[a]; b++) sum = (sum * 31 + d.c[a][b]) % 1000003; sum = (sum * 31 + 50 + d.n[a]) % 1000003; }
          sum = (sum * 31 + d.now) % 1000003; sum = (sum * 31 + d.next) % 1000003; sum = (sum * 31 + d.score % 1000) % 1000003;
        }
        way[n] = 0; if (n < 25 ? 0 : part % 4 != g % 4) continue; /* one piece in four, and every ending */
        printf("%s\n[[", out++ ? "," : "");
        for (int a = 0; a < SPOKES; a++) { printf("%s[", a ? "," : ""); for (int b = 0; b < from.n[a]; b++) printf("%s%d", b ? "," : "", from.c[a][b]); printf("]"); }
        printf("],%d,%d,%ld,%d,0,%ld,\"%s\",%ld,%ld,%d,%d]", from.now, from.next, from.score, from.drops, from.seed, way, sum, d.score, biggest(&d), n < 25);
      }
    }
    printf("\n]}\n"); return 0;
  }
  const char *names[] = { "anywhere", "joins if it can", "tidy", "tidy, one ahead" };
  for (int who = 0; who < 4; who++) {
    enum { N = 500 }; static int drops[N], big[N]; int goal = 0;
    for (int g = 0; g < N; g++) { Dial d; begin(&d, 1000003L * (g + 1)); for (int s; (s = choose(&d, who)) >= 0;) put(&d, s); drops[g] = d.drops; big[g] = biggest(&d); goal += big[g] >= 11; }
    qsort(drops, N, sizeof(int), up); qsort(big, N, sizeof(int), up);
    printf("%-16s numbers placed %4d / %4d / %4d   biggest %4d / %4d / %5d   2048 in %2d%% of games\n", names[who], drops[N / 10], drops[N / 2], drops[N * 9 / 10], 1 << big[N / 10], 1 << big[N / 2], 1 << big[N * 9 / 10], 100 * goal / N);
  }
}
