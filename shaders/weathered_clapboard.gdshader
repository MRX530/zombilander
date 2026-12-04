shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.59,0.43,0.31,1.0);
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying float ground_height;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	ground_height = (VERTEX.y+0.5)*length(MODEL_MATRIX[1].xyz);
}
void fragment() {
	vec2 p = abs(wn.x)>abs(wn.z) ? wp.zy : wp.xy;
	float row = floor(p.y/0.235);
	float v = fract(p.y/0.235);
	float board = floor((p.x+mod(row,3.0)*0.79)/2.4);
	float phase = fract(sin(dot(vec2(row,board),vec2(17.31,13.17)))*43758.5);
	float end = fract((p.x+mod(row,3.0)*0.79)/2.4);
	float seam = 1.0-smoothstep(0.014,0.049,v);
	float butt = 1.0-smoothstep(0.001,0.006,min(end,1.0-end));
	vec3 grain = texture(timber,vec2(p.x/2.1,p.y/1.2)).rgb;
	float rot = smoothstep(0.28,0.63,texture(timber,p/2.7).r)* (1.0-smoothstep(0.10,1.3,ground_height));
	vec3 wood = paint.rgb*mix(vec3(1.03),grain*1.85,0.32)*mix(0.85,1.18,phase);
	wood *= mix(0.86,1.12,v)*(1.0-0.44*max(seam,butt));
	ALBEDO = mix(wood,wood*vec3(0.60,0.69,0.49),rot*0.75);
	ROUGHNESS = 0.94;
	SPECULAR = 0.11;
}
