shader_type spatial;
render_mode diffuse_burley, cull_disabled;
uniform vec4 paint : source_color = vec4(0.36,0.48,0.49,1.0);
uniform sampler2D metal_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wear_seed = 0.0;
varying vec3 local_point;
varying vec3 local_normal;
void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}
void fragment() {
	vec3 p = local_point;
	vec3 weights = pow(abs(normalize(local_normal)),vec3(4.0));
	weights /= max(dot(weights,vec3(1.0)),0.001);
	vec2 shift = vec2(wear_seed*0.37,wear_seed*0.71);
	vec3 metal = texture(metal_map,p.zy/1.1+shift).rgb*weights.x+texture(metal_map,p.xz/1.1+shift).rgb*weights.y+texture(metal_map,p.xy/1.1+shift).rgb*weights.z;
	float noise_value = dot(metal,vec3(0.299,0.587,0.114));
	float dirt = (1.0-smoothstep(0.40,1.1,p.y))*0.40;
	float corrosion = smoothstep(0.36,0.70,noise_value+dirt*0.55)*(0.35+wear_seed*0.12);
	vec3 oxidized = vec3(0.23,0.115,0.065)*(0.75+noise_value*0.45);
	vec3 faded = paint.rgb*mix(1.06,1.50,noise_value);
	ALBEDO = mix(faded,oxidized,corrosion)*(1.0-dirt*0.35);
	METALLIC = 0.15*(1.0-corrosion);
	ROUGHNESS = mix(0.72,0.98,max(dirt,corrosion));
	SPECULAR = 0.23;
}
