![preview](/preview.png)

heavily unfinished... basically my first actual [löve](http://love2d.org) project so im just testing the waters... by recreating the entirety of pvz i guess!

i hope this is a Nice Learning Expereince


## how to work

this project doesnt condone piracy!

this repository does **not** contain the game assets, but are required for it to function ; as such you will need the files from your copy of the original game.

- extract main.pak from your Plants vs. Zombies copy
- make a main folder in resources/ and dump the content folders (reanim, compiled, etc) inside

you might now test the project as any other love2d project. if everything is done correctly, it should work (somewhat!)


### music

> [!IMPORTANT]
> ONLY .XM IS SUPPORTED CURRENTLY!! it s also only reimplemented to the extent its used in pvz currently and is still unfinished so expect a lack of features for the time being.

pvz's music is stored as mo3 (xm container); you must first decompress it for playback in this project!!!

the most accessible way is by opening the file in [OpenMPT](https://openmpt.org/) and resaving it as xm.

(its planned for this step to not be necessary in the future...)


## thanks

- [PopCap](https://www.ea.com/es-mx/ea-studios/popcap) and the Plants Vs. Zombies team for the original game & franchise
	- [George Fan](https://twitter.com/thegeorgefan) (game design)
	- [Tod Semple](https://twitter.com/Todnut) (programming)
	- [Laura Shigihara](https://twitter.com/supershigi) (sound)
	- [Rich Werner](https://twitter.com/rich_werner) (art)
	- [Enrique Corts](https://twitter.com/kikekun) (background art)
	- [Matt Holmberg](https://www.ghostcircles.com/matt/) (ui art)
	- ... and more
- [Stable-Decompile](https://github.com/InLiothixi/Stable-Decompile) (game decompilation & tweak)
- [lua-xmlparser](https://github.com/jonathanpoelen/lua-xmlparser) (xml parsing, modded)
- [gifload](https://love2d.org/forums/viewtopic.php?t=82642) (loading like, 5 gif format images i guess)
- [gamera](https://github.com/kikito/gamera) (camera library)
- [30log](https://github.com/Yonaba/30log) (oop library)
- [lua-compress-deflatelua](https://github.com/davidm/lua-compress-deflatelua) (pure lua zlib decompression)
	- [digest.crc32lua](https://github.com/davidm/lua-digest-crc32lua) (dependency)
- [lump](https://github.com/sixFingers/lump) 
	- used function `fromFlashToLove` from this little library. coudnt get a love2d Transform to work accurately (i might just be incompetent though )...
- [PopStudio](https://github.com/PopGameTool/PopStudio) (.compiled / binary format structures)
- the reanim viewer i made in gamemaker 2 years before this


## todo

- finish the entire freaking game
- implement Particles (IN PROGRESS)
- improve Reanimations (attaching particles ~~and more reanimations~~ (that sorta works now))
- use libopenmpt for tracker playback whenever available (maybe )
- thread tracker playback (if its even  possible )
