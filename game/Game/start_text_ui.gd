extends Control

# Reference to the TextureRect node
@onready var splash_texture = $TextureRect

# Customizable timing variables (in seconds)
@export var scale_in_time: float = 0.3  # Time to grow from 0 to 1
@export var stay_time: float = 0.5      # Time to stay at full size
@export var scale_out_time: float = 0.3 # Time to shrink from 1 to 0

var tween: Tween

func _ready():
	# Set pivot point to center for scaling from center
	splash_texture.pivot_offset = splash_texture.size / 2
	
	# Start the splash animation
	play_splash_animation()

func play_splash_animation():
	# Kill any existing tween to prevent conflicts on restart
	if tween:
		tween.kill()
	
	# Reset initial state
	splash_texture.visible = false
	splash_texture.scale = Vector2.ZERO
	
	# Create new tween
	tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	
	# Step 1: Make visible
	tween.tween_callback(func(): splash_texture.visible = true)
	
	# Step 2: Scale from (0,0) to (1,1)
	tween.tween_property(splash_texture, "scale", Vector2.ONE, scale_in_time)
	
	# Step 3: Stay for specified time
	tween.tween_interval(stay_time)
	
	# Step 4: Scale from (1,1) to (0,0)
	tween.set_ease(Tween.EASE_IN)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(splash_texture, "scale", Vector2.ZERO, scale_out_time)
	
	# Step 5: Make invisible
	tween.tween_callback(func(): splash_texture.visible = false)

# Optional: Call this function if you want to replay the animation manually
func replay_animation():
	play_splash_animation()
