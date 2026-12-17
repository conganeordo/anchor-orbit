extends Node
var bank={}
var voices=[]
var next=0

func _ready():
	for i in 6:
		var player=AudioStreamPlayer.new()
		voices.append(player)
		player.volume_db=-16
		add_child(player)
	var notes={"coin":[780,1170],"hurt":[240,120,65],"jump":[250,390,520],"swipe":[490,218,91],"save":[440,550,660],"break":[160,92,58],"win":[523,659,784,1046,1318]}
	for key in notes:
		var wav=AudioStreamWAV.new()
		wav.mix_rate=22050
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		var bytes=PackedByteArray()
		var n=2205 if key=="win" else 1160
		bytes.resize(n*2*notes[key].size())
		var offset=0
		for freq in notes[key]:
			for i in n:
				var wave=sin(TAU*freq*i/wav.mix_rate)*sin(PI*i/n)
				bytes.encode_s16(offset,int(wave*23000))
				offset+=2
		wav.data=bytes
		bank[key]=wav

func play_note(key):
	var voice=voices[next]
	voice.stream=bank[key]
	voice.play()
	next=(next+1)%voices.size()

func silence():
	for voice in voices:
		voice.stop()
		voice.stream=null

func _exit_tree():
	silence()
