"""Makes PS4GL_GNM store pictures wider or taller than 2048 at half size: a quarter of the memory."""
import sys

path = sys.argv[1]
s = open(path, encoding='utf-8').read()


def edit(old, new):
    global s
    if s.count(old) != 1:
        sys.exit('ps4gl anchor not found: ' + old)
    s = s.replace(old, new)


if 'HalvePixels' not in s:
    edit('bool bgra = false, depth = false;', 'bool bgra = false, depth = false;\n\tbool halved = false;')
    edit('void glTexImage2D( GLenum target,', """// average each 2x2 block of 4-byte pixels
static uint8_t *HalvePixels( const void *px, int w, int h )
{
	const uint8_t *in = (const uint8_t *)px;
	int hw = w / 2, hh = h / 2;
	uint8_t *out = (uint8_t *)malloc( (size_t)hw * hh * 4 );
	if ( !out ) return NULL;
	for ( int y = 0; y < hh; y++ )
		for ( int x = 0; x < hw; x++ )
		{
			const uint8_t *a = in + ( (size_t)y * 2 * w + x * 2 ) * 4, *b = a + (size_t)w * 4;
			for ( int c = 0; c < 4; c++ )
				out[( (size_t)y * hw + x ) * 4 + c] = (uint8_t)( ( a[c] + a[c + 4] + b[c] + b[c + 4] + 2 ) / 4 );
		}
	return out;
}
void glTexImage2D( GLenum target,""")
    edit("""	TexChooseFormat( t, (GLenum)ifmt, fmt, type );
	if ( !TexAlloc( t, w, h ) ) return;
	if ( px || s_boundBuffer[3] ) TexUpload( t, 0, 0, w, h, fmt, type, px );""", """	TexChooseFormat( t, (GLenum)ifmt, fmt, type );
	t->halved = false;
	uint8_t *small = NULL;
	if ( px && !s_boundBuffer[3] && type == GL_UNSIGNED_BYTE && ( fmt == GL_RGBA || fmt == 0x80E1 ) && ( w > 2048 || h > 2048 ) )
		small = HalvePixels( px, w, h );
	if ( small ) { w /= 2; h /= 2; px = small; t->halved = true; }
	if ( TexAlloc( t, w, h ) && ( px || s_boundBuffer[3] ) ) TexUpload( t, 0, 0, w, h, fmt, type, px );
	free( small );""")
    edit("""	if ( !t || !t->mem || t->block != 1 || level < 0 || level >= t->levels ) return;
	TexUpload( t, x, y, w, h, fmt, type, px, level );""", """	if ( !t || !t->mem || t->block != 1 || level < 0 || level >= t->levels ) return;
	if ( t->halved )
	{
		uint8_t *small = px && type == GL_UNSIGNED_BYTE ? HalvePixels( px, w, h ) : NULL;
		if ( small ) TexUpload( t, x / 2, y / 2, w / 2, h / 2, fmt, type, small, level );
		free( small );
		return;
	}
	TexUpload( t, x, y, w, h, fmt, type, px, level );""")
    open(path, 'w', encoding='utf-8').write(s)
