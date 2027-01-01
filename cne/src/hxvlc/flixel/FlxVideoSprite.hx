package hxvlc.flixel;

/**
 * PS4: the port has no video playback. Mod scripts still import this class, so it exists,
 * accepts the usual calls and draws nothing.
 */
@:keep
class FlxVideoSprite extends flixel.FlxSprite {
	public var bitmap:Dynamic = {time: 0.0, length: 0.0, rate: 1.0, volume: 100};

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);
	}

	public function load(location:Dynamic, ?options:Array<String>):Bool return true;
	public function play():Bool return true;
	public function stop():Void {}
	public function pause():Void {}
	public function resume():Void {}
	public function togglePaused():Void {}

	override public function draw():Void {}
}
