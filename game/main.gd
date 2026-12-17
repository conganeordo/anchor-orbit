extends Node2D

const Backdrop=preload("sky.gd")
const Deck=preload("deck.gd")
const Actor=preload("res://addons/anchor/playback/anchor_player.gd")
const Ink=preload("ink.gd")
const Sound=preload("sound.gd")
const FINISH=4040.0
const SCALE=0.30
const SPAWN=Vector2(145,555)
var actor=Actor.new()
var hero=CharacterBody2D.new()
var world=Node2D.new()
var far=Backdrop.new()
var hud=Ink.new()
var props=Ink.new()
var sound=Sound.new()
var platforms=[Rect2(0,555,544,200),Rect2(630,474,365,280),Rect2(1075,386,246,54),
	Rect2(1410,505,532,250),Rect2(2020,416,310,54),Rect2(2420,534,403,222),
	Rect2(2920,440,250,54),Rect2(3260,360,224,54),Rect2(3580,492,680,265)]
var stars=[]
var bots=[]
var particles=[]
var hp=3
var points=0
var kills=0
var facing=1
var camera_x=0.0
var clock=0.0
var coyote=0.0
var jump_queue=0.0
var hit_time=0.0
var slash=0.0
var checkpoint=SPAWN
var finished=false
var frozen=false
var lost=false
var muted=false
var clip=""
var clip_log=[]
var strikes=0

func _ready():
	add_child(Backdrop.new())
	far.distant=true
	add_child(far)
	add_child(world)
	var deck=Deck.new()
	world.add_child(deck)
	deck.build(platforms)
	props.game=self
	world.add_child(props)
	world.add_child(hero)
	var box=CollisionShape2D.new()
	box.shape=CapsuleShape2D.new()
	box.shape.radius=22
	box.shape.height=113
	box.position.y=-56.5
	hero.add_child(box)
	hero.floor_snap_length=5
	hero.add_child(actor)
	actor.playing=false
	actor.set_process(false)
	actor.position.y=-202*SCALE
	if not actor.load_file("res://art/Orbit.anchor.json"):
		push_error("Cannot open Orbit.anchor.json")
		get_tree().quit(1)
		return
	actor.animation_event.connect(on_event)
	actor.animation_finished.connect(on_finished)
	add_child(sound)
	hud.game=self
	hud.overlay=true
	add_child(hud)
	reset()

func reset():
	sound.silence()
	stars.clear()
	bots.clear()
	particles.clear()
	for i in platforms.size():
		var r=platforms[i]
		for j in 3:
			stars.append({"p":Vector2(r.get_center().x+(j-1)*52,r.position.y-82-(18 if j==1 else 0)),"taken":false})
		if i in [1,3,5,6,8]:
			bots.append({"home":Vector2(r.end.x-80 if i!=8 else 3830,r.position.y-40),"p":r.get_center(),"live":true})
	points=0
	kills=0
	hp=3
	strikes=0
	checkpoint=SPAWN
	clock=0
	camera_x=0
	frozen=false
	finished=false
	lost=false
	clip_log.clear()
	respawn()
	refresh()

func respawn():
	hero.position=checkpoint
	hero.velocity=Vector2.ZERO
	facing=1
	actor.scale=Vector2.ONE*SCALE
	slash=0
	coyote=0.12
	jump_queue=0
	hit_time=0
	clip=""
	actor.transition.clear()
	change("idle",0)
	camera_x=clampf(hero.position.x-370,0,2980)

func change(next,fade=0.115):
	if next==clip: return
	var phase=-1.0
	if next in ["walk","run"] and clip in ["walk","run"]:
		phase=actor.view.rig.cursor/actor.view.rig.duration
	clip=next
	clip_log.append(next)
	if clip_log.size()>48: clip_log.pop_front()
	actor.loop=next not in ["jump","combat"]
	actor.speed=1
	actor.play_clip(next,fade)
	if phase>=0: actor.seek(phase*actor.view.rig.duration)

func locomotion():
	if not hero.is_on_floor() and coyote<=0: return "jump"
	if absf(hero.velocity.x)>223: return "run"
	if absf(hero.velocity.x)>16: return "walk"
	return "idle"

func on_finished():
	if clip=="combat": change(locomotion(),0.1)

func tone(note):
	if not muted: sound.play_note(note)

func burst(p,color,n):
	for i in n:
		var v=Vector2.RIGHT.rotated(TAU*i/n)*randf_range(60,210)
		particles.append({"p":p,"v":v,"c":color,"t":randf_range(0.18,0.52)})

