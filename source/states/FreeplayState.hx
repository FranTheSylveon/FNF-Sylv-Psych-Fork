package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;

import objects.HealthIcon;
import objects.MusicPlayer;

import openfl.display.BitmapData;

import substates.GameplayChangersSubstate;
import substates.ResetScoreSubState;

import flixel.addons.display.FlxBackdrop;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.tweens.FlxTween;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.sound.FlxSound;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;

typedef CustomSongInfo = {
    var name:String;
    var color:String;
    @:optional var character:String;
    @:optional var textX:Null<Float>;
    @:optional var iconX:Null<Float>;
}

class FreeplayState extends MusicBeatState
{
    var songTextOffsetX:Float = 0; 
    var iconOffsetX:Float = 0;

    var songs:Array<SongMetadata> = [];

    var selector:FlxText;
    private static var curSelected:Int = 0;
    var lerpSelected:Float = 0;
    var curDifficulty:Int = -1;
    private static var lastDifficultyName:String = "Hard";

    var scoreBG:FlxSprite;
    var scoreText:FlxText;
    var diffText:FlxText;
    var lerpScore:Int = 0;
    var lerpRating:Float = 0;
    var intendedScore:Int = 0;
    var intendedRating:Float = 0;

    private var grpSongs:FlxTypedGroup<Alphabet>;
    private var curPlaying:Bool = false;

    private var iconArray:Array<HealthIcon> = [];

    var checkerBg:FlxBackdrop;
    var intendedColor:Int;
    var colorTween:FlxTween;

    var missingTextBG:FlxSprite;
    var missingText:FlxText;

    var bottomString:String;
    var bottomText:FlxText;
    var bottomBG:FlxSprite;

    var player:MusicPlayer;

    override function create()
    {
        persistentUpdate = true;
        PlayState.isStoryMode = false;
        WeekData.reloadWeekFiles(false);

        Mods.loadTopMod();
        
        var jsonPath:String = "assets/shared/data/freeplaySongs.json";
        var customSongs:Array<CustomSongInfo> = [];

        var modJsonPath:String = Paths.mods('data/freeplaySongs.json');
        if (FileSystem.exists(modJsonPath)) {
            jsonPath = modJsonPath;
        }
        
        if (FileSystem.exists(jsonPath)) {
            try {
                var rawJson:String = File.getContent(jsonPath).trim();
                customSongs = Json.parse(rawJson);
            } catch (e:Dynamic) {
                trace('Error parsing freeplay JSON: ' + e);
            }
        }

        if (customSongs.length == 0) {
            customSongs = [
                {name: "Bopeebo", color: "0x8768CF", character: "dad"},
                {name: "Fresh", color: "0x8768CF", character: "dad"},
                {name: "Dad-battle", color: "0x8768CF", character: "dad"}
            ];
        }

        for (song in customSongs)
        {
            var iconChar:String = (song.character != null) ? song.character : "face";
            var songColor:FlxColor = FlxColor.fromString(song.color);
            
            var tX:Float = (song.textX != null) ? song.textX : songTextOffsetX;
            var iX:Float = (song.iconX != null) ? song.iconX : iconOffsetX;

            addSong(song.name, 0, iconChar, songColor, tX, iX);
        }

        var size:Int = 64;
        var bitmap:BitmapData = new BitmapData(size * 2, size * 2, true, 0xFFFFFFFF);
        var color1:FlxColor = 0xFF353535;
        var color2:FlxColor = 0xFF202020;

        bitmap.fillRect(new openfl.geom.Rectangle(0, 0, size, size), color1);
        bitmap.fillRect(new openfl.geom.Rectangle(size, 0, size, size), color2);
        bitmap.fillRect(new openfl.geom.Rectangle(0, size, size, size), color2);
        bitmap.fillRect(new openfl.geom.Rectangle(size, size, size, size), color1);
        
        checkerBg = new FlxBackdrop(bitmap, XY, 0, 0);
        checkerBg.velocity.set(40, 40);
        checkerBg.antialiasing = ClientPrefs.data.antialiasing;
        checkerBg.scrollFactor.set(0, 0);
        add(checkerBg);

        grpSongs = new FlxTypedGroup<Alphabet>();
        add(grpSongs);

        for (i in 0...songs.length)
        {
            var songText:Alphabet = new Alphabet(FlxG.width / 2, FlxG.height / 2 + 120, songs[i].songName, true);
            songText.targetY = i;
            songText.setAlignmentFromString("center");
            songText.distancePerItem.x = 280;
            songText.distancePerItem.y = 0;
            songText.changeY = false;
            grpSongs.add(songText);

            songText.scaleX = Math.min(1, 980 / songText.width);
            songText.setAlignmentFromString("center");
            songText.snapToPosition();

            Mods.currentModDirectory = songs[i].folder;
            var icon:HealthIcon = new HealthIcon(songs[i].songCharacter);
            icon.sprTracker = songText;

            songText.visible = songText.active = songText.isMenuItem = false;
            icon.visible = icon.active = false;

            iconArray.push(icon);
            add(icon);
        }
        WeekData.setDirectoryFromWeek();

        scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
        scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);

        scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 66, 0xFF000000);
        scoreBG.alpha = 0.6;
        add(scoreBG);

        diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
        diffText.font = scoreText.font;
        add(diffText);
        add(scoreText);

        missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
        missingTextBG.alpha = 0.6;
        missingTextBG.visible = false;
        add(missingTextBG);
        
        missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
        missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
        missingText.scrollFactor.set();
        missingText.visible = false;
        add(missingText);

        if(curSelected >= songs.length) curSelected = 0;
        checkerBg.color = songs[curSelected].color;
        intendedColor = checkerBg.color;
        lerpSelected = curSelected;

        var targetDiffIndex:Int = Difficulty.defaultList.indexOf('Hard');
        curDifficulty = (targetDiffIndex != -1) ? targetDiffIndex : Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));

        bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
        bottomBG.alpha = 0.6;
        add(bottomBG);

        bottomString = "Press LEFT/RIGHT to select song / Press UP/DOWN to change difficulty / Press SPACE to listen / Press CTRL to open the Gameplay Changers Menu / Press RESET to Reset your Score and Accuracy.";
        bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width, bottomString, 16);
        bottomText.setFormat(Paths.font("vcr.ttf"), 9 , FlxColor.WHITE, CENTER);
        bottomText.scrollFactor.set();
        add(bottomText);
        
        player = new MusicPlayer(this);
        add(player);
        
        changeSelection();
        updateTexts();
        super.create();
    }

    override function closeSubState() {
        changeSelection(0, false);
        persistentUpdate = true;
        super.closeSubState();
    }

    public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int, textX:Float = 0, iconX:Float = 0)
    {
        var meta:SongMetadata = new SongMetadata(songName, weekNum, songCharacter, color);
        meta.customTextX = textX;
        meta.customIconX = iconX;
        songs.push(meta);
    }

    var instPlaying:Int = -1;
    public static var vocals:FlxSound = null;
    var holdTime:Float = 0;

    override function update(elapsed:Float)
    {
        if (FlxG.sound.music.volume < 0.7)
        {
            FlxG.sound.music.volume += 0.5 * elapsed;
        }

        lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
        lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

        if (Math.abs(lerpScore - intendedScore) <= 10) lerpScore = intendedScore;
        if (Math.abs(lerpRating - intendedRating) <= 0.01) lerpRating = intendedRating;

        var ratingSplit:Array<String> = Std.string(CoolUtil.floorDecimal(lerpRating * 100, 2)).split('.');
        if(ratingSplit.length < 2) ratingSplit.push('');
        while(ratingSplit[1].length < 2) ratingSplit[1] += '0';

        var shiftMult:Int = FlxG.keys.pressed.SHIFT ? 3 : 1;

        if (!player.playingMusic)
        {
            scoreText.text = 'PERSONAL BEST: ' + lerpScore + ' (' + ratingSplit.join('.') + '%)';
            positionHighscore();
            
            if(songs.length > 1)
            {
                if(FlxG.keys.justPressed.HOME)
                {
                    curSelected = 0;
                    changeSelection();
                    holdTime = 0;   
                }
                else if(FlxG.keys.justPressed.END)
                {
                    curSelected = songs.length - 1;
                    changeSelection();
                    holdTime = 0;   
                }
                if (controls.UI_LEFT_P)
                {
                    changeSelection(-shiftMult);
                    holdTime = 0;
                }
                if (controls.UI_RIGHT_P)
                {
                    changeSelection(shiftMult);
                    holdTime = 0;
                }

                if(controls.UI_RIGHT || controls.UI_LEFT)
                {
                    var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
                    holdTime += elapsed;
                    var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

                    if(holdTime > 0.5 && checkNewHold - checkLastHold > 0)
                        changeSelection((checkNewHold - checkLastHold) * (controls.UI_LEFT ? -shiftMult : shiftMult));
                }

                if(FlxG.mouse.wheel != 0)
                {
                    FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
                    changeSelection(-shiftMult * FlxG.mouse.wheel, false);
                }
            }

            if (controls.UI_UP_P)
            {
                changeDiff(-1);
                _updateSongLastDifficulty();
            }
            else if (controls.UI_DOWN_P)
            {
                changeDiff(1);
                _updateSongLastDifficulty();
            }
        }

        if (controls.BACK)
        {
            if (player.playingMusic)
            {
                FlxG.sound.music.stop();
                destroyFreeplayVocals();
                FlxG.sound.music.volume = 0;
                instPlaying = -1;
                player.playingMusic = false;
                player.switchPlayMusic();

                FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
                FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
            }
            else 
            {
                persistentUpdate = false;
                if(colorTween != null) colorTween.cancel();
                FlxG.sound.play(Paths.sound('cancelMenu'));
                MusicBeatState.switchState(new MainMenuState());
            }
        }

        if(FlxG.keys.justPressed.CONTROL && !player.playingMusic)
        {
            persistentUpdate = false;
            openSubState(new GameplayChangersSubstate());
        }
        else if(FlxG.keys.justPressed.SPACE)
        {
            if(instPlaying != curSelected && !player.playingMusic)
            {
                destroyFreeplayVocals();
                FlxG.sound.music.volume = 0;

                Mods.currentModDirectory = songs[curSelected].folder;
                var poop:String = Highscore.formatSong(songs[curSelected].songName.toLowerCase(), curDifficulty);
                PlayState.SONG = Song.loadFromJson(poop, songs[curSelected].songName.toLowerCase());
                
                if (PlayState.SONG.needsVoices)
                {
                    vocals = new FlxSound().loadEmbedded(Paths.voices(PlayState.SONG.song));
                    FlxG.sound.list.add(vocals);
                    vocals.persist = true;
                    vocals.looped = true;
                }
                else if (vocals != null)
                {
                    destroyFreeplayVocals();
                }

                FlxG.sound.playMusic(Paths.inst(PlayState.SONG.song), 0.8);
                if(vocals != null)
                {
                    vocals.play();
                    vocals.volume = 0.8;
                }
                instPlaying = curSelected;

                player.playingMusic = true;
                player.curTime = 0;
                player.switchPlayMusic();
            }
            else if (instPlaying == curSelected && player.playingMusic)
            {
                player.pauseOrResume(player.paused);
            }
        }
        else if (controls.ACCEPT && !player.playingMusic)
        {
            persistentUpdate = false;
            var songLowercase:String = Paths.formatToSongPath(songs[curSelected].songName);
            var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

            try
            {
                PlayState.SONG = Song.loadFromJson(poop, songLowercase);
                PlayState.isStoryMode = false;
                PlayState.storyDifficulty = curDifficulty;

                if(colorTween != null) colorTween.cancel();
            }
            catch(e:Dynamic)
            {
                var errorStr:String = e.toString();
                if(errorStr.startsWith('[file_contents,assets/data/')) errorStr = 'Missing file: ' + errorStr.substring(34, errorStr.length-1);
                missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
                missingText.screenCenter(Y);
                missingText.visible = true;
                missingTextBG.visible = true;
                FlxG.sound.play(Paths.sound('cancelMenu'));

                updateTexts(elapsed);
                super.update(elapsed);
                return;
            }
            LoadingState.loadAndSwitchState(new PlayState());
            FlxG.sound.music.volume = 0;
            destroyFreeplayVocals();
        }
        else if(controls.RESET && !player.playingMusic)
        {
            persistentUpdate = false;
            openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
            FlxG.sound.play(Paths.sound('scrollMenu'));
        }

        updateTexts(elapsed);
        super.update(elapsed);
    }

    public static function destroyFreeplayVocals() {
        if(vocals != null) {
            vocals.stop();
            vocals.destroy();
        }
        vocals = null;
    }

    function changeDiff(change:Int = 0)
    {
        if (player.playingMusic) return;

        curDifficulty += change;

        if (curDifficulty < 0)
            curDifficulty = Difficulty.list.length - 1;
        if (curDifficulty >= Difficulty.list.length)
            curDifficulty = 0;

        intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
        intendedRating = Highscore.getRating(songs[curSelected].songName, curDifficulty);

        lastDifficultyName = Difficulty.getString(curDifficulty);
        diffText.text = (Difficulty.list.length > 1) ? '< ' + lastDifficultyName.toUpperCase() + ' >' : lastDifficultyName.toUpperCase();

        positionHighscore();
        missingText.visible = false;
        missingTextBG.visible = false;
    }

    function changeSelection(change:Int = 0, playSound:Bool = true)
    {
        if (player.playingMusic) return;

        _updateSongLastDifficulty();
        if(playSound) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

        var lastList:Array<String> = Difficulty.list;
        curSelected += change;

        if (curSelected < 0) curSelected = songs.length - 1;
        if (curSelected >= songs.length) curSelected = 0;
            
        var newColor:Int = songs[curSelected].color;
        if(newColor != intendedColor) {
            if(colorTween != null) colorTween.cancel();
            intendedColor = newColor;
            colorTween = FlxTween.color(checkerBg, 1, checkerBg.color, intendedColor, {
                onComplete: function(twn:FlxTween) { colorTween = null; }
            });
        }

        for (i in 0...iconArray.length) iconArray[i].alpha = 0.6;
        iconArray[curSelected].alpha = 1;

        var bullShit:Int = 0;
        for (item in grpSongs.members)
        {
            bullShit++;
            item.alpha = (item.targetY == curSelected) ? 1 : 0.6;
        }
        
        Mods.currentModDirectory = songs[curSelected].folder;
        PlayState.storyWeek = songs[curSelected].week;
        
        Difficulty.loadFromWeek();
        
        var savedDiff:String = songs[curSelected].lastDifficulty;
        var hardIndex:Int = Difficulty.list.indexOf('Hard');
        
        if(savedDiff != null && !lastList.contains(savedDiff) && Difficulty.list.contains(savedDiff))
            curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
        else if(hardIndex != -1)
            curDifficulty = hardIndex;
        else if(Difficulty.list.contains(Difficulty.getDefault()))
            curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
        else
            curDifficulty = 0;

        changeDiff();
        _updateSongLastDifficulty();
    }

    inline private function _updateSongLastDifficulty()
    {
        songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty);
    }

    private function positionHighscore() {
        scoreText.x = FlxG.width - scoreText.width - 6;
        scoreBG.scale.x = FlxG.width - scoreText.x + 6;
        scoreBG.x = FlxG.width - (scoreBG.scale.x / 2);
        diffText.x = Std.int(scoreBG.x + (scoreBG.width / 2)) - (diffText.width / 2);
    }

    var _drawDistance:Int = 4;
    var _lastVisibles:Array<Int> = [];
    public function updateTexts(elapsed:Float = 0.0)
    {
        lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));
        for (i in _lastVisibles)
        {
            grpSongs.members[i].visible = grpSongs.members[i].active = false;
            iconArray[i].visible = iconArray[i].active = false;
        }
        _lastVisibles = [];

        var min:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected - _drawDistance)));
        var max:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected + _drawDistance)));
        for (i in min...max)
        {
            var item:Alphabet = grpSongs.members[i];
            item.visible = item.active = true;
            item.x = ((item.targetY - lerpSelected) * item.distancePerItem.x) + item.startPosition.x + songs[i].customTextX;
            item.y = item.startPosition.y;

            var icon:HealthIcon = iconArray[i];
            icon.visible = icon.active = true;
            icon.x += songs[i].customIconX;
            _lastVisibles.push(i);
        }
    }

    override function destroy():Void
    {
        super.destroy();
        FlxG.autoPause = ClientPrefs.data.autoPause;
        if (!FlxG.sound.music.playing)
            FlxG.sound.playMusic(Paths.music('freakyMenu'));
    }   
}

class SongMetadata
{
    public var songName:String = "";
    public var week:Int = 0;
    public var songCharacter:String = "";
    public var color:Int = -7179779;
    public var folder:String = "";
    public var lastDifficulty:String = null;
    
    public var customTextX:Float = 0;
    public var customIconX:Float = 0;

    public function new(song:String, week:Int, songCharacter:String, color:Int)
    {
        this.songName = song;
        this.week = week;
        this.songCharacter = songCharacter;
        this.color = color;
        this.folder = Mods.currentModDirectory;
        if(this.folder == null) this.folder = '';
    }
}