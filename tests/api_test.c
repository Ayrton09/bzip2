/* Test of the libbz2 API.
 *
 *   api_test <scratch directory>
 *
 * Needs nothing but the library: checks round trips at every block size,
 * the streaming interface fed one byte at a time, the error codes for bad
 * parameters and damaged data, and the stdio interface (BZ2_bzopen & co.).
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "bzlib.h"
#include "bz_version.h"

static int failures = 0;

#define CHECK(cond)                                                     \
   do {                                                                 \
      if (!(cond)) {                                                    \
         fprintf(stderr, "%s:%d: check failed: %s\n",                   \
                 __FILE__, __LINE__, #cond);                            \
         failures++;                                                    \
      }                                                                 \
   } while (0)

/* Deterministic test data: compressible text mixed with pseudo-random bytes
   and long runs, so that every stage of the compressor is exercised. */
static void make_data ( unsigned char* buf, unsigned int len )
{
   unsigned int i, state = 12345u;
   static const char text[] = "The quick brown fox jumps over the lazy dog. ";
   for (i = 0; i < len; i++) {
      unsigned int part = (i / 4096u) % 3u;
      state = state * 1103515245u + 12345u;
      if (part == 0)      buf[i] = (unsigned char)text[i % (sizeof(text) - 1)];
      else if (part == 1) buf[i] = (unsigned char)(state >> 16);
      else                buf[i] = (unsigned char)'A';
   }
}

static void test_version ( void )
{
   const char* v = BZ2_bzlibVersion();
   CHECK(v != NULL);
   if (v) CHECK(strcmp(v, BZ_VERSION) == 0);
}

static void test_buffer_round_trip ( void )
{
   const unsigned int len = 300000u;
   unsigned char* src  = (unsigned char*)malloc(len);
   unsigned int   cap  = len + len / 100u + 600u;
   char*          comp = (char*)malloc(cap);
   char*          back = (char*)malloc(len);
   int block, small;

   CHECK(src && comp && back);
   if (!src || !comp || !back) goto done;
   make_data(src, len);

   for (block = 1; block <= 9; block++) {
      unsigned int clen = cap;
      int ret = BZ2_bzBuffToBuffCompress(comp, &clen, (char*)src, len,
                                         block, 0, 0);
      CHECK(ret == BZ_OK);
      if (ret != BZ_OK) continue;
      CHECK(clen < len);
      CHECK(comp[0] == 'B' && comp[1] == 'Z' && comp[2] == 'h'
            && comp[3] == '0' + block);

      for (small = 0; small <= 1; small++) {
         unsigned int blen = len;
         memset(back, 0, len);
         ret = BZ2_bzBuffToBuffDecompress(back, &blen, comp, clen, small, 0);
         CHECK(ret == BZ_OK);
         CHECK(blen == len);
         CHECK(memcmp(back, src, len) == 0);
      }

      /* Output buffer one byte too small. */
      {
         unsigned int blen = len - 1;
         ret = BZ2_bzBuffToBuffDecompress(back, &blen, comp, clen, 0, 0);
         CHECK(ret == BZ_OUTBUFF_FULL);
      }
   }

   /* Compressed output that does not fit. */
   {
      unsigned int clen = 10;
      int ret = BZ2_bzBuffToBuffCompress(comp, &clen, (char*)src, len, 9, 0, 0);
      CHECK(ret == BZ_OUTBUFF_FULL);
   }

   /* Empty input still makes a valid stream. */
   {
      unsigned int clen = cap, blen = 16;
      int ret = BZ2_bzBuffToBuffCompress(comp, &clen, (char*)src, 0, 9, 0, 0);
      CHECK(ret == BZ_OK);
      ret = BZ2_bzBuffToBuffDecompress(back, &blen, comp, clen, 0, 0);
      CHECK(ret == BZ_OK);
      CHECK(blen == 0);
   }

done:
   free(src);
   free(comp);
   free(back);
}

