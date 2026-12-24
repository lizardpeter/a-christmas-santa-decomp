"""Types of messages that the original's own metadata doesn't settle: framework methods, and selectors that several of
its classes declare with different types (the game's receiver decides)."""

P = "{CGPoint=ff}"
ENCODINGS = {
    "setPosition:": f"v16@0:4{P}8", "position": f"{P}8@0:4", "setVisible:": "v12@0:4c8",
    "stringWithFormat:": "@12@0:4@8", "stringByAppendingPathComponent:": "@12@0:4@8", "UTF8String": "*8@0:4",
    "setVolume:": "v12@0:4f8", "view": "@8@0:4", "numberWithBool:": "@12@0:4c8", "numberWithInt:": "@12@0:4i8",
    "locationInView:": f"{P}12@0:4@8", "allObjects": "@8@0:4", "setMultipleTouchEnabled:": "v12@0:4c8",
    "setUserInteractionEnabled:": "v12@0:4c8", "addButtonWithTitle:": "i12@0:4@8", "whiteColor": "@8@0:4",
    "sleepForTimeInterval:": "v16@0:4d8", "sharedApplication": "@8@0:4", "new": "@8@0:4",
    "setTransform:": "v32@0:4{CGAffineTransform=ffffff}8", "setStatusBarHidden:animated:": "v16@0:4c8c12",
    "setKeyboardType:": "v12@0:4i8", "makeKeyAndVisible": "v8@0:4", "mainScreen": "@8@0:4",
    "initWithTarget:selector:object:": "@20@0:4@8:12@16", "floatValue": "f8@0:4", "text": "@8@0:4",
    "dictionaryWithObjectsAndKeys:": "@12@0:4@8", "bounds": "{CGRect={CGPoint=ff}{CGSize=ff}}8@0:4",
    "initWithFrame:": "@24@0:4{CGRect={CGPoint=ff}{CGSize=ff}}8", "addSubview:": "v12@0:4@8", "addOperation:": "v12@0:4@8",
    "objectAtIndex:": "@12@0:4I8", "addObject:": "v12@0:4@8", "show": "v8@0:4", "retain": "@8@0:4", "alloc": "@8@0:4",
    "release": "v8@0:4", "autorelease": "@8@0:4", "init": "@8@0:4", "dealloc": "v8@0:4", "setBackgroundColor:": "v12@0:4@8",
    "setTitle:": "v12@0:4@8", "setMessage:": "v12@0:4@8", "setDelegate:": "v12@0:4@8", "count": "I8@0:4",
    "displaySize": "{CGSize=ff}8@0:4", "winSize": "{CGSize=ff}8@0:4", "resume": "v8@0:4", "pause": "v8@0:4",
}
# messages with a variable argument list: how it ends
UNTIL_NIL = {"animationWithName:delay:images:", "menuWithItems:", "dictionaryWithObjectsAndKeys:"}
FORMAT = {"stringWithFormat:"}
