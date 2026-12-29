package mikolka.stages.objects;

#if !LEGACY_PSYCH
import objects.Character;
#end

class StageSpotlight extends BaseStage{
    static function trimCoordinate(value:String):String
    {
        var start = 0;
        var end = value.length;
        while (start < end && value.charCodeAt(start) <= 32) start++;
        while (end > start && value.charCodeAt(end - 1) <= 32) end--;
        return value.substring(start, end);
    }

    var dadbattleBlack:BGSprite;
	var dadbattleLight:BGSprite;
	var dadbattleFog:DadBattleFog;
    var X:Int;
    var Y:Int;
    var spotlightEnabled:Bool = false;
    public function new(X:Int,Y:Int) {
        super();
        this.X = X;
        this.Y = Y;
    }
    
    #if LEGACY_PSYCH
	override function eventPushed(event:Note.EventNote)
	#else
	override function eventPushed(event:objects.Note.EventNote)
	#end
	{
		switch(event.event)
		{
			case "Dadbattle Spotlight":
				dadbattleBlack = new BGSprite(null, -800, -400, 0, 0);
				dadbattleBlack.makeGraphic(Std.int(FlxG.width * 2), Std.int(FlxG.height * 2), FlxColor.BLACK);
				dadbattleBlack.alpha = 0.25;
				dadbattleBlack.visible = false;
				add(dadbattleBlack);

				dadbattleLight = new BGSprite('spotlight', 400, -400);
				dadbattleLight.alpha = 0.375;
				dadbattleLight.blend = ADD;
				dadbattleLight.visible = false;
				add(dadbattleLight);

				dadbattleFog = new DadBattleFog(X,Y);
				dadbattleFog.visible = false;
				add(dadbattleFog);
		}
	}

    override function eventCalled(eventName:String, value1:String, value2:String, flValue1:Null<Float>, flValue2:Null<Float>, strumTime:Float)
        {
            switch(eventName)
            {
                case "Dadbattle Spotlight":
                    // The handler is registered globally, but only allocates these objects
                    // when this song actually contains a Dadbattle Spotlight event.
                    if (dadbattleBlack == null || dadbattleLight == null || dadbattleFog == null) return;
                    if(flValue1 == null) flValue1 = 0;
                    var val:Int = Math.round(flValue1);
    
                    switch(val)
                    {
                        case 1, 2, 3: //enable and target dad
                            if(val == 1) //enable
                            {
                                dadbattleBlack.visible = true;
                                dadbattleLight.visible = true;
                                dadbattleFog.visible = true;
                                if (!spotlightEnabled)
                                {
                                    defaultCamZoom += 0.12;
                                    spotlightEnabled = true;
                                }
                            }
    
                            // Value 2 is an optional offset from the selected character, not an absolute position.
                            // Format: "x,y" or "(x,y)". Positive X moves right; positive Y moves down.
                            var offsetX:Float = 0;
                            var offsetY:Float = 0;
                            var customOffset = value2 == null ? "" : trimCoordinate(value2);
                            if (customOffset.length > 0)
                            {
                                if (customOffset.charAt(0) == "(") customOffset = customOffset.substring(1);
                                if (customOffset.length > 0 && customOffset.charAt(customOffset.length - 1) == ")")
                                    customOffset = customOffset.substring(0, customOffset.length - 1);
                                var offsets = customOffset.split(",");
                                if (offsets.length == 2)
                                {
                                    var parsedX = Std.parseFloat(trimCoordinate(offsets[0]));
                                    var parsedY = Std.parseFloat(trimCoordinate(offsets[1]));
                                    if (!Math.isNaN(parsedX) && !Math.isNaN(parsedY))
                                    {
                                        offsetX = parsedX;
                                        offsetY = parsedY;
                                    }
                                }
                            }

                            var who:Character = val > 2 ? boyfriend : dad;
                            var targetX:Float = who.getGraphicMidpoint().x + offsetX;
                            var targetY:Float = who.y + who.height + 50 + offsetY;

                            dadbattleLight.alpha = 0;
                            new FlxTimer().start(0.12, function(tmr:FlxTimer) {
                                dadbattleLight.alpha = 0.375;
                            });
                            dadbattleLight.setPosition(targetX - dadbattleLight.width / 2, targetY - dadbattleLight.height);
                            FlxTween.tween(dadbattleFog, {alpha: 0.7}, 1.5, {ease: FlxEase.quadInOut});
    
                        default:
                            dadbattleBlack.visible = false;
                            dadbattleLight.visible = false;
                            if (spotlightEnabled)
                            {
                                defaultCamZoom -= 0.12;
                                spotlightEnabled = false;
                            }
                            FlxTween.tween(dadbattleFog, {alpha: 0}, 0.7, {onComplete: function(twn:FlxTween) dadbattleFog.visible = false});
                    }
            }
        }
}