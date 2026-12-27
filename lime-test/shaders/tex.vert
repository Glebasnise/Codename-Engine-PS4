attribute vec2 a_pos;
attribute vec2 a_uv;
uniform vec4 u_rect;
varying vec2 v_uv;

void main()
{
	v_uv = a_uv;
	gl_Position = vec4(a_pos * u_rect.zw + u_rect.xy, 0.0, 1.0);
}
