# api_manager.gd
# Autoload singleton for all backend requests.
# Every call gets its own HTTPRequest node, so several calls can run at the same time.
# On failure a call returns {"error": "...", "status": <HTTP code or 0>} instead of an empty dictionary.
extends Node

const BASE_URL = "https://api.monster-cocktail.com"
const TIMEOUT_SECONDS := 15.0

signal request_failed(error: String)

func _ready():
	print("🌐 APIManager initialized")

func _request(endpoint: String, method: HTTPClient.Method, body_data = null, auth_token: String = "") -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SECONDS
	add_child(http)

	var headers := PackedStringArray(["Content-Type: application/json"])
	if auth_token != "":
		headers.append("Authorization: Bearer " + auth_token)
	var body := "" if body_data == null else JSON.stringify(body_data)

	var error := http.request(BASE_URL + endpoint, headers, method, body)
	if error != OK:
		http.queue_free()
		return _fail("Could not start request (%d)" % error, 0)

	var response: Array = await http.request_completed
	http.queue_free()

	var result: int = response[0]
	var code: int = response[1]
	var text: String = (response[3] as PackedByteArray).get_string_from_utf8()

	if result == HTTPRequest.RESULT_TIMEOUT:
		return _fail("The server did not answer in time", 0)
	if result != HTTPRequest.RESULT_SUCCESS:
		return _fail("Network error (%d)" % result, 0)

	var data = JSON.parse_string(text) if text != "" else {}
	if code < 200 or code >= 300:
		var message := "Server error %d" % code
		if data is Dictionary and data.has("error"):
			message = str(data["error"])
		return _fail(message, code)
	if not data is Dictionary:
		return _fail("Invalid response from server", code)
	return data

func _fail(message: String, status: int) -> Dictionary:
	print("❌ API: ", message)
	request_failed.emit(message)
	return {"error": message, "status": status}

# POST /auth/nonce: returns {"nonce", "message", "expiresAt"}. Sign "message" exactly.
func get_login_challenge(wallet_address: String) -> Dictionary:
	return await _request("/auth/nonce", HTTPClient.METHOD_POST, {"walletAddress": wallet_address})

# Older helper: the nonce only.
func get_nonce(wallet_address: String) -> String:
	var response := await get_login_challenge(wallet_address)
	return str(response.get("nonce", ""))

# POST /auth/verify
func verify_signature(wallet_address: String, signature: String) -> Dictionary:
	return await _request("/auth/verify", HTTPClient.METHOD_POST, {
		"walletAddress": wallet_address,
		"signature": signature
	})

# GET /auth/me
func get_user_info(auth_token: String) -> Dictionary:
	return await _request("/auth/me", HTTPClient.METHOD_GET, null, auth_token)

# GET /game/save: returns {"save": Dictionary or null, "savedAt": unix seconds}
func get_cloud_save(auth_token: String) -> Dictionary:
	return await _request("/game/save", HTTPClient.METHOD_GET, null, auth_token)

# PUT /game/save: 409 (with the stored "savedAt") if the cloud has a newer save
func put_cloud_save(auth_token: String, save_data: Dictionary, saved_at: float) -> Dictionary:
	return await _request("/game/save", HTTPClient.METHOD_PUT, {"save": save_data, "savedAt": saved_at}, auth_token)

# POST /game/hunt/start: returns {"huntId"}
func start_hunt(auth_token: String) -> Dictionary:
	return await _request("/game/hunt/start", HTTPClient.METHOD_POST, {}, auth_token)

# POST /game/hunt/finish: caught monsters become credits on the server, which minting spends
func finish_hunt(auth_token: String, hunt_id: String, caught: int) -> Dictionary:
	return await _request("/game/hunt/finish", HTTPClient.METHOD_POST, {"huntId": hunt_id, "caught": caught}, auth_token)

# POST /tokens/mint (needs monster credits: 1 for APPLE_JUICE, 2 for ORANGE_JUICE, 3 for GRAPE_SODA)
func mint_tokens(auth_token: String, token_type: String) -> Dictionary:
	print("📡 Minting tokens: ", token_type)
	return await _request("/tokens/mint", HTTPClient.METHOD_POST, {"tokenType": token_type}, auth_token)

# Alias for backward compatibility
func claim_tokens(auth_token: String, token_type: String) -> Dictionary:
	return await mint_tokens(auth_token, token_type)

# POST /tokens/burn. Not implemented on the server: burning needs the player's own signature.
func burn_tokens(auth_token: String, token_type: String, amount: int = 1) -> Dictionary:
	return await _request("/tokens/burn", HTTPClient.METHOD_POST, {"tokenType": token_type, "amount": amount}, auth_token)

# GET /tokens/balance/:walletAddress
func get_token_balance(wallet_address: String) -> Dictionary:
	return await _request("/tokens/balance/" + wallet_address.uri_encode(), HTTPClient.METHOD_GET)

# Authenticated request with the stored token
func make_authenticated_request(endpoint: String, method: HTTPClient.Method, body_data: Dictionary = {}) -> Dictionary:
	var auth_token = UserManager.get_auth_token()
	if auth_token == "":
		return _fail("Not logged in", 401)
	return await _request(endpoint, method, null if body_data.is_empty() else body_data, auth_token)
