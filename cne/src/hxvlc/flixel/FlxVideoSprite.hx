package hxvlc.flixel;

import flixel.FlxG;
import haxe.io.Path;
import openfl.display.BitmapData;
import openfl.display3D.textures.RectangleTexture;

/**
 * PS4: the part of hxvlc's video sprite that mod scripts use, played by sceAvPlayer (cne/video.c).
 * The console decodes only MP4, so an .mp4 next to a .mkv or .mov is played instead of it.
 * There is one player: the video starts when its sprite is visible and takes the player over.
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
	void videoClose(void);
}
')
@:keep
class FlxVideoSprite extends flixel.FlxSprite {
	static var owner:FlxVideoSprite;
	static var hooked:Bool = false;

	/** Scripts hold `bitmap.time = 0` while a video is hidden; here it has not started yet then. */
	public var bitmap:Dynamic = {time: 0.0, length: 0.0, rate: 1.0, volume: 100};

	var file:String;
	var loop:Bool = false;
	var playing:Bool = false;
	var paused:Bool = false;
	var finished:Bool = false;
	var updated:Bool = false;
	var stalled:Bool = false;
	var texture:RectangleTexture;

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);
		if (!hooked) {
			hooked = true;
			// a removed sprite is no longer updated: stop its sound
			FlxG.signals.postUpdate.add(function() {
				if (owner == null) return;
				if (!owner.updated && !owner.stalled) {
					owner.stalled = true;
					untyped __cpp__("videoPause()");
				}
				owner.updated = false;
			});
			FlxG.signals.preStateSwitch.add(releaseOwner);
		}
	}

	public static function releaseOwner():Void {
		if (owner == null) return;
		owner.finished = true;
		owner = null;
		untyped __cpp__("videoClose()");
	}

	public function load(location:Dynamic, ?options:Array<String>):Bool {
		file = null;
		if (location == null) return false;
		var path = Std.string(location);
		var mp4 = Path.withoutExtension(path) + ".mp4";
		for (p in [mp4, path, "/app0/" + mp4, "/app0/" + path])
			if (sys.FileSystem.exists(p)) {
				file = p;
				break;
			}
		loop = options != null && options.join(" ").indexOf("input-repeat") >= 0;
		return file != null;
	}

	public function play():Bool {
		playing = true;
		finished = paused = false;
		return file != null;
	}

	public function stop():Void {
		playing = false;
		if (owner == this) releaseOwner();
	}

	public function pause():Void {
		paused = true;
		if (owner == this) untyped __cpp__("videoPause()");
	}

	public function resume():Void {
		paused = false;
		if (owner == this) untyped __cpp__("videoResume()");
	}

	public function togglePaused():Void {
		if (paused) resume();
		else pause();
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);
		updated = true;
		if (!playing || paused || finished || !visible || file == null) return;

		if (owner != this) {
			releaseOwner();
			if (untyped __cpp__("videoOpen({0}.utf8_str())", file) == 0) {
				finished = true;
				return;
			}
			owner = this;
			stalled = false;
		} else if (stalled) {
			stalled = false;
			untyped __cpp__("videoResume()");
		}

		var state:Int = untyped __cpp__("videoPoll()");
		if (state < 0) {
			releaseOwner();
			// a looping video opens again on the next update
			finished = !loop;
		} else if (state > 0) showFrame();
	}

	@:access(openfl.display3D.Context3D)
	@:access(openfl.display3D.textures.TextureBase)
	function showFrame():Void {
		var w:Int = untyped __cpp__("videoWidth()");
		var h:Int = untyped __cpp__("videoHeight()");
		var context = FlxG.stage.context3D;
		var fresh = texture == null || frameWidth != w || frameHeight != h;
		if (fresh) {
			if (texture != null) texture.dispose();
			texture = context.createRectangleTexture(w, h, BGRA, false);
		}

		context.__bindGLTexture2D(texture.__textureID);
		untyped __cpp__("videoUpload()");
		if (fresh) loadGraphic(BitmapData.fromTexture(texture), false, 0, 0, true);
	}

	override public function draw():Void {
		if (texture != null) super.draw();
	}

	override public function destroy():Void {
		if (owner == this) releaseOwner();
		super.destroy();
		if (texture != null) texture.dispose();
		texture = null;
	}
}
