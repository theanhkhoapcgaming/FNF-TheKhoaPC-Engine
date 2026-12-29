package mikolka.vslice.ui;

/** Shared relative/numeric ordering helper for HScript and Lua. */
class ObjectOrder
{
    static inline var PREFIX:String = "__PSLICE_OBJECT_ORDER__:";
    public static inline function under(target:String):String return PREFIX + "under:" + target;
    public static inline function below(target:String):String return under(target);
    public static inline function above(target:String):String return PREFIX + "above:" + target;
    public static inline function over(target:String):String return above(target);
    public static function isRelative(value:Dynamic):Bool
        return Std.isOfType(value, String) && (cast(value, String).indexOf(PREFIX) == 0);

    public static function move(container:Dynamic, object:Dynamic, position:Dynamic, resolver:String->Dynamic):Bool
    {
        if (container == null || object == null) return false;
        var list:Array<Dynamic> = null;
        if (Std.isOfType(container, Array)) list = cast container;
        else {
            var members:Dynamic = Reflect.getProperty(container, "members");
            if (members != null && Std.isOfType(members, Array)) list = cast members;
        }
        if (list == null) return false;
        var from:Int = list.indexOf(object);
        if (from < 0) return false;
        var destination:Int = 0;
        var relative:Bool = isRelative(position);
        if (relative) {
            var body:String = (cast position:String).substr(PREFIX.length);
            var split:Int = body.indexOf(":");
            if (split < 0 || resolver == null) return false;
            var mode:String = body.substr(0, split);
            var target:Dynamic = resolver(body.substr(split + 1));
            var targetIndex:Int = list.indexOf(target);
            if (targetIndex < 0 || target == object) return false;
            destination = targetIndex + (mode == "above" ? 1 : 0);
        } else if (Std.isOfType(position, Int) || Std.isOfType(position, Float)) destination = Std.int(position);
        else return false;
        list.splice(from, 1);
        if (relative && from < destination) destination--;
        if (destination < 0) destination = 0;
        if (destination > list.length) destination = list.length;
        list.insert(destination, object);
        return true;
    }
}
