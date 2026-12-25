// Granadas, botiquín, jeringas y botín en la 3.ª persona, el piso y los íconos.
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://systems/render/objeto.gdshaderinc"
#include "res://systems/render/luz_sala.gdshaderinc"
void vertex() { EJES }
void fragment() { ALBEDO = alumbrar(pintar(UV, CAMERA_POSITION_WORLD), NORMAL, VIEW); }
