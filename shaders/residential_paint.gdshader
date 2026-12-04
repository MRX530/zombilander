shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.73,0.68,0.56,1.0);
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
varying vec3 world_normal;
varying float wall_height;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wall_height = (VERTEX.y+0.5)*length(MODEL_MATRIX[1].xyz);
}
void fragment() {
	vec2 uv = abs(world_normal.x) > abs(world_normal.z) ? world_point.zy : world_point.xy;
	vec3 wear = texture(plaster,uv/1.7).rgb;
	float stain = dot(texture(plaster,uv/4.3).rgb,vec3(0.299,0.587,0.114));
	vec3 faded = mix(paint.rgb,paint.rgb*wear*1.3,0.40);
	float damp = (1.0-smoothstep(0.10,0.85,wall_height))*smoothstep(0.26,0.72,1.0-stain);
	float chips = smoothstep(0.42,0.69,1.0-dot(wear,vec3(0.299,0.587,0.114)));
	vec3 exposed_plaster = wear*vec3(0.71,0.65,0.54);
	ALBEDO = mix(mix(faded,exposed_plaster,chips*0.34),faded*vec3(0.52,0.59,0.43),damp*0.66);
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
}
