/* Links against the installed libbz2 and does a small round trip. */
#include <stdio.h>
#include <string.h>
#include <bzlib.h>

int main ( void )
{
   char src[] = "hello, bzip2 hello, bzip2 hello, bzip2";
   char comp[256];
   char back[sizeof(src)];
   unsigned int clen = sizeof(comp), blen = sizeof(back);

   if (BZ2_bzBuffToBuffCompress(comp, &clen, src, sizeof(src), 9, 0, 0) != BZ_OK)
      return 1;
   if (BZ2_bzBuffToBuffDecompress(back, &blen, comp, clen, 0, 0) != BZ_OK)
      return 2;
   if (blen != sizeof(src) || memcmp(src, back, blen) != 0)
      return 3;
   printf("libbz2 %s works\n", BZ2_bzlibVersion());
   return 0;
}