static void test_param_errors ( void )
{
   char buf[64];
   char out[64];
   unsigned int len = sizeof(out);
   bz_stream strm;

   memset(buf, 'x', sizeof(buf));
   CHECK(BZ2_bzBuffToBuffCompress(out, &len, buf, sizeof(buf), 0, 0, 0) == BZ_PARAM_ERROR);
   len = sizeof(out);
   CHECK(BZ2_bzBuffToBuffCompress(out, &len, buf, sizeof(buf), 10, 0, 0) == BZ_PARAM_ERROR);
   len = sizeof(out);
   CHECK(BZ2_bzBuffToBuffCompress(out, &len, buf, sizeof(buf), 9, 5, 0) == BZ_PARAM_ERROR);
   len = sizeof(out);
   CHECK(BZ2_bzBuffToBuffCompress(out, &len, buf, sizeof(buf), 9, 0, 251) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzBuffToBuffCompress(NULL, &len, buf, sizeof(buf), 9, 0, 0) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzBuffToBuffDecompress(out, NULL, buf, sizeof(buf), 0, 0) == BZ_PARAM_ERROR);
   len = sizeof(out);
   CHECK(BZ2_bzBuffToBuffDecompress(out, &len, buf, sizeof(buf), 2, 0) == BZ_PARAM_ERROR);

   CHECK(BZ2_bzCompressInit(NULL, 9, 0, 0) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzDecompressInit(NULL, 0, 0) == BZ_PARAM_ERROR);
   memset(&strm, 0, sizeof(strm));
   CHECK(BZ2_bzCompress(&strm, BZ_RUN) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzDecompress(&strm) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzCompressEnd(NULL) == BZ_PARAM_ERROR);
   CHECK(BZ2_bzDecompressEnd(NULL) == BZ_PARAM_ERROR);
}

static void test_damaged_data ( void )
{
   const unsigned int len = 100000u;
   unsigned char* src  = (unsigned char*)malloc(len);
   unsigned int   cap  = len + len / 100u + 600u;
   char*          comp = (char*)malloc(cap);
   char*          back = (char*)malloc(len);
   unsigned int   clen = cap, blen, i;
   int ret;

   CHECK(src && comp && back);
   if (!src || !comp || !back) goto done;
   make_data(src, len);
   ret = BZ2_bzBuffToBuffCompress(comp, &clen, (char*)src, len, 9, 0, 0);
   CHECK(ret == BZ_OK);
   if (ret != BZ_OK) goto done;

   /* Not bzip2 data at all. */
   blen = len;
   ret = BZ2_bzBuffToBuffDecompress(back, &blen, (char*)src, 1000, 0, 0);
   CHECK(ret == BZ_DATA_ERROR_MAGIC);

   /* Truncated at many points: never OK, never a crash. */
   for (i = 1; i < clen; i += (clen / 97u) + 1u) {
      blen = len;
      ret = BZ2_bzBuffToBuffDecompress(back, &blen, comp, i, 0, 0);
      CHECK(ret == BZ_UNEXPECTED_EOF || ret == BZ_DATA_ERROR
            || ret == BZ_DATA_ERROR_MAGIC);
   }

   /* One flipped byte at many points (past the header): the CRCs and
      the format checks must catch every one of them. */
   for (i = 10; i < clen; i += (clen / 61u) + 1u) {
      int small;
      comp[i] = (char)~comp[i];
      for (small = 0; small <= 1; small++) {
         blen = len;
         ret = BZ2_bzBuffToBuffDecompress(back, &blen, comp, clen, small, 0);
         CHECK(ret != BZ_OK || (blen == len && memcmp(back, src, len) == 0));
      }
      comp[i] = (char)~comp[i];
   }

done:
   free(src);
   free(comp);
   free(back);
}

