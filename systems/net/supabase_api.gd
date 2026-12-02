class_name SupabaseApi
extends Node
## Llamadas HTTP a Supabase (Auth y funciones RPC). Cada llamada devuelve {ok, code, data}; nunca lanza error: sin red, ok = false.

var base_url := ""
var anon_key := ""
var token := ""                 ## JWT del usuario (si vacío se usa la clave pública)

func request(method: int, path: String, body = null, use_token := true) -> Dictionary:
	var r := HTTPRequest.new()
	r.timeout = 12.0
	add_child(r)
	var px := OS.get_environment("HTTPS_PROXY")          # (sólo si el entorno lo define, p. ej. un servidor de pruebas; en el teléfono no hay)
	if px != "":
		var hp := px.replace("http://", "").replace("https://", "").trim_suffix("/").split(":")
		if hp.size() == 2:
			r.set_https_proxy(hp[0], int(hp[1]))
	var bearer := token if (use_token and token != "") else anon_key
	var headers := PackedStringArray(["apikey: " + anon_key, "Content-Type: application/json", "Authorization: Bearer " + bearer])
	var err := r.request(base_url + path, headers, method, "" if body == null else JSON.stringify(body))
	if err != OK:
		r.queue_free()
		return {"ok": false, "code": 0, "data": null}
	var res: Array = await r.request_completed
	r.queue_free()
	var text := (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(text) if text != "" else null
	var code := int(res[1])
	return {"ok": int(res[0]) == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "code": code, "data": data}

func call_fn(fn: String, args := {}) -> Dictionary:
	return await request(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, args)

func sign_in_anonymous() -> Dictionary:
	return await request(HTTPClient.METHOD_POST, "/auth/v1/signup", {"data": {}}, false)

func refresh(refresh_token: String) -> Dictionary:
	return await request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": refresh_token}, false)
