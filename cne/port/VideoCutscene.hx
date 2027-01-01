package funkin.game.cutscenes;

import flixel.tweens.FlxTween;
import flixel.addons.display.FlxBackdrop;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.backend.FunkinText;
import haxe.Int64;
import haxe.io.FPHelper;
import haxe.io.Path;
import haxe.xml.Access;
#if sys
import sys.io.File;
#end
import openfl.display.BitmapData;
import funkin.backend.system.Logs;
import openfl.display3D.textures.RectangleTexture;
import sys.FileSystem;

/**
 * Substate made for video cutscenes. To use it in a scripted cutscene, call `startVideo`.
 * PS4: MP4/MOV (H.264 + AAC) through sceAvPlayer, see cne/video.c.
 */
@:cppFileCode('
extern "C" {
	int videoOpen(const char* file);
	int videoPoll(void);
	int videoWidth(void);
	int videoHeight(void);
	void videoUpload(void);
	void videoPause(void);
	void videoResume(void);
	void videoRestart(void);
	double videoTime(void);
	void videoClose(void);
}
')
class VideoCutscene extends Cutscene {
	private static var curVideo:Int = 0; // internal for zip videos
	var path:String;

	var cutsceneCamera:FlxCamera;
	var video:FlxSprite;
	var texture:RectangleTexture;
	var bg:FlxSprite;
	var subtitle:FunkinText;

	public var subtitles:Array<CutsceneSubtitle> = [];
	var curSubtitle:Int = 0;

	public function new(path:String, callback:Void->Void) {
		super(callback, false);
		this.path = path;
	}

	public override function create() {
		super.create();

		cutsceneCamera = new FlxCamera();
		cutsceneCamera.bgColor = 0xFF000000;
		FlxG.cameras.add(cutsceneCamera, false);
		cameras = [cutsceneCamera];

		parseSubtitles();

		add(video = new FlxSprite());
		video.antialiasing = true;
		video.visible = false;

		bg = new FlxSprite(0, FlxG.height * 0.85).makeGraphic(1, 1, 0xFF000000);
		bg.alpha = 0.5;
		bg.visible = false;

		subtitle = new FunkinText(0, FlxG.height * 0.875, 0, "", 20);
		subtitle.alignment = CENTER;
		subtitle.visible = false;

		add(bg);
		add(subtitle);

		hxvlc.flixel.FlxVideoSprite.releaseOwner();
		var file = findFile(path);
		if (file == null || untyped __cpp__("videoOpen({0}.utf8_str())", file) == 0) {
			Logs.trace("VIDEO cannot play " + path);
			close();
			return;
		}
		pausable = true;
	}

	/** The real file behind an asset, or the .mov next to a missing .mp4. */
	function findFile(id:String):String {
		var mp4 = Path.withoutExtension(id) + ".mp4";
		if (Assets.exists(mp4)) id = mp4;
		else if (!Assets.exists(id)) id = Path.withoutExtension(id) + ".mov";

		var file = Assets.exists(id) ? Assets.getPath(id) : id;
		if (file == null) return null;

		if (file.startsWith("[ZIP]")) {
			// a video inside a zipped mod is unpacked first
			var dir = "/data/codename/.temp";
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
			file = '$dir/video-${curVideo++}.${Path.extension(id)}';
			sys.io.File.saveBytes(file, Assets.getBytes(id));
		}

		if (FileSystem.exists(file)) return file;
		if (file.startsWith("./")) file = file.substr(2);
		if (file.startsWith("assets/")) file = file.substr(7);
		file = "/app0/assets/" + file;
		return FileSystem.exists(file) ? file : null;
	}

	public function parseSubtitles() {
		var subtitlesPath = '${Path.withoutExtension(path)}.srt';

		if (Assets.exists(subtitlesPath)) {
			var text = Assets.getText('$subtitlesPath').split("\n");
			while(text.length > 0) {
				var head = text.shift();
				if (head == null || head.trim() == "")
					continue; // no head (EOF or empty line), skipping
				if (Std.parseInt(head) == null)
					continue; // invalid index, skipping

				var id = head;
				var time = text.shift();
				if (time == null) continue; // no time (EOF), skipping
				var arrowIndex = time.indexOf('-->');
				if (arrowIndex < 0) continue; // no -->, skipping
				var beginTime = splitTime(time.substr(0, arrowIndex).trim());
				var endTime = splitTime(time.substr(arrowIndex + 3).trim());
				if (beginTime < 0 || endTime < 0) continue; // invalid timestamps

				var subtitleText:Array<String> = [];
				var t:String = text.shift();
				while(t != null && t.trim() != "") {
					subtitleText.push(t);
					t = text.shift();
				}
				if (subtitleText.length <= 0) continue; // empty subtitle, skipping
				var lastSub = subtitles.last();
				if (lastSub != null && lastSub.subtitle == "" && lastSub.time >= beginTime)
					subtitles.pop(); // remove last subtitle auto reset to prevent bugs
				subtitles.push({
					subtitle: subtitleText.join(""),
					time: beginTime * 1000
				});
				subtitles.push({
					subtitle: "",
					time: endTime * 1000
				});
			}
		}
	}

	public static function splitTime(str:String):Float {
		if (str == null || str.trim() == "") return -1;
		var multipliers:Array<Float> = [1, 60, 3600, 86400, 31536000]; // no way a cutscene will last longer than years
		var timeSplit:Array<Null<Float>> = [for(e in str.split(":")) Std.parseFloat(e.replace(",", "."))];
		var time:Float = 0;

		for(k=>i in timeSplit) {
			var mul = multipliers[timeSplit.length - 1 - k];
			if (i != null)
				time += i * mul;
		}
		return time;
	}

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if (paused) return;

		var state:Int = untyped __cpp__("videoPoll()");
		if (state < 0) {
			close();
			return;
		}
		if (state > 0) showFrame();

		var time:Float = untyped __cpp__("videoTime()");
		if (curSubtitle < subtitles.length && subtitles[curSubtitle].time < time) {
			setSubtitle(subtitles[curSubtitle]);
			curSubtitle++;
		}
	}

	@:access(openfl.display3D.Context3D)
	@:access(openfl.display3D.textures.TextureBase)
	function showFrame() {
		var width:Int = untyped __cpp__("videoWidth()");
		var height:Int = untyped __cpp__("videoHeight()");
		var context = FlxG.stage.context3D;
		var fresh = texture == null;
		if (fresh) texture = context.createRectangleTexture(width, height, BGRA, false);

		// bind through OpenFL so its idea of the current texture stays right
		context.__bindGLTexture2D(texture.__textureID);
		untyped __cpp__("videoUpload()");

		if (fresh) {
			video.loadGraphic(BitmapData.fromTexture(texture), false, 0, 0, true);
			var scale:Float = Math.min(FlxG.width / width, FlxG.height / height);
			video.setGraphicSize(Std.int(width * scale), Std.int(height * scale));
			video.updateHitbox();
			video.screenCenter();
			video.visible = true;
		}
	}

	public override function pauseCutscene() {
		untyped __cpp__("videoPause()");
		super.pauseCutscene();
	}

	public override function onResumeCutscene(event) {
		untyped __cpp__("videoResume()");
		super.onResumeCutscene(event);
	}

	public override function onRestartCutscene(event) {
		closeSubState();
		curSubtitle = 0;
		setSubtitle({time: -1, subtitle: ""});
		untyped __cpp__("videoRestart()");
		untyped __cpp__("videoResume()");
	}

	public function setSubtitle(sub:CutsceneSubtitle) {
		if (bg.visible = subtitle.visible = (sub.subtitle.length > 0)) {
			subtitle.text = sub.subtitle;
			subtitle.screenCenter(X);
			bg.scale.set(subtitle.width + 8, subtitle.height + 8);
			bg.updateHitbox();
			bg.setPosition(subtitle.x - 4, subtitle.y - 4);
		}
	}

	public override function destroy() {
		untyped __cpp__("videoClose()");
		FlxG.cameras.remove(cutsceneCamera, true);
		super.destroy();
		if (texture != null) texture.dispose();
	}
}

typedef CutsceneSubtitle = {
	var time:Float; // time in ms
	var subtitle:String; // subtitle text
}