func on_event(event):
	if event=="step" and hero.is_on_floor():
		burst(hero.position+Vector2(-facing*15,-3),Color("86efea"),3)
	if event!="strike": return
	strikes+=1
	slash=0.19
	tone("swipe")
	var hand=actor.transform*actor.marker("右腕").origin+hero.position
	for bot in bots:
		if not bot.live: continue
		var offset=bot.p-hand
		if absf(offset.x)<84 and absf(offset.y)<76 and (bot.p.x-hero.position.x)*facing>=-15:
			bot.live=false
			kills+=1
			tone("break")
			burst(bot.p,Color("ffd66c"),20)

func hurt(fell):
	hp-=1
	tone("hurt")
	if hp<=0:
		lost=true
		return
	if fell: respawn()
	else:
		hero.velocity=Vector2(-facing*236,-325)
		burst(hero.position-Vector2(0,55),Color("ff7791"),15)
	hit_time=1.25

func _input(ev):
	if not ev is InputEventKey or ev.echo: return
	if not ev.pressed:
		if ev.keycode in [KEY_SPACE,KEY_W,KEY_UP] and hero.velocity.y< -298: hero.velocity.y=-298
		return
	match ev.keycode:
		KEY_R: reset()
		KEY_M:
			muted=not muted
			if muted: sound.silence()
		KEY_ESCAPE,KEY_P: frozen=not frozen
	if finished or lost or frozen:
		hud.queue_redraw()
		return
	if ev.keycode in [KEY_SPACE,KEY_W,KEY_UP]: jump_queue=0.14
	if ev.keycode in [KEY_J,KEY_X] and clip!="combat": change("combat",0.065)

func _physics_process(dt):
	if finished or lost or frozen: return
	clock+=dt
	hit_time=maxf(0,hit_time-dt)
	slash=maxf(0,slash-dt)
	coyote=0.105 if hero.is_on_floor() else maxf(0,coyote-dt)
	var dir=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var speed=345 if Input.is_key_pressed(KEY_SHIFT) else 156
	if clip=="combat": speed*=0.52
	elif dir!=0: facing=dir
	actor.scale.x=facing*SCALE
	hero.velocity.x=move_toward(hero.velocity.x,speed*dir,dt*(1850 if hero.is_on_floor() else 1170))
	hero.velocity.y=minf(1000,hero.velocity.y+1540*dt)
	if jump_queue>0 and coyote>0:
		hero.velocity.y=-695
		coyote=0
		jump_queue=0
		tone("jump")
		burst(hero.position,Color("a6faff"),7)
	jump_queue=maxf(0,jump_queue-dt)
	var falling=hero.velocity.y>230
	hero.move_and_slide()
	hero.position.x=clampf(hero.position.x,30,4225)
	if falling and hero.is_on_floor(): burst(hero.position,Color("8ff5e0"),9)
	if clip!="combat": change(locomotion())
	if clip in ["run","walk"]: actor.speed=clampf(absf(hero.velocity.x)/(345 if clip=="run" else 156),0.55,1.2)
	actor.advance(dt)
	if hero.position.y>825: hurt(true)
	if hero.is_on_floor() and hero.position.x>1420 and hero.position.x<1920 and checkpoint==SPAWN:
		checkpoint=Vector2(1460,505)
		tone("save")
		burst(checkpoint-Vector2(0,80),Color("75ffe2"),20)
	if hero.is_on_floor() and hero.position.x>2430 and hero.position.x<2770 and checkpoint.x<2400:
		checkpoint=Vector2(2460,534)
		tone("save")
	for star in stars:
		if not star.taken and star.p.distance_to(hero.position-Vector2(0,68))<57:
			star.taken=true
			points+=1
			tone("coin")
			burst(star.p,Color("ffdb73"),9)
	for bot in bots:
		if not bot.live: continue
		bot.p=bot.home+Vector2(37*sin(clock*2.4+bot.home.x),6*sin(clock*4))
		var offset=bot.p-hero.position
		if hit_time<=0 and absf(offset.x)<42 and offset.y<9 and offset.y> -119:
			if hero.velocity.y>0 and offset.y> -8:
				bot.live=false
				kills+=1
				hero.velocity.y=-470
				burst(bot.p,Color("ffb670"),16)
				tone("break")
			else: hurt(false)
	if hero.position.x>=FINISH and hero.is_on_floor() and not lost:
		finished=true
		tone("win")
	for i in range(particles.size()-1,-1,-1):
		var part=particles[i]
		part.t-=dt
		part.p+=part.v*dt
		part.v.y+=386*dt
		if part.t<0: particles.remove_at(i)
	camera_x=lerpf(camera_x,clampf(hero.position.x-373,0,2980),1-exp(-8*dt))
	refresh()

func refresh():
	world.position.x=-round(camera_x)
	far.position.x=-round(camera_x*0.36)
	actor.modulate.a=0.44 if hit_time>0 and sin(clock*30)<0 else 1
	props.queue_redraw()
	hud.queue_redraw()
