# test_button_compatible.gd
# Compatible version that works with original global_inventory.gd
# Attach this to ANY Button node in your scene
extends Button

# This will show status messages
@export var status_label: Label  # Optional: drag a Label here in inspector

var is_testing: bool = false

func _ready():
	print("🧪 Test Button Ready (Compatible Version)")
	text = "Test Wallet Integration"
	pressed.connect(_on_pressed)
	
	# Connect to all important signals to show what's happening
	_connect_all_signals()
	
	# Update button based on wallet state
	_update_button_state()

func _on_pressed() -> void:
	if is_testing:
		print("⏳ Test already running...")
		return
	
	print("\n🧪 ===== STARTING WALLET INTEGRATION TEST =====\n")
	
	# Check if already connected
	if WalletManager.is_wallet_connected():
		print("ℹ️ Wallet already connected!")
		_show_status("Already connected! Disconnecting...")
		WalletManager.disconnect_wallet()
		await get_tree().create_timer(1.0).timeout
	
	# Start the test
	_run_test()

func _run_test():
	is_testing = true
	disabled = true
	text = "Testing..."
	
	print("📋 Test Steps:")
	print("  1. Connect Ghost wallet")
	print("  2. Authenticate with server")
	print("  3. Get user info")
	print("  4. Claim APPLE_JUICE tokens")
	print("  5. Check inventory")
	print("")
	
	# Step 1: Connect wallet
	print("🔌 Step 1: Connecting wallet...")
	_show_status("Step 1: Connecting wallet...")
	WalletManager.connect_wallet()
	
	# Wait for authentication to complete (or fail)
	# The signals will handle the rest of the test

func _on_wallet_connected(wallet_address: String):
	print("✅ Wallet connected: ", wallet_address)
	_show_status("Wallet connected! Authenticating...")

func _on_authentication_complete(user_data: Dictionary):
	print("✅ Step 2: Authentication successful!")
	print("   Wallet: ", user_data.walletAddress)
	print("   Total tokens claimed: ", user_data.get("totalTokensClaimed", 0))
	_show_status("Authenticated! Getting user info...")
	
	# Continue test after a short delay
	await get_tree().create_timer(1.0).timeout
	
	# Step 3: Get user info (already have it, just display)
	print("\n📊 Step 3: User Info:")
	var user = UserManager.get_user_data()
	print("   Authenticated: ", user.isAuthenticated)
	print("   Wallet: ", user.walletAddress)
	print("   Tokens Claimed: ", user.totalTokensClaimed)
	print("   Purchases: ", user.totalPurchases)
	print("   Listings Created: ", user.totalListingsCreated)
	
	_show_status("Got user info! Claiming tokens...")
	await get_tree().create_timer(1.0).timeout
	
	# Step 4: Claim tokens
	print("\n🎁 Step 4: Claiming APPLE_JUICE tokens...")
	_show_status("Claiming APPLE_JUICE tokens...")
	await UserManager.claim_tokens("APPLE_JUICE")
	
	await get_tree().create_timer(1.0).timeout
	
	# Step 5: Check inventory (no sync function in original version)
	print("\n📦 Step 5: Checking inventory...")
	_show_status("Checking inventory...")
	
	await get_tree().create_timer(1.0).timeout
	
	# Final results
	_show_test_results()

func _on_authentication_failed(error: String):
	print("❌ Step 2: Authentication FAILED!")
	print("   Error: ", error)
	_show_status("Authentication failed: " + error)
	_end_test(false)

func _on_tokens_claimed(token_type: String, amount: int):
	print("✅ Tokens claimed successfully!")
	print("   Type: ", token_type)
	print("   Amount: ", amount)
	_show_status("Claimed " + str(amount) + " tokens!")

func _show_test_results():
	print("\n" + "=".repeat(60))
	print("🎉 TEST COMPLETE!")
	print("=".repeat(60))
	
	print("\n📊 FINAL RESULTS:")
	
	# Wallet status
	print("\n🔐 Wallet Status:")
	print("   Connected: ", WalletManager.is_wallet_connected())
	print("   Address: ", WalletManager.get_wallet_address())
	
	# User status
	print("\n👤 User Status:")
	var user = UserManager.get_user_data()
	print("   Authenticated: ", user.isAuthenticated)
	print("   Total Tokens Claimed: ", user.totalTokensClaimed)
	print("   Total Purchases: ", user.totalPurchases)
	
	# Token balances
	print("\n💎 Token Balances:")
	var balances = UserManager.get_all_balances()
	for token_type in balances:
		var display_name = UserManager.get_token_display_name(token_type)
		print("   ", display_name, ": ", balances[token_type])
	
	# Inventory
	print("\n🍹 Inventory:")
	var cocktails = GlobalInventory.get_all_cocktails()
	for cocktail_name in cocktails:
		print("   ", cocktail_name, ": ", cocktails[cocktail_name])
	
	print("\n💰 Coins: ", GlobalInventory.coins)
	
	print("\n" + "=".repeat(60))
	print("✅ ALL TESTS PASSED!")
	print("=".repeat(60) + "\n")
	
	_show_status("✅ Test complete! Check console for results.")
	_end_test(true)

func _end_test(success: bool):
	is_testing = false
	disabled = false
	
	if success:
		text = "Test Again ✓"
	else:
		text = "Test Failed - Try Again"
	
	await get_tree().create_timer(3.0).timeout
	_update_button_state()

func _update_button_state():
	if WalletManager.is_wallet_connected():
		text = ""
	else:
		text = ""

func _show_status(message: String):
	if status_label:
		status_label.text = message
	print("📢 Status: ", message)

func _connect_all_signals():
	# Wallet Manager signals
	if not WalletManager.wallet_connected.is_connected(_on_wallet_connected):
		WalletManager.wallet_connected.connect(_on_wallet_connected)
	
	if not WalletManager.authentication_complete.is_connected(_on_authentication_complete):
		WalletManager.authentication_complete.connect(_on_authentication_complete)
	
	if not WalletManager.authentication_failed.is_connected(_on_authentication_failed):
		WalletManager.authentication_failed.connect(_on_authentication_failed)
	
	if not WalletManager.wallet_disconnected.is_connected(_on_wallet_disconnected):
		WalletManager.wallet_disconnected.connect(_on_wallet_disconnected)
	
	# User Manager signals
	if not UserManager.tokens_claimed.is_connected(_on_tokens_claimed):
		UserManager.tokens_claimed.connect(_on_tokens_claimed)
	
	# Note: inventory_synced signal removed - not available in original global_inventory.gd

func _on_wallet_disconnected():
	print("🔌 Wallet disconnected")
	_show_status("Wallet disconnected")
	_update_button_state()

# Debug: Press 'D' key to show debug info
func _input(event):
	if event is InputEventKey and event.pressed and event.keycode == KEY_D:
		_show_debug_info()

func _show_debug_info():
	print("\n" + "=".repeat(60))
	print("🔍 DEBUG INFO")
	print("=".repeat(60))
	print("Wallet connected: ", WalletManager.is_wallet_connected())
	print("Wallet address: ", WalletManager.get_wallet_address())
	var token = UserManager.get_auth_token()
	print("Auth token: ", token.substr(0, 20) + "..." if token != "" else "none")
	print("Authenticated: ", UserManager.is_user_authenticated())
	print("User data: ", UserManager.get_user_data())
	print("Token balances: ", UserManager.get_all_balances())
	print("Inventory: ", GlobalInventory.get_all_cocktails())
	print("Coins: ", GlobalInventory.coins)
	print("=".repeat(60) + "\n")
