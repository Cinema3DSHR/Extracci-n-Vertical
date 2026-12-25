// Granadas, botiquín, jeringas y botín en la 3.ª persona, el piso y los íconos.
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/objeto.gdshaderinc"
instance uniform vec3 luz_sala = vec3(1.0);
void vertex() { EJES }
void fragment() { ALBEDO = pintar(UV, CAMERA_POSITION_WORLD) * luz_sala; }
