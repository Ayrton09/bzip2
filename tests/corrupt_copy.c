/* Test helper: writes a damaged copy of a file.

     corrupt_copy flip     <in> <out>   copy with one byte in the middle inverted
     corrupt_copy truncate <in> <out>   copy of the first half only
     corrupt_copy blocks   <n>  <out>   "BZh9" and then n block header magics
                                        back to back (for bzip2recover's limit)
*/

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int write_block_headers ( const char* count, const char* path )
{
   static const unsigned char magic[6] = { 0x31, 0x41, 0x59, 0x26, 0x53, 0x59 };
   long   n = strtol(count, NULL, 10);
   FILE*  out;
   long   i;

   if (n <= 0) return 2;
   out = fopen(path, "wb");
   if (!out) { perror(path); return 1; }
   if (fwrite("BZh9", 1, 4, out) != 4) { fclose(out); return 1; }
   for (i = 0; i < n; i++)
      if (fwrite(magic, 1, sizeof(magic), out) != sizeof(magic)) {
         fclose(out);
         return 1;
      }
   return fclose(out) == 0 ? 0 : 1;
}

int main ( int argc, char** argv )
{
   FILE*  in;
   FILE*  out;
   unsigned char* buf;
   long   size;
   size_t n;

   if (argc != 4) {
      fprintf(stderr, "usage: %s flip|truncate|blocks <in or count> <out>\n", argv[0]);
      return 2;
   }
   if (strcmp(argv[1], "blocks") == 0)
      return write_block_headers(argv[2], argv[3]);
   in = fopen(argv[2], "rb");
   if (!in) { perror(argv[2]); return 1; }
   if (fseek(in, 0, SEEK_END) != 0 || (size = ftell(in)) <= 0
       || fseek(in, 0, SEEK_SET) != 0) {
      fprintf(stderr, "%s: cannot get the size\n", argv[2]);
      fclose(in);
      return 1;
   }
   buf = (unsigned char*)malloc((size_t)size);
   if (!buf) { fclose(in); return 1; }
   n = fread(buf, 1, (size_t)size, in);
   fclose(in);
   if (n != (size_t)size) { free(buf); return 1; }

   if (strcmp(argv[1], "flip") == 0) {
      buf[n / 2] = (unsigned char)~buf[n / 2];
   } else if (strcmp(argv[1], "truncate") == 0) {
      n = n / 2;
   } else {
      free(buf);
      return 2;
   }

   out = fopen(argv[3], "wb");
   if (!out) { perror(argv[3]); free(buf); return 1; }
   if (fwrite(buf, 1, n, out) != n) { fclose(out); free(buf); return 1; }
   free(buf);
   return fclose(out) == 0 ? 0 : 1;
}