/* Streaming decompression fed one byte at a time, one byte of output room. */
static void test_streaming_one_byte ( void )
{
   const unsigned int len = 50000u;
   unsigned char* src  = (unsigned char*)malloc(len);
   unsigned int   cap  = len + len / 100u + 600u;
   char*          comp = (char*)malloc(cap);
   char*          back = (char*)malloc(len + 1);
   unsigned int   clen = cap, in_pos = 0, out_pos = 0, steps = 0;
   bz_stream strm;
   int ret = BZ_OK;

   CHECK(src && comp && back);
   if (!src || !comp || !back) goto done;
   make_data(src, len);
   CHECK(BZ2_bzBuffToBuffCompress(comp, &clen, (char*)src, len, 1, 0, 0) == BZ_OK);

   memset(&strm, 0, sizeof(strm));
   CHECK(BZ2_bzDecompressInit(&strm, 0, 0) == BZ_OK);
   for (;;) {
      unsigned int give_in, give_out;
      /* Every call consumes or produces a byte, so this bounds the loop
         even if a broken decoder kept returning BZ_OK. */
      if (++steps > 4u * (clen + len) + 100u) {
         CHECK(!"streaming decompression does not end");
         break;
      }
      give_in  = in_pos < clen ? 1u : 0u;
      give_out = out_pos <= len ? 1u : 0u;  /* room for len+1 */
      strm.next_in   = comp + in_pos;
      strm.avail_in  = give_in;
      strm.next_out  = back + out_pos;
      strm.avail_out = give_out;
      ret = BZ2_bzDecompress(&strm);
      in_pos  += give_in  - strm.avail_in;
      out_pos += give_out - strm.avail_out;
      if (ret != BZ_OK) break;
      /* No input left and no output produced: the stream is stuck. */
      if (give_in == 0 && strm.avail_out == give_out) break;
   }
   CHECK(ret == BZ_STREAM_END);
   CHECK(out_pos == len);
   CHECK(memcmp(back, src, len) == 0);
   CHECK(BZ2_bzDecompressEnd(&strm) == BZ_OK);

done:
   free(src);
   free(comp);
   free(back);
}

/* BZ2_bzopen/bzwrite/bzread/bzclose through a real file.  BZ2_bzopen adds
   the close-on-exec mode letter itself ("e", or "N" on Windows), so this
   also checks that the C library accepts it. */
static void test_stdio_interface ( const char* dir )
{
   const unsigned int len = 200000u;
   unsigned char* src  = (unsigned char*)malloc(len);
   unsigned char* back = (unsigned char*)malloc(len + 16);
   char path[4096];
   BZFILE* b;
   unsigned int total = 0;
   int n, err;

   CHECK(src && back);
   if (!src || !back) goto done;
   make_data(src, len);
   if ((size_t)snprintf(path, sizeof(path), "%s/api_test_stdio.bz2", dir) >= sizeof(path)) {
      CHECK(!"scratch directory path too long");
      goto done;
   }
   remove(path);

   b = BZ2_bzopen(path, "w9");
   CHECK(b != NULL);
   if (!b) goto done;
   CHECK(BZ2_bzwrite(b, src, (int)len) == (int)len);
   BZ2_bzclose(b);

   b = BZ2_bzopen(path, "r");
   CHECK(b != NULL);
   if (!b) goto done;
   for (;;) {
      unsigned int room = len + 16u - total;
      n = BZ2_bzread(b, back + total, (int)(room < 4096u ? room : 4096u));
      if (n <= 0) break;
      total += (unsigned int)n;
      if (total >= len + 16u) break;   /* more data than written */
   }
   CHECK(n == 0);
   CHECK(total == len);
   CHECK(memcmp(back, src, len) == 0);
   BZ2_bzerror(b, &err);
   CHECK(err == BZ_OK || err == BZ_STREAM_END);
   BZ2_bzclose(b);

   /* Mode letters: small mode read, and a missing file. */
   b = BZ2_bzopen(path, "rs");
   CHECK(b != NULL);
   if (b) {
      CHECK(BZ2_bzread(b, back, 100) == 100);
      CHECK(memcmp(back, src, 100) == 0);
      BZ2_bzclose(b);
   }
   CHECK(BZ2_bzopen(NULL, NULL) == NULL);
   {
      char missing[4200];
      snprintf(missing, sizeof(missing), "%s/does-not-exist/x.bz2", dir);
      CHECK(BZ2_bzopen(missing, "r") == NULL);
   }
   remove(path);

done:
   free(src);
   free(back);
}

int main ( int argc, char** argv )
{
   const char* dir = argc > 1 ? argv[1] : ".";

   test_version();
   test_buffer_round_trip();
   test_param_errors();
   test_damaged_data();
   test_streaming_one_byte();
   test_stdio_interface(dir);

   if (failures) {
      fprintf(stderr, "%d check(s) failed\n", failures);
      return 1;
   }
   printf("all API checks passed (libbz2 %s)\n", BZ2_bzlibVersion());
   return 0;
}
