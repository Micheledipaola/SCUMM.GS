*-----------------------------------------------------------------------
* SCUMM for the Apple IIGS - an interpreter for the V2 games
* (Maniac Mansion, Zak McKracken)
*
* It reads the original .LFL files directly: the index, the rooms, the
* scripts. Nothing is pre-cooked, so the same program serves any V2 game
* and the disk stays small (567 KB instead of the 1.7 MB a set of
* already-converted rooms would need).
*
* The EGA palette lands exactly on the IIGS four-bits-per-channel grid:
* the game's colour indices are already the screen's indices, and with
* the same sixteen colours on every scanline no remapping table is
* needed, unlike BASS.
*
* Merlin32 / Brutal Deluxe
*
* Copyright (C) 2026 Michele Di Paola
*
* This program is free software; you can redistribute it and/or modify it
* under the terms of the GNU General Public License as published by the
* Free Software Foundation; either version 2 of the License, or (at your
* option) any later version. It comes with ABSOLUTELY NO WARRANTY.
*
* The file formats and the opcode table were worked out from ScummVM and
* scummvm-tools, which are GPL-2.0-or-later.
*-----------------------------------------------------------------------
                 rel
                 dsk   SCUMM
                 typ   $B3
                 xc
                 xc
                 use   4/Util.Macs
                 use   4/Locator.Macs
                 use   4/Mem.Macs
                 use   4/Misc.Macs
                 use   4/Event.Macs
                 use   4/Qd.Macs
                 use   4/Sound.Macs
                 use   4/QdAux.Macs
                 use   4/Window.Macs
                 use   4/Menu.Macs
                 use   4/Ctl.Macs
                 use   4/Line.Macs
                 use   4/Dialog.Macs
                 use   4/List.Macs
                 use   4/Std.Macs

*----- screen ----------------------------------------------------------
SHRBASE          =     $E12000
SCBOFF           =     $7D00
PALOFF           =     $7E00
SCRW             =     160            ; bytes per screen row
SCRW2            =     320            ; and the pixels, which are double
SCRPIX           =     320
ROOMROWS         =     128            ; V2's play area
BENCH            =     0              ; 1: time MVN against the slam once
INVBUF           =     $FFFF          ; TabDisco: InvBuf, which lives at zpInv
SLAMSIZE         =     20480          ; ROOMROWS*SCRW: the window in bank $01
CPROVA           =     256            ; bytes CacheProva tries
SLAMADDR         =     $012A00        ; $01:2000+ROOMOFF

* The V2 screen, the way initScreens divides it: two lines of text at
* the top, then the room, then the panel. The scripts count rows on this
* layout, which is why they place the verbs at 152.
ROOMTOP          =     16             ; the room starts below the speech
PUNTMAR          =     8              ; room left around the pointer
ROOMOFF          =     2560           ; 16*160: its first byte
ROOMOFF2         =     2720           ; and the next row
MSGTOP           =     0              ; the speech: two rows at the top
MSGFONDO         =     16
PANTOP           =     144            ; the panel
PANOFF           =     23040          ; 144*160
PANEND           =     32000
SENTTOP          =     144            ; the sentence being built
INVTOP           =     176            ; the four inventory boxes
INVROW2          =     184
COLFRECCIA       =     6              ; the arrows, as in the original
DBGTOP           =     192            ; the last row, for faults
CRED1TOP         =     146            ; interpreter credit, just under the title
MSGMAX           =     240
NNOMI            =     40             ; renamed objects
NNOMISALV        =     10             ; how many the first save format holds
INVSLOTS         =     80             ; objects that can be carried, as
*                                     ; in the reference interpreter
INVARENA         =     7680           ; their descriptions, packed one
*                                     ; after another: the longest obcd
*                                     ; in Zak is 467 bytes, and a fixed
*                                     ; slot wide enough for that one,
*                                     ; eighty times over, would not fit
*                                     ; in the bank
PREPLEN          =     6
NACT             =     25             ; the game's actors
NCOST            =     6              ; costumes held in memory at once
* Zak costume 3 (Melissa) is 5049 bytes; 4096 truncated the L6 hood
* cel at +4412 so the TV head never drew. 8K holds every Zak costume.
COSTLEN          =     8192
COSTSIZE         =     49152          ; NCOST * COSTLEN
NVERBS           =     16             ; the game uses fifteen
VERBNAME         =     40             ; Zak's credit lines are this long
NSENT            =     6              ; sentences waiting
VERBTOP          =     152            ; where the game puts the panel
VERBEND          =     176
* The three verb-panel colours, as the DOS version sets them: picked by
* o2_verbOps, in the branch that is neither C64 nor NES.
COLVERB          =     2              ; at rest: EGA green
COLVERBHI        =     14             ; under the pointer: the yellow
COLVERBDIM       =     8              ; disabled by the game: dark grey
COLSENT          =     13             ; the purple of sentence and inventory
COLSENTHI        =     14

VAR_MOUSEX       =     30
VAR_MOUSEY       =     31
VAR_CLICKAREA    =     32
VAR_CLICKVERB    =     33
VAR_CLICKOBJ     =     35
VAR_ACTVERB      =     8
VAR_ACTOBJ1      =     9
VAR_ACTOBJ2      =     10
VAR_VERBOK       =     18
VAR_CURSOR       =     21             ; the game keeps the cursor state here
VAR_SENTPREP     =     29
VAR_TIMERNEXT    =     25
VAR_ACTMIN       =     19
VAR_ACTMAX       =     20
XMOVE0           =     $FFB8          ; -72: V2's fixed offset
YMOVE0           =     $FF9C          ; -100
VAR_HAVEMSG      =     3              ; "there is a message on screen"
VAR_CHARCNT      =     7              ; how many letters have come out
VAR_LAST_SOUND   =     37
VAR_MUSTIMER     =     17             ; how far the music has got
VAR_MACHSPD      =     6              ; how fast the machine is (Zak intro)
VAR_BACKVERB     =     38             ; the verb to fall back to after a sentence
VAR_KEY          =     39             ; the key pressed, as V2 counts it
VAR_SENTVERB     =     26
VAR_SENTOBJ1     =     27
VAR_SENTOBJ2     =     28
SCR_VERB         =     4              ; the script the game uses for clicks
SCR_SENT         =     2              ; and the one that runs sentences
SCR_ENTRA        =     5              ; the one that runs on entering a room

*----- memory ----------------------------------------------------------
RAWSIZE          =     41472          ; the biggest .LFL: 25510 on DOS,
*                                        but 40861 in the Amiga release,
*                                        whose rooms carry more picture
PIXSIZE          =     65536          ; 960*128 at half a byte = 61440
SLOTS            =     20             ; scripts at once (ScummVM has far more: with
*                                        twelve, the airport already used ten before the
*                                        first click and a script could fail to start)
SLOTLEN          =     $0C00          ; 3072 bytes per script (the
RESSIZE          =     $F000          ; biggest real one takes 2674)
MASKSIZE         =     20480          ; 960/8 by 128: one bit per pixel

*----- the game --------------------------------------------------------
MAGICV2          =     $0100          ; signature of the DOS V2 index
MAGICV1          =     $0A31          ; the classic index is SCUMM V1
ZAKOBJ           =     780            ; both enhanced V2 indexes have 780
ZAKSCR           =     155            ; Zak scripts; Maniac's index has 179
ZAKS1SOGNO       =     $0082          ; script 1: office ESC -> dream (ZakEnh)
NVARS            =     256
MAXOBJ           =     800
GEOMAX           =     34                   ; objects a room can have in the picture table
MAXSCR           =     256
MAXCOS           =     64
MAXSND           =     128
SFXDIR           =     1032           ; GSFX header plus 128 entries of 8
SFXPLAY          =     $8000          ; one 32K DOC bank at a time
SFXALLOC         =     $8100          ; 32K plus a page for alignment
SFXGEN           =     $0101          ; ch 0, generator 1, free-form (TN #37)
SFXSTOP          =     $0002          ; bitmask: generator 1
MUSVOL           =     140            ; DOC volume (0-255); 200 clipped 4 voices
MUSIDX           =     256
MUSTRK           =     40000                ; one Amiga track's events
MUSSEQ           =     16384

VAR_ROOM         =     4
VAR_OVERRIDE     =     5              ; 1 after ESC skips a cutscene
VAR_LIGHTS       =     12
VAR_CAMMIN       =     23
VAR_CAMMAX       =     24
VAR_CAMPOS       =     2
VAR_EGO          =     0

* The system variables, already counted in bytes: Merlin evaluates
* expressions left to right, so Vars+VAR_X*2 would mean (Vars+VAR_X)*2.
* Keeping the doubled value here lets us simply write Vars+VO_X.
VO_ACTOBJ1        =     VAR_ACTOBJ1*2
VO_ACTOBJ2        =     VAR_ACTOBJ2*2
VO_ACTVERB        =     VAR_ACTVERB*2
VO_CAMMAX         =     VAR_CAMMAX*2
VO_CAMMIN         =     VAR_CAMMIN*2
VO_CAMPOS         =     VAR_CAMPOS*2
VO_EGO            =     VAR_EGO*2
VO_CLICKAREA      =     VAR_CLICKAREA*2
VO_CLICKVERB      =     VAR_CLICKVERB*2
VO_CLICKOBJ       =     VAR_CLICKOBJ*2
VO_LIGHTS         =     VAR_LIGHTS*2
VO_MOUSEX         =     VAR_MOUSEX*2
VO_MOUSEY         =     VAR_MOUSEY*2
VO_ROOM           =     VAR_ROOM*2
VO_SENTOBJ1       =     VAR_SENTOBJ1*2
VO_SENTOBJ2       =     VAR_SENTOBJ2*2
VO_SENTVERB       =     VAR_SENTVERB*2
VO_VERBOK         =     VAR_VERBOK*2
VO_CURSOR         =     VAR_CURSOR*2
VO_SENTPREP       =     VAR_SENTPREP*2
VO_TIMERNEXT      =     VAR_TIMERNEXT*2
VO_ACTMIN         =     VAR_ACTMIN*2
VO_ACTMAX         =     VAR_ACTMAX*2
VO_BACKVERB       =     VAR_BACKVERB*2
VO_HAVEMSG        =     VAR_HAVEMSG*2
VO_CHARCNT        =     VAR_CHARCNT*2
VO_KEY            =     VAR_KEY*2
VO_LASTSND        =     VAR_LAST_SOUND*2
VO_MUSTIMER       =     VAR_MUSTIMER*2
VO_MACHSPD        =     VAR_MACHSPD*2
VO_OVERRIDE       =     VAR_OVERRIDE*2

MORTO            =     0
VIVO             =     1
DA_POOL          =     0
DA_STANZA        =     1
DA_MANO          =     2

*----- how a command ended ---------------------------------------------
VAI              =     0              ; carry on with the next
CEDI             =     1              ; the script yields
FINE             =     2              ; the script has ended

CreateGS         =     $2001
DestroyGS        =     $2002
OpenGS           =     $2010
ReadGS           =     $2012
WriteGS          =     $2013
CloseGS          =     $2014
GetEOFGS         =     $2019
GetPrefixGS      =     $200A

* The save-game disk
NPOS             =     10             ; the slots on disk, Game A..J
FIRMALEN         =     8
CAPOLEN          =     FIRMALEN
SCR_VERBI_MM     =     164            ; Maniac: rebuilds the verb panel
SCR_VERBI_ZAK    =     19             ; Zak: same job (room 50 exit starts it too)
SetMarkGS        =     $2016
QuitGS           =     $2029

*----- our own direct page ---------------------------------------------
zpRaw            =     $00            ; the current room's file
zpRes            =     $04            ; the script store
zpCode           =     $08            ; the code being run
zpPix            =     $0C            ; the room pixels (a whole bank)
zpSrc            =     $10            ; where the compression is read
zpStr            =     $14
zpBg             =     $18            ; the room without objects, to put them back
zpCost           =     $1C            ; the costume store
zpMask           =     $20            ; the mask: who is in front of whom
zpNome           =     $24            ; the description whose name we want
zpSfx            =     $28            ; packed Amiga samples (SFX file)
zpMusI           =     $2C            ; GMUS index (MUSI)
zpMus            =     $30            ; current track events (MUSQ)
zpDoc            =     $34            ; long pointer while copying into DOC RAM
zpPix2           =     $38            ; the picture, at the column being drawn
zpMask0          =     $3C            ; the room's own mask as decoded, kept
*                                       so a piece of it can be put back
zpCel            =     $40            ; the picture at the pair of columns
zpCelM           =     $44            ; the mask, at those same columns
zpCC             =     $48            ; the cel cache (CCInizio), a block of its own
CCNB             =     256            ; cel cache buckets, 48 bytes each at the start
CCDATA           =     12288          ; where the cached cels start (256*48)
CCMARGINE        =     4400           ; room one recorded step may need
* The cel cache's own variables live in the game's direct page, out of
* the program bank (which is full) and a cycle cheaper to reach.
CCOn             =     $50
CCRec            =     $52
CCPtr            =     $54
CCTop            =     $56
CCW              =     $58
CCStart          =     $5A
CCGen            =     $5C
CCB              =     $5E
CCT              =     $60
CCCol            =     $62
CCY              =     $64
CCS              =     $66
CCE              =     $68
CCN              =     $6A
CCIx             =     $6C
CCIy             =     $6E
CCV1             =     $70
CCV2             =     $72
CCKey            =     $74            ; 44 bytes: address, CelW, CelH, MirrorOn, SolaPrima, CelPal
FraseOra         =     $A0            ; a game frame went by since the last hover look
PtoXPrima        =     $A2            ; where the pointer was then
PtoYPrima        =     $A4
zpOI             =     $A6            ; the objects' starting states (ObjInit), a block of its own
zpSrcR           =     $AA            ; RettCopia: from
zpDstR           =     $AE            ; RettCopia: to
zpObj            =     $B2            ; the room with its objects and no characters (ObjFoto)
ObjOn            =     $B6            ; zpObj has its block
ObjValido        =     $B8            ; zpObj matches the room as composed
ObjUsato         =     $BA            ; this rectangle came back from zpObj
PixPulito        =     $BC            ; zpPix holds a freshly decoded room, nobody drawn on it
SlotFrz          =     $BE            ; SLOTS words: how many cutscenes froze this script
FrzLiv           =     $E6            ; cutscenes open that froze the others
Sciolti          =     $E8            ; RunScripts: live scripts not frozen, this pass
zpInv            =     $EA            ; InvBuf: the carried objects' descriptions, a block of its own

*=======================================================================
Start            phk
                 plb
                 clc
                 xce
                 rep   #$30
                 mx    %00

                 _TLStartUp
                 pha
                 _MMStartUp
                 pla
                 sta   MyID
                 _MTStartUp

* The Finder's tools are unloaded when it quits: every application loads
* its own from *:System:Tools, including the RAM patches of the ROM
* tools (QuickDraw, Event Manager, ...), before starting any of them.
                 lda   #1
                 jsr   SfPasso
                 PushPtr ToolList
                 _LoadTools
                 bcc   :tlok
                 sta   SfErr
:tlok
*----- QuickDraw (3), Event Manager, ours, Sound -----------------------
                 PushLong #0
                 PushLong #$0700
                 PushWord MyID
                 PushWord #$C005
                 PushLong #0
                 _NewHandle
                 PullLong DPHandle
                 bcc   :dpok
                 jmp   NoMem
:dpok            lda   DPHandle
                 sta   $00
                 lda   DPHandle+2
                 sta   $02
                 lda   [$00]
                 sta   DPAddr

                 lda   DPAddr
                 clc
                 adc   #$0600
                 sta   SndDP

                 lda   DPAddr
                 clc
                 adc   #$0500
                 sta   GameDP
                 tcd
                 stz   CCOn                 ; the page is not cleared: no cel cache yet
                 stz   ObjOn
                 stz   ObjValido
                 stz   ObjUsato

* 640 for the Standard File dialog, like the Finder; the game switches
* to 320 once a folder has been chosen (Avvia320).
                 lda   #2
                 jsr   SfPasso
                 PushWord DPAddr
                 PushWord #$0080
                 PushWord #640
                 PushWord MyID
                 _QDStartUp

                 lda   DPAddr
                 clc
                 adc   #$0300
                 pha
                 PushWord #20
                 PushWord #0
                 PushWord #640
                 PushWord #0
                 PushWord #200
                 PushWord MyID
                 _EMStartUp

*----- bank $01: the window rows of the shadowed screen (SlamStanza) ----
* Asked for first, before the big blocks can land on it. If somebody
* already owns it, the window is copied with MVN as before.
                 PushLong #0
                 PushLong #SLAMSIZE
                 PushWord MyID
                 PushWord #$C002            ; locked, fixed, at this address
                 PushLong #SLAMADDR
                 _NewHandle
                 sta   SlamErr
                 PullLong TmpHandle
                 bcs   :noslam
                 inc   SlamOn
:noslam
*----- the three memory blocks -----------------------------------------
* No alignment is needed: the 65816's [long pointer],Y addressing carries
* into the bank by itself, and the offsets in here never exceed the
* 61440 bytes of one room.
                 PushLong #RAWSIZE
                 PushWord #$C010            ; locked, fixed, never crossing a bank
                 jsr   GetBlock
                 bcc   :rawok
:nomem0          jmp   NoMem
:rawok           anop
                 lda   BlockLo
                 sta   zpRaw
                 lda   BlockHi
                 sta   zpRaw+2
                 PushLong #800              ; ObjInit: out of the program bank
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem0
                 lda   BlockLo
                 sta   zpOI
                 lda   BlockHi
                 sta   zpOI+2
                 PushLong #INVARENA          ; InvBuf, out of the program bank
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem0
                 lda   BlockLo
                 sta   zpInv
                 lda   BlockHi
                 sta   zpInv+2
                 ldy   #INVARENA-2          ; nothing in it yet
                 lda   #0
:invz            sta   [zpInv],y
                 dey
                 dey
                 bpl   :invz

                 PushLong #RESSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem0
                 lda   BlockLo
                 sta   zpRes
                 lda   BlockHi
                 sta   zpRes+2

                 PushLong #PIXSIZE
                 PushWord #$C010            ; locked and fixed
                 jsr   GetBlock
                 bcs   :nomem0
                 lda   BlockLo
                 sta   zpPix
                 sta   PixBase
                 lda   BlockHi
                 sta   zpPix+2
                 jsr   SlamGen

                 PushLong #PIXSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem
                 lda   BlockLo
                 sta   zpBg
                 lda   BlockHi
                 sta   zpBg+2

                 PushLong #MASKSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem
                 lda   BlockLo
                 sta   zpMask
                 lda   BlockHi
                 sta   zpMask+2

* A second copy of the plane, holding the room's own mask with no object
* stamped on it. With it, putting one object's rectangle back costs that
* rectangle instead of decoding the whole room's mask again.
                 PushLong #MASKSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :nomem
                 lda   BlockLo
                 sta   zpMask0
                 lda   BlockHi
                 sta   zpMask0+2

                 PushLong #COSTSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcc   :memok
:nomem           jmp   NoMem
:memok           lda   BlockLo
                 sta   zpCost
                 lda   BlockHi
                 sta   zpCost+2

*----- go --------------------------------------------------------------
                 jsr   ScegliGioco
                 bcc   :cartella
                 jmp   Shutdown
:cartella        jsr   Avvia320
                 jsr   ClearScreen
                 jsr   SetPalette
                 jsr   SfMostraErr          ; a Toolbox failure is said, not hidden
                 jsr   InitEspPal
                 _InitCursor
                 PushPtr FrecciaCur
                 ldx   #$1104               ; SetCursor: game arrow after the dialog
                 jsl   $E10000
                 jsr   AvviaSuono
                 jsr   LoadIndex
                 bcc   :indexok
                 jsr   IdxMsg
                 jmp   DiskError
:indexok         jsr   LoadSfx
                 jsr   LoadMus
                 jsr   ResetVM

* At power-on the lights are on: variable 12 starts at zero, which means
* pitch dark, and without this the title screen came up black.
                 lda   #11
                 sta   Vars+VO_LIGHTS
                 sta   BuioStato

* until a script says otherwise the panel shows everything: sentence
* line, inventory and verbs
                 lda   #$00E0
                 sta   UserIface

                 jsr   OcAlloca             ; the object pictures (8K), before
                 jsr   CCAlloca             ; last: what is left, if anything
                 jsr   ObjAlloca
                 lda   #1                   ; the boot script
                 jsr   StartScript

*=======================================================================
MainLoop         jsr   Orologio
                 jsr   SuonoTick
                 jsr   MsgTick
                 jsr   TickMusFinta
                 stz   FrameDue             ; will this pass be a game frame?
                 lda   TickAcc              ; (the same test as below, with
                 clc                        ; the step of the last frame)
                 adc   Elapsed
                 cmp   PassoT
                 bcc   :nondue
                 inc   FrameDue
:nondue          jsr   RunScripts
                 jsr   CheckSentence
* A game frame is not a loop iteration. Between one frame and the next,
* V2 waits the number of ticks the game keeps in variable 25
* (VAR_TIMER_NEXT): usually four, that is fifteen frames per second.
* Without that wait, on an idle machine the character took a step every
* sixtieth of a second and ran.
                 lda   Vars+VO_TIMERNEXT
                 bne   :hadetto
                 lda   #4                   ; the game has not said yet
:hadetto         cmp   #16
                 bcc   :nontroppo
                 lda   #15
:nontroppo       sta   PassoT
                 lda   TickAcc
                 clc
                 adc   Elapsed
                 sta   TickAcc
                 cmp   PassoT
                 bcc   :nocam
                 sec
                 sbc   PassoT               ; the remainder is kept for next,
                 cmp   PassoT               ; but long delays are not made up
                 bcc   :avanzook            ; long
* A frame that took longer than the game's step leaves the next one due at
* once, as the original and ScummVM count the wait from the start of the
* last frame. This used to start the wait over from zero, so at 2.8 MHz a
* 5.5-tick frame was followed by 4 ticks of idling: 6 frames a second in
* the kitchen with Edna, where the game asks for 15. Only one frame is
* ever owed, so a long pause is still not made up in a burst.
                 lda   PassoT
:avanzook        sta   TickAcc
                 lda   #1                   ; a game frame: look under the
                 sta   FraseOra             ; pointer again this pass
                 jsr   MoveCamera
                 jsr   AnimActors
                 jsr   ActorSounds
                 jsr   MoveActors
* Animation advances on the game clock - four ticks, fifteen frames a
* second - but repairing the picture does not. An object animating under
* a character rubs out a piece of him on any pass, and the window goes to
* the screen on every pass too, so waiting for the next game frame to put
* him back is a piece of character missing on screen in between: the
* aliens' necks under their heads, the baker flashing at his window.
* RidisegnaAttori does nothing at all unless something is dirty, so
* asking it every pass costs nothing when nothing broke.
:nocam           jsr   TorciaMuovi          ; the beam follows the pointer
                 jsr   RidisegnaAttori

* The F key: compose the whole room every frame, the way every object
* state change used to. This has to be looked at here, on the way
* through - inside the lights test below it is jumped over whenever the
* lights have not changed, which is almost always.
                 lda   SempreCompone
                 beq   :nofull
                 sta   DaComporre
:nofull          anop

* Safety net: if the scroll has changed since the last time the whole
* window was blitted, redraw everything anyway. A small rectangle would
* not do, and the screen would keep looking at the old position.
* If the lights changed, the room held in memory is no longer right:
* either it was black and is now visible, or the other way round.
                 lda   RoomH
                 beq   :luceok
                 lda   Vars+VO_LIGHTS
                 and   #6
                 cmp   BuioStato
                 beq   :luceok
                 lda   BuioStato            ; it was lit: darkening is only a
                 bne   :bastacomporre       ; matter of composing again
                 jsr   AltezzaByte          ; it was dark: zpPix was blacked,
                 sta   CopyLen              ; zpBg still has the room
                 jsr   CopiaBgPix
:bastacomporre   lda   #1
                 sta   DaComporre           ; objects go back on top
:luceok          lda   DaComporre
                 beq   :compostook
                 jsr   ComponiStanza
                 lda   #1
                 sta   Redraw
:compostook      anop

                 lda   ScrollX
                 cmp   ScrollDis
                 beq   :scrollok
                 lda   #1
                 sta   Redraw
:scrollok        lda   Redraw
                 beq   :nodraw
                 cmp   #2
                 beq   :pezzo
                 stz   Redraw
                 jsr   DrawRoom
                 bra   :nodraw
:pezzo           stz   Redraw
                 jsr   BlitRett
:nodraw          lda   IsZak                ; Zak D-debug: refresh every
                 beq   :nodbgz              ; frame so elev/xy stay live
                 lda   DbgOn                ; in cutscenes (no PanDirty)
                 beq   :nodbgz
                 jsr   DrawDbg
:nodbgz          jsr   GuardaVerbo
                 jsr   AggiornaMouseVirt
* What is under the pointer: once a game frame, as the original asks it,
* or at once when the pointer moves. Asked on every pass of the loop it was
* 6% of the time while two characters walked (ObjectAt, 42 times a second
* for 6 frames).
                 lda   FraseOra
                 bne   :frase
                 lda   PtoX
                 cmp   PtoXPrima
                 bne   :frase
                 lda   PtoY
                 cmp   PtoYPrima
                 beq   :nofrase
:frase           stz   FraseOra
                 lda   PtoX
                 sta   PtoXPrima
                 lda   PtoY
                 sta   PtoYPrima
                 jsr   FraseSottoPuntatore
:nofrase         anop
* Hover is not a panel rebuild: only the verb that goes dark and the one
* that lights up are rewritten. verbOps still sets VerbsDirty for a
* full redraw (new names, on/off).
                 lda   VerbsDirty
                 bne   :tutti
                 lda   VerbHover
                 cmp   VerbHoverLast
                 beq   :noverb
                 jsr   DipingiCambioVerbo
                 bra   :noverb
:tutti           stz   VerbsDirty
                 jsr   DrawVerbs
                 lda   VerbHover
                 sta   VerbHoverLast

* the sentence being built: if one of its four parts changed it is
* rewritten, without touching the rest of the panel
:noverb          lda   SentHot
                 cmp   SentHotLast
                 beq   :fraseok
                 sta   SentHotLast
                 lda   #1
                 sta   PanDirty
:fraseok         lda   InvHot
                 cmp   InvHotLast
                 beq   :invok
                 sta   InvHotLast
                 lda   #1
                 sta   InvDirty
:invok           lda   Vars+VO_SENTVERB
                 clc
                 adc   Vars+VO_SENTOBJ1
                 clc
                 adc   Vars+VO_SENTOBJ2
                 clc
                 adc   Vars+VO_SENTPREP
                 cmp   SentLast
                 beq   :stessafrase
                 sta   SentLast
                 lda   #1
                 sta   PanDirty
:stessafrase     lda   PanDirty
                 beq   :nopan
                 stz   PanDirty
                 jsr   CiSonoVerbi
                 bcs   :nopan
                 jsr   DrawFrase
                 jsr   DrawInv
                 lda   DbgOn                ; the debug numbers change
                 ora   BadOp                ; constantly
                 beq   :nopan
                 jsr   DrawDbg
:nopan           jsr   AggiornaCredit
                 lda   InvDirty
                 beq   :noinv
                 stz   InvDirty
                 jsr   CiSonoVerbi
                 bcs   :noinv
                 jsr   DrawInv
* In the dark, blitting in pieces does not work: the black is laid down
* by the full redraw, one row at a time.
:noinv           lda   Vars+VO_LIGHTS
                 and   #2
                 bne   :c_eluce
                 lda   Vars+VO_LIGHTS
                 and   #4
                 beq   :c_eluce
                 lda   #1                   ; the cone moves with whoever
                 sta   Redraw               ; carries it: redraw everything
:c_eluce         jsr   SayState

                 PushWord #0
                 PushWord #$FFFF
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 bne   :c_eevento
                 brl   :vivi
:c_eevento       lda   EvtWhat
                 cmp   #1                   ; button pressed
                 bne   :nonclic
                 jsr   DoClick
                 brl   :vivi
:nonclic         cmp   #3
                 beq   :tasto
                 cmp   #5
                 beq   :tasto
                 brl   :vivi
:tasto           lda   EvtMessage
                 and   #$00FF
                 sta   TastoQ
                 cmp   #$1B
                 beq   :esc
                 cmp   #'q'
                 beq   :chiedi
                 cmp   #'Q'
                 beq   :chiedi
                 cmp   #' '
                 beq   :pausa
                 lda   EvtModifiers
                 and   #$0100
                 beq   :no8
                 lda   TastoQ
                 cmp   #'8'
                 beq   :riparti
                 jsr   TastoAudio
                 bcc   :no8
                 brl   :vivi
:no8             lda   TastoQ
* service keys: to wander between rooms while the game cannot take us
* there by itself yet
                 cmp   #$2E                 ; full stop: next room
                 bne   :nosu
                 brl   :stanzaSu
:nosu            anop
                 cmp   #$2C                 ; comma: previous room
                 bne   :nogiu
                 brl   :stanzaGiu
:nogiu           anop
                 cmp   #$3B                 ; semicolon: ten rooms forward
                 bne   :nodieci
                 brl   :stanzaDieci
:nodieci         anop
                 cmp   #'d'                 ; D turns debug on and off
                 beq   :debug
                 cmp   #'D'
                 beq   :debug
                 cmp   #'f'                 ; F: compose the whole room every
                 beq   :full                ; frame, the way a state change
                 cmp   #'F'                 ; used to. Slow on purpose: it is
                 beq   :full                ; there to tell a drawing bug from
                 cmp   #'u'                 ; U: draw the costumes the old way,
                 beq   :uno                 ; a pixel at a time, to tell a
                 cmp   #'U'                 ; fault in the new one from a
                 beq   :uno                 ; fault that was already there
                 jsr   TastoGioco
                 brl   :vivi
:esc             jsr   TastoEsc
                 brl   :vivi
:chiedi          jsr   ChiediUscita
                 brl   :vivi
:pausa           jsr   PausaGioco
                 brl   :vivi
:riparti         jsr   ChiediRestart
                 brl   :vivi
:debug           lda   DbgOn
                 eor   #1
                 sta   DbgOn
                 jsr   DrawDbg
                 brl   :vivi
:uno             lda   PaintUno
                 eor   #1
                 sta   PaintUno
                 lda   #1
                 sta   DaComporre
                 brl   :vivi
* a missing-redraw one. If something appears only with F held on, the
* piece-by-piece path is not covering it.
:full            lda   SempreCompone
                 eor   #1
                 sta   SempreCompone
                 lda   #1
                 sta   DaComporre
                 brl   :vivi
:stanzaDieci     lda   CurRoom
                 clc
                 adc   #10
                 cmp   #54
                 bcc   :vai
                 lda   #1
                 bra   :vai
:stanzaSu        lda   CurRoom
                 inc   a
                 cmp   #54
                 bcc   :vai
                 lda   #1
                 bra   :vai
:stanzaGiu       lda   CurRoom
                 dec   a
                 bne   :vai
                 lda   #53
:vai             jsr   ChangeRoom
                 brl   :vivi

* Even when no script is alive any more we do not quit: whatever is on
* screen stays, so it can be looked at. Q asks; ESC skips a cutscene if
* the script left an override, otherwise it asks too.
:vivi            brl   MainLoop

*=======================================================================
* TastoEsc - ESC: skip the override if there is one, else maybe quit
*=======================================================================
* Auto-repeat (event 5) must not skip and must not quit: the office
* override to the dream is followed at once by another to gameplay,
* and a held ESC jumped both, then asked to leave on a black room-0
* once endCutscene had already cleared CutLiv.
* While the panel is hidden, room 0 is up, a cutscene is live, or
* boot script 1 / Zak's post-intro 108 is still running, ESC only
* skips. Nested skip stays: office -> dream, then -> gameplay.
TastoEsc         lda   IsZak
                 bne   :zak
                 jsr   SaltaScena
                 bcc   :chiedi
                 rts
:zak             lda   #$001B
                 sta   Vars+VO_KEY
                 jsr   TaciMsg              ; no StartAnim: mouth stop hung ESC
                 lda   EvtWhat
                 cmp   #5
                 beq   :fine
                 lda   IsZak
                 beq   :ovr
                 lda   #127                 ; office dialogue is live
                 jsr   GiraScript
                 beq   :ovr
                 jmp   SaltaUfficio
:ovr             jsr   SaltaScena
                 bcs   :fine
                 lda   UserIface
                 beq   :fine
                 lda   CurRoom
                 beq   :fine
                 lda   CutLiv
                 bne   :fine
                 lda   #1
                 jsr   GiraScript
                 bne   :fine
                 lda   IsZak
                 beq   :chiedi
                 lda   #108
                 jsr   GiraScript
                 bne   :fine
:chiedi          jmp   ChiediUscita
:fine            rts

* Office ESC: do not trust OvrSlot. Script 1's override at $0074 is
* goto $0082; we land there, kill 127, and run it now so the dream
* path starts before the next auto-key.
SaltaUfficio     ldx   #0
:cerca           lda   SlotStat,x
                 beq   :avanti
                 lda   SlotWhere,x
                 bne   :avanti
                 lda   SlotNum,x
                 cmp   #1
                 beq   :ok
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :cerca
                 rts
:ok              lda   #ZAKS1SOGNO
                 sta   SlotPC,x
                 stz   SlotDelLo,x
                 stz   SlotDelHi,x
                 lda   #1
                 sta   Vars+VO_OVERRIDE
                 stz   OvrPC
                 phx
                 lda   #127
                 jsr   FermaScript
                 ldx   #0
:kdel            stz   SlotDelLo,x
                 stz   SlotDelHi,x
                 inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :kdel
                 ldx   #0
:kcam            stz   ActMoving,x
                 inx
                 inx
                 cpx   #NACT*2
                 bcc   :kcam
                 plx
                 txa
                 lsr   a
                 jsr   ExecSlot
                 jsr   DrawMsg
* Script 1 at $0082: loadRoom(0), then the three keep-prints with
* delay(120/180), then loadRoom(58). Leaving this loop on CurRoom<>0
* dropped us back into MainLoop with Redraw wiping the line and the
* delay often still sitting in SlotDelHi. Stay until the dream room
* or script 1 is done, and tick that slot here (Zak office skip only).
:attendi         rep   #$30
                 mx    %00
                 lda   CurRoom
                 beq   :gap
                 cmp   #58
                 beq   :fatto
                 cmp   #51
                 beq   :fatto
                 cmp   #49
                 beq   :fatto
                 cmp   #55
                 beq   :fatto
:gap             lda   #1
                 jsr   GiraScript
                 beq   :fatto
                 jsr   Orologio
                 rep   #$30
                 mx    %00
                 lda   #1
                 sta   Elapsed
                 jsr   MsgTick
                 jsr   PompaSogno
                 lda   MsgNew
                 beq   :attendi
                 stz   MsgNew
                 jsr   DrawMsg
                 bra   :attendi
:fatto           rts

* Decrement script 1's delay and run it when it hits 0, same pass.
* SlotDelHi is forced 0: a leftover $FF from the 24-bit invert made
* delay(120) last forever and froze on "Later that night".
PompaSogno       ldx   #0
:lp              lda   SlotStat,x
                 beq   :av
                 lda   SlotWhere,x
                 bne   :av
                 lda   SlotNum,x
                 cmp   #1
                 beq   :ok
:av              inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts
:ok              stz   SlotDelHi,x
                 lda   SlotDelLo,x
                 beq   :run
                 sec
                 sbc   Elapsed
                 bcs   :resta
                 lda   #0
:resta           sta   SlotDelLo,x
                 bne   :fine
:run             phx
                 txa
                 lsr   a
                 jsr   ExecSlot
                 plx
:fine            rts

*=======================================================================
* SaltaScena - ESC during a cutscene: jump to the override, carry set
*=======================================================================
SaltaScena       lda   OvrPC
                 beq   :no
                 ldx   OvrSlot
                 sta   SlotPC,x
                 lda   IsZak
                 bne   :zak
                 stz   OvrPC
                 sec
                 rts
:zak             lda   #1
                 sta   Vars+VO_OVERRIDE
                 stz   OvrPC
                 jsr   SpegniMsg            ; the line on screen is over
* Only the script of the scene goes on at once, as ScummVM's abortCutscene
* does. This used to clear every delay and stop every walk, all through
* the game: skipping the aliens' secret room ran out Annie's half hour,
* the aliens' minute and the five the policeman spends at the fire. The
* intro (boot script 1, then 108) still needs that.
                 ldx   OvrSlot
                 stz   SlotDelLo,x
                 stz   SlotDelHi,x
                 stz   SlotFrz,x
                 lda   #1
                 jsr   GiraScript
                 bne   :tutti
                 lda   #108
                 jsr   GiraScript
                 bne   :tutti
                 sec
                 rts
:tutti           ldx   #0                   ; every delay, not only ours:
:kdel            stz   SlotDelLo,x          ; a leftover wait would freeze
                 stz   SlotDelHi,x          ; the skip on the office frame
                 inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :kdel
                 ldx   #0                   ; leftover walks must not
:kcam            stz   ActMoving,x          ; waitForActor after the skip
                 inx
                 inx
                 cpx   #NACT*2
                 bcc   :kcam
                 sec
                 rts
:no              clc
                 rts

*=======================================================================
* ChiediUscita - not in the scripts: Y quits, N or ESC stay
*=======================================================================
ChiediUscita     _HideCursor
                 lda   #ROOMOFF
                 sta   FillStart
                 lda   #PANOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 lda   #15
                 jsr   SetTextColor
                 lda   #ROOMTOP+52
                 sta   TxtY
                 lda   #MsgQuit1
                 sta   zpStr
                 lda   #^MsgQuit1
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 lda   #ROOMTOP+68
                 sta   TxtY
                 lda   #MsgQuit2
                 sta   zpStr
                 lda   #^MsgQuit2
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 _ShowCursor
:attendi         PushWord #0
                 PushWord #$FFFF
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 beq   :attendi
                 lda   EvtWhat
                 cmp   #1
                 beq   :no
                 cmp   #3
                 beq   :tasto
                 cmp   #5
                 bne   :attendi
:tasto           lda   EvtMessage
                 and   #$00FF
                 cmp   #'y'
                 beq   :si
                 cmp   #'Y'
                 beq   :si
                 cmp   #'q'
                 beq   :si
                 cmp   #'Q'
                 beq   :si
                 cmp   #'n'
                 beq   :no
                 cmp   #'N'
                 beq   :no
                 cmp   #$1B
                 bne   :attendi
:no              lda   RoomH
                 beq   :niente
                 jsr   DrawRoom
:niente          jsr   DrawMsg
                 rts
:si              jmp   Shutdown

*=======================================================================
* PausaGioco - SPACE, as in the DOS interpreter. The picture stays.
*=======================================================================
PausaGioco       _HideCursor
                 stz   FillStart
                 lda   #ROOMOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 lda   #15
                 jsr   SetTextColor
                 lda   #MSGTOP
                 sta   TxtY
                 lda   #MsgPausa
                 sta   zpStr
                 lda   #^MsgPausa
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 _ShowCursor
:attendi         PushWord #0
                 PushWord #$FFFF
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 beq   :attendi
                 lda   EvtWhat
                 cmp   #3
                 bne   :attendi
                 lda   EvtMessage
                 and   #$00FF
                 cmp   #' '
                 beq   :via
                 cmp   #$1B
                 bne   :attendi
:via             jsr   DrawMsg
                 rts

*=======================================================================
* ChiediRestart - Apple-8, the IIGS stand-in for F8
*=======================================================================
ChiediRestart    _HideCursor
                 lda   #ROOMOFF
                 sta   FillStart
                 lda   #PANOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 lda   #15
                 jsr   SetTextColor
                 lda   #ROOMTOP+52
                 sta   TxtY
                 lda   #MsgRest1
                 sta   zpStr
                 lda   #^MsgRest1
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 lda   #ROOMTOP+68
                 sta   TxtY
                 lda   #MsgQuit2
                 sta   zpStr
                 lda   #^MsgQuit2
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 _ShowCursor
:attendi         PushWord #0
                 PushWord #$FFFF
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 beq   :attendi
                 lda   EvtWhat
                 cmp   #1
                 beq   :no
                 cmp   #3
                 beq   :tasto
                 cmp   #5
                 bne   :attendi
:tasto           lda   EvtMessage
                 and   #$00FF
                 cmp   #'y'
                 beq   :si
                 cmp   #'Y'
                 beq   :si
                 cmp   #'n'
                 beq   :no
                 cmp   #'N'
                 beq   :no
                 cmp   #$1B
                 bne   :attendi
:no              jsr   DrawRoom
                 jsr   DrawMsg
                 clc
                 rts
:si              jsr   RiavviaGioco
                 sec
                 rts

*=======================================================================
* RiavviaGioco - same start as after LoadIndex
*=======================================================================
RiavviaGioco     jsr   StopMus
                 jsr   StopSfx
                 jsr   SpegniMsg
                 jsr   ResetVM
                 lda   #11
                 sta   Vars+VO_LIGHTS
                 sta   BuioStato
                 lda   #$00E0
                 sta   UserIface
                 lda   #1
                 sta   VerbsDirty
                 sta   PanDirty
                 jsr   ClearScreen
                 jsr   SetPalette
                 lda   #1
                 jmp   StartScript

*=======================================================================
* TastoGioco - the keys the game expects. A = the character.
*=======================================================================
* The DOS version uses the function keys: F1, F2 and F3 to switch
* between kids, F5 for the disk, F6 music on/off, F8 to restart. The
* IIGS has no such keys, so they come in through the Apple key:
* Apple-1, 2, 3, 5. Apple-6/7/9 and Apple--/= are audio (main loop).
* Apple-8 is caught in the main loop, not here: restart is not a game key.
* Return is 13, which in V2 means "run the sentence that is written
* there": it is the game's own way of confirming without clicking the
* object twice.
TastoGioco       sta   TastoQ
                 cmp   #$0D
                 bne   :conmela
                 lda   #13
                 bra   :manda
:conmela         lda   EvtModifiers
                 and   #$0100               ; the Apple key
                 beq   :niente
                 lda   TastoQ
                 cmp   #'1'
                 bcc   :niente
                 cmp   #'4'
                 bcc   :ragazzo             ; 1, 2, 3
                 cmp   #'5'
                 bne   :niente
                 lda   IsZak
                 beq   :disco
                 lda   CutLiv
                 bne   :disco               ; inside a cutscene: leave it alone
                 lda   Vars+VO_CURSOR
                 cmp   #2
                 bcc   :disco
                 cmp   #4
                 bcs   :disco
                 lda   #1                   ; scripts such as the devotee's leave 2 behind
                 sta   Vars+VO_CURSOR       ; and script 4 only opens the disk on 1
:disco           lda   #5                   ; the disk
                 bra   :manda
:ragazzo         sec
                 sbc   #'0'
:manda           sta   Vars+VO_KEY
                 lda   #4                   ; pressed a key
                 sta   Vars+VO_CLICKAREA
                 lda   #SCR_VERB
                 jsr   StartScript
:niente          rts

* Apple-6 = F6 music on/off. Apple-7/9 music volume. Apple--/= SFX volume.
* Carry set if the key was ours (do not send it to the scripts).
* Each key answers with a short centred text on the sentence line.
TastoAudio       lda   EvtModifiers
                 and   #$0100
                 beq   :no
                 lda   TastoQ
                 cmp   #'6'
                 beq   :tog
                 cmp   #'7'
                 beq   :mdn
                 cmp   #'9'
                 beq   :mup
                 cmp   #'-'
                 beq   :sdn
                 cmp   #'='
                 beq   :sup
:no              clc
                 rts
:tog             lda   EvtWhat
                 cmp   #3
                 bne   :ok
                 lda   MusMute
                 eor   #1
                 sta   MusMute
                 jsr   MusApplyVol
                 lda   #AudMOn
                 ldx   MusMute
                 beq   :tsay
                 lda   #AudMOff
:tsay            jsr   AudShow
:ok              sec
                 rts
:mdn             lda   MusLvl
                 beq   :mdn2
                 dec   a
                 sta   MusLvl
:mdn2            stz   MusMute
                 jsr   MusApplyVol
                 lda   #AudMDn
                 jsr   AudShow
                 sec
                 rts
:mup             lda   MusLvl
                 cmp   #8
                 bcs   :mup2
                 inc   a
                 sta   MusLvl
:mup2            stz   MusMute
                 jsr   MusApplyVol
                 lda   #AudMUp
                 jsr   AudShow
                 sec
                 rts
:sdn             lda   SfxLvl
                 beq   :sdn2
                 dec   a
                 sta   SfxLvl
:sdn2            lda   #AudSDn
                 jsr   AudShow
                 sec
                 rts
:sup             lda   SfxLvl
                 cmp   #8
                 bcs   :sup2
                 inc   a
                 sta   SfxLvl
:sup2            lda   #AudSUp
                 jsr   AudShow
                 sec
                 rts

* AudShow - A = address of a zero-ended string: it takes the place of the
* sentence line for about a second and a half.
AudShow          sta   AudPtr
                 lda   #90
                 sta   AudTimer
                 jmp   DrawFrase

* AudTick - run once per pass; when the text expires the sentence returns.
AudTick          lda   AudTimer
                 beq   :fine
                 sec
                 sbc   Elapsed
                 bpl   :ancora
                 lda   #0
:ancora          sta   AudTimer
                 bne   :fine
                 jmp   DrawFrase
:fine            rts

* AudDraw - the centred text, called by DrawFraseReal while it lasts.
AudDraw          lda   #COLSENTHI
                 jsr   SetTextColor
                 lda   AudPtr
                 sta   zpStr
                 lda   #^AudMOn
                 sta   zpStr+2
                 ldy   #0
:len             lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
                 iny
                 bra   :len
:fine            sty   TmpW
                 lda   #40
                 sec
                 sbc   TmpW
                 bcs   :pos
                 lda   #0
:pos             lsr   a
                 sta   TxtX
                 lda   #40
                 sta   TxtMax
                 lda   #SENTTOP
                 sta   TxtY
                 inc   TxtBold
                 jsr   DrawStrFino
                 stz   TxtBold
                 lda   #15
                 jmp   SetTextColor

AudMOn           asc   'Music on'
                 hex   00
AudMOff          asc   'Music off'
                 hex   00
AudMUp           asc   'Music volume up'
                 hex   00
AudMDn           asc   'Music volume down'
                 hex   00
AudSUp           asc   'Sound volume up'
                 hex   00
AudSDn           asc   'Sound volume down'
                 hex   00
AudPtr           ds    2
TxtBold          ds    2
AudTimer         ds    2

*=======================================================================
* DoClick - the player pressed: set up what the game expects to find
*           and start its command script
*=======================================================================
DoClick          lda   EvtWhere             ; in IIGS points the vertical
                 sta   MouseY               ; the vertical comes first
                 lda   EvtWhere+2
                 sta   MouseX
                 lda   MouseY               ; if they were swapped we would
                 cmp   #200                 ; notice: the screen is
                 bcc   :ok                  ; 200 tall and 320 wide
                 lda   MouseX
                 cmp   #200
                 bcs   :ok
                 lda   MouseY
                 ldx   MouseX
                 stx   MouseY
                 sta   MouseX
:ok              lda   MouseX
                 cmp   #SCRPIX
                 bcs   :fuori
                 lda   MouseY
                 cmp   #200
                 bcc   :dentro
:fuori           rts
:dentro          anop

* The scripts count x in steps of eight and y in steps of two. Given
* pixels, walkActorTo got a target eight times too far away and the
* character shot off sideways.
                 lda   MouseX
                 clc
                 adc   ScrollX
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   Vars+VO_MOUSEX
                 lda   MouseY               ; the room starts below the
                 sec                        ; speech line
                 sbc   #ROOMTOP
                 bpl   :sottoiltesto
                 lda   #0
:sottoiltesto    lsr   a
                 sta   Vars+VO_MOUSEY

                 lda   MouseY
                 cmp   #ROOMTOP
                 bcc   :fine                ; the speech line does not answer
                 cmp   #PANTOP
                 bcs   :pannello
                 lda   #2                   ; clicked in the scene
                 sta   Vars+VO_CLICKAREA
                 bra   :avvia

* The panel has three parts: the sentence line, the verb buttons, and
* the inventory boxes.
:pannello        lda   MouseY
                 cmp   #VERBTOP
                 bcc   :frase
                 cmp   #INVTOP
                 bcs   :inventario

                 jsr   VerboSotto
                 bcs   :fine
                 lda   VerbId,x
                 sta   Vars+VO_CLICKVERB
                 lda   #1                   ; clicked a verb
                 sta   Vars+VO_CLICKAREA
                 bra   :avvia

:frase           lda   #5                   ; the sentence line
                 sta   Vars+VO_CLICKAREA
                 bra   :avvia

:inventario      lda   MouseY
                 cmp   #DBGTOP
                 bcs   :fine
                 lda   MouseX               ; the strip between the two
                 cmp   #144                 ; columns holds the arrows
                 bcc   :nonfreccia
                 cmp   #176
                 bcs   :nonfreccia
                 jsr   ScorriInv
                 bra   :fine
:nonfreccia      jsr   OggettoSotto
                 bcs   :fine
                 sta   Vars+VO_CLICKOBJ
                 lda   #3                   ; clicked the inventory
                 sta   Vars+VO_CLICKAREA
:avvia           lda   #SCR_VERB
                 jsr   StartScript
:fine            rts

*=======================================================================
* OggettoSotto - which inventory object is under the pointer
*=======================================================================
* The four boxes sit in two rows and two columns, in the order
* DrawInvReal writes them. Carry set if there is nothing there.
OggettoSotto     lda   MouseY
                 cmp   #INVROW2
                 bcc   :primariga
                 lda   #2
                 bra   :rigaok
:primariga       lda   #0
:rigaok          sta   InvQuale
                 lda   MouseX
                 cmp   #144
                 bcc   :colonnaok           ; to the left
                 cmp   #176
                 bcc   :niente              ; the arrows are in between
                 inc   InvQuale
:colonnaok       lda   InvQuale             ; the boxes show the four from
                 clc                        ; InvOff on
                 adc   InvOff
                 sta   InvQuale
                 stz   InvVisti
                 stz   InvIdx
:lp              ldx   InvIdx
                 lda   InvObj,x
                 beq   :prossimo
                 jsr   MioOggetto
                 bcs   :prossimo
                 lda   InvVisti
                 cmp   InvQuale
                 bne   :contato
                 ldx   InvIdx
                 lda   InvObj,x
                 clc
                 rts
:contato         inc   InvVisti
:prossimo        lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :lp
:niente          sec
                 rts

*=======================================================================
* GetBlock - a memory block. On the stack: length (long), attributes
*            (word). Returns the address in BlockLo/BlockHi, carry if not.
*=======================================================================
GetBlock         pla                        ; return address
                 sta   RetAddr
                 pla
                 sta   Attr
                 pla
                 sta   Size
                 pla
                 sta   Size+2

                 PushLong #0
                 PushLong Size
                 PushWord MyID
                 PushWord Attr
                 PushLong #0
                 _NewHandle
                 PullLong TmpHandle
                 bcs   :male
                 lda   TmpHandle
                 ora   TmpHandle+2
                 beq   :male

                 lda   TmpHandle
                 sta   $F0
                 lda   TmpHandle+2
                 sta   $F2
                 lda   [$F0]
                 sta   BlockLo
                 ldy   #2
                 lda   [$F0],y
                 sta   BlockHi
                 clc
                 bra   :fine
:male            sec
:fine            lda   RetAddr
                 pha
                 rts

*=======================================================================
* LoadIndex - reads 00.LFL and builds the resource tables from it
*=======================================================================
LoadIndex        stz   FileNo
                 jsr   LoadWhole
                 bcc   :caricato
:kaputt          sec
                 rts

:caricato        ldy   #0
                 lda   [zpRaw],y
                 cmp   #MAGICV2
                 beq   :v2
                 cmp   #MAGICV1
                 bne   :kaputt
                 lda   #1
                 sta   IdxV1
                 bra   :kaputt

* how many objects, and their initial state (owner low, state high)
:v2              ldy   #2
                 lda   [zpRaw],y
                 sta   NumObj
                 stz   IsZak
                 lda   NumObj
                 cmp   #MAXOBJ+1
                 bcs   :kaputt

                 ldy   #4
                 ldx   #0
                 lda   #0
:azzera          sta   ObjFlag,x
                 phy
                 txy
                 sta   [zpOI],y
                 ply
                 inx
                 inx
                 cpx   #MAXOBJ
                 bcc   :azzera
                 ldx   #0
                 sep   #$20
                 mx    %10
:obj             lda   [zpRaw],y
                 sta   ObjFlag,x
                 phy
                 txy
                 sta   [zpOI],y
                 ply
                 iny
                 inx
                 cpx   NumObj
                 bcc   :obj
                 rep   #$20
                 mx    %00
                 sty   IdxPos

* the four tables: rooms, costumes, scripts, sounds
                 lda   #0                   ; rooms are not kept: they are
                 jsr   SkipTable            ; separate files
                 lda   #MAXCOS
                 sta   TabMax
                 lda   #CosRoom
                 sta   TabRoom
                 lda   #CosOffs
                 sta   TabOffs
                 jsr   ReadTable
                 bcs   :male
                 sta   NumCos

                 lda   #MAXSCR
                 sta   TabMax
                 lda   #ScrRoom
                 sta   TabRoom
                 lda   #ScrOffs
                 sta   TabOffs
                 jsr   ReadTable
                 bcs   :male
                 sta   NumScr
* Both enhanced V2 games have 780 objects. Zak has 155 global scripts,
* Maniac 179: that is the split. Palette, title credit, dream mask
* and the other Zak-only bits all look at IsZak after this.
                 stz   IsZak
                 lda   #SCR_VERBI_MM        ; default Maniac panel rebuild
                 sta   ScrVerbi
                 lda   NumScr
                 cmp   #ZAKSCR
                 bne   :nozak
                 inc   IsZak
                 lda   #SCR_VERBI_ZAK
                 sta   ScrVerbi
:nozak           jsr   PalettaAttori

                 lda   #MAXSND
                 sta   TabMax
                 lda   #SndRoom
                 sta   TabRoom
                 lda   #SndOffs
                 sta   TabOffs
                 jsr   ReadTable
                 bcs   :male
                 sta   NumSnd
                 clc
                 rts
:male            sec
                 rts

*=======================================================================
* SkipTable - skip a table (a count byte, then n bytes and n words)
*=======================================================================
SkipTable        ldy   IdxPos
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   TabN
                 iny
                 tya
                 clc
                 adc   TabN                 ; the room bytes
                 sta   IdxPos
                 lda   TabN
                 asl   a                    ; and the offset words
                 clc
                 adc   IdxPos
                 sta   IdxPos
                 rts

*=======================================================================
* ReadTable - a resource table into TabRoom/TabOffs. A = how many.
*=======================================================================
ReadTable        ldy   IdxPos
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   TabN
                 cmp   TabMax
                 bcc   :cape
                 sec
                 rts
:cape            iny
                 sty   IdxPos

                 lda   TabRoom
                 sta   zpStr
                 lda   #^ObjFlag
                 sta   zpStr+2
                 ldx   #0
                 sep   #$20
                 mx    %10
:stanze          lda   [zpRaw],y
                 sta   [zpStr]
                 inc   zpStr
                 bne   :nohi
                 inc   zpStr+1
:nohi            iny
                 inx
                 cpx   TabN
                 bcc   :stanze
                 rep   #$20
                 mx    %00

                 lda   TabOffs
                 sta   zpStr
                 ldx   #0
:offset          lda   [zpRaw],y
                 sta   [zpStr]
                 iny
                 iny
                 inc   zpStr
                 inc   zpStr
                 inx
                 cpx   TabN
                 bcc   :offset
                 sty   IdxPos
                 lda   TabN
                 clc
                 rts

*=======================================================================
* LoadWhole - load the whole of file FileNo into zpRaw and decipher it
*=======================================================================
LoadWhole        jsr   OpenLFL
                 bcs   :male
                 lda   zpRaw
                 sta   ReadBuf
                 lda   zpRaw+2
                 sta   ReadBuf+2
                 lda   #RAWSIZE
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 lda   ReadXfer
                 sta   RawLen
                 ora   ReadXfer+2
                 beq   :male
                 lda   zpRaw
                 sta   zpStr
                 lda   zpRaw+2
                 sta   zpStr+2
                 lda   RawLen
                 jsr   Decipher
                 clc
                 rts
:male            sec
                 rts

*=======================================================================
* Decipher - the whole game sits under an xor with $FF. A = how many bytes.
*=======================================================================
Decipher         inc   a                    ; round up to whole words
                 lsr   a
                 sta   DecN
                 ldy   #0
                 and   #3
                 beq   :gruppi
                 tax                        ; leftover words, 1..3
:resto           lda   [zpStr],y
                 eor   #$FFFF
                 sta   [zpStr],y
                 iny
                 iny
                 dex
                 bne   :resto
:gruppi          lda   DecN
                 lsr   a
                 lsr   a
                 beq   :fine
                 tax
:lp              lda   [zpStr],y
                 eor   #$FFFF
                 sta   [zpStr],y
                 iny
                 iny
                 lda   [zpStr],y
                 eor   #$FFFF
                 sta   [zpStr],y
                 iny
                 iny
                 lda   [zpStr],y
                 eor   #$FFFF
                 sta   [zpStr],y
                 iny
                 iny
                 lda   [zpStr],y
                 eor   #$FFFF
                 sta   [zpStr],y
                 iny
                 iny
                 dex
                 bne   :lp
:fine            rts

*=======================================================================
* OpenLFL - open file FileNo from the folder chosen at startup.
* Tries GamePre/Lnn.LFL, then 1/GamePre/Lnn.LFL.
*=======================================================================
OpenLFL          lda   FileNo
                 ldy   #0
:dieci           cmp   #10
                 bcc   :unita
                 sec
                 sbc   #10
                 iny
                 bra   :dieci
:unita           sep   #$20
                 mx    %10
                 pha
                 lda   #'L'
                 sta   PathTail
                 tya
                 clc
                 adc   #'0'
                 sta   PathTail+1
                 pla
                 clc
                 adc   #'0'
                 sta   PathTail+2
                 lda   #'.'
                 sta   PathTail+3
                 lda   #'L'
                 sta   PathTail+4
                 lda   #'F'
                 sta   PathTail+5
                 lda   #'L'
                 sta   PathTail+6
                 stz   PathTail+7
                 rep   #$20
                 mx    %00
                 jmp   OpenTail

OpenTail         jsr   MkPaths
                 stz   PathUsata
                 lda   #PathA
                 sta   OpenPath
                 lda   #^PathA
                 sta   OpenPath+2
                 jsr   TryOpen
                 bcc   :fatto
                 lda   #1
                 sta   PathUsata
                 lda   #PathB
                 sta   OpenPath
                 lda   #^PathB
                 sta   OpenPath+2
                 jsr   TryOpen
                 bcs   :male
:fatto           lda   OpenRef
                 sta   ReadRef
                 sta   CloseRef
                 sta   MarkRef
                 clc
                 rts
:male            sec
                 rts

* GamePre + '/' + PathTail -> PathA;  '1/' + that -> PathB.
MkPaths          sep   #$20
                 mx    %10
                 ldx   #0
                 lda   GamePre
                 beq   :tail
:gpre            cpx   GamePre
                 bcs   :slash
                 lda   GamePre+2,x
                 sta   PathA+2,x
                 inx
                 bra   :gpre
:slash           lda   #'/'
                 sta   PathA+2,x
                 inx
:tail            ldy   #0
:tlp             lda   PathTail,y
                 beq   :endt
                 sta   PathA+2,x
                 inx
                 iny
                 cpy   #15
                 bcc   :tlp
:endt            stx   PathA
                 stz   PathA+1
                 txa
                 clc
                 adc   #2
                 sta   PathB
                 stz   PathB+1
                 lda   #'1'
                 sta   PathB+2
                 lda   #'/'
                 sta   PathB+3
                 ldx   #0
:copy            cpx   PathA
                 bcs   :done
                 lda   PathA+2,x
                 sta   PathB+4,x
                 inx
                 bra   :copy
:done            rep   #$20
                 mx    %00
                 rts

CopiaSuf         sep   #$20
                 mx    %10
                 ldy   #0
:lp              lda   [zpStr],y
                 sta   PathTail,y
                 beq   :fine
                 iny
                 cpy   #15
                 bcc   :lp
                 lda   #0
                 sta   PathTail,y
:fine            rep   #$20
                 mx    %00
                 rts

TryOpen          jsl   $E100A8
                 dw    OpenGS
                 adrl  OpenParm
                 rts

*=======================================================================
* ScegliGioco - Standard File on a Finder-style desktop, 640 mode.
* Start order as in Apple's samples: Window, Control, LineEdit, Dialog,
* Menu, List, Standard File (each needs the ones before it).
* The step number goes to $00/0300: after a crash, "0/300" in the
* monitor says which call it was.
* After OK, prefix 0 is the folder that holds L00.LFL.
* Return carry set if the player cancelled.
*=======================================================================
ScegliGioco      lda   SfErr
                 bne   SfKeepMM              ; LoadTools failed: said later
                 jsr   AvviaSf
                 bcs   SfKeepMM
                 lda   #20
                 jsr   SfPasso
                 _InitCursor
                 PushWord #120               ; whereX
                 PushWord #40                ; whereY
                 PushPtr SfPrompt
                 PushLong #0                 ; no filter
                 PushLong #0                 ; no type list: every file
                 PushPtr SfReply
                 _SFGetFile
                 lda   #21
                 jsr   SfPasso
                 jsr   FermaSf
                 lda   SfGood
                 beq   SfCancel
                 stz   GamePre               ; prefix 0 is the game folder
                 clc
                 rts
SfKeepMM         jsr   FermaSf
                 clc
                 rts
SfCancel         sec
                 rts

AvviaSf          stz   SfOn
                 lda   #10
                 jsr   SfPasso
                 PushLong #0
                 PushLong #$0400             ; Control, LineEdit, Menu, SF
                 PushWord MyID
                 PushWord #$C005
                 PushLong #0
                 _NewHandle
                 PullLong SfDPHandle
                 bcc   SfDPok
                 sta   SfErr
                 sec
                 rts
SfDPok           lda   SfDPHandle
                 sta   $F0
                 lda   SfDPHandle+2
                 sta   $F2
                 lda   [$F0]
                 sta   SfDPAddr

                 lda   #11
                 jsr   SfPasso
                 _QDAuxStartUp
                 lda   #12
                 jsr   SfPasso
                 PushWord MyID
                 _WindStartUp
                 PushLong #0
                 _RefreshDesktop             ; the system desktop pattern
                 lda   #13
                 jsr   SfPasso
                 PushWord MyID
                 lda   SfDPAddr
                 pha
                 _CtlStartUp
                 lda   #14
                 jsr   SfPasso
                 PushWord MyID
                 lda   SfDPAddr
                 clc
                 adc   #$0100
                 pha
                 _LEStartUp
                 lda   #15
                 jsr   SfPasso
                 PushWord MyID
                 _DialogStartUp
                 lda   #16
                 jsr   SfPasso
                 PushWord MyID
                 lda   SfDPAddr
                 clc
                 adc   #$0200
                 pha
                 _MenuStartUp
                 _DrawMenuBar                ; the empty bar, as on the desktop
                 lda   #17
                 jsr   SfPasso
                 _ListStartup
                 lda   #18
                 jsr   SfPasso
                 PushWord MyID
                 lda   SfDPAddr
                 clc
                 adc   #$0300
                 pha
                 _SFStartUp
                 lda   #1
                 sta   SfOn
                 clc
                 rts

FermaSf          lda   SfOn
                 beq   SfFermaMem
                 _SFShutDown
                 _ListShutDown
                 _MenuShutDown
                 _DialogShutDown
                 _LEShutDown
                 _CtlShutDown
                 _WindShutDown
                 _QDAuxShutDown
                 stz   SfOn
SfFermaMem       lda   SfDPHandle
                 ora   SfDPHandle+2
                 beq   SfFermaOk
                 PushLong SfDPHandle
                 _DisposeHandle
                 stz   SfDPHandle
                 stz   SfDPHandle+2
SfFermaOk        rts

* The game is 320 SHR: restart QuickDraw and the Event Manager in 320.
Avvia320         lda   #30
                 jsr   SfPasso
                 _EMShutDown
                 _QDShutDown
                 PushWord DPAddr
                 PushWord #$0000
                 PushWord #SCRPIX
                 PushWord MyID
                 _QDStartUp
                 lda   DPAddr
                 clc
                 adc   #$0300
                 pha
                 PushWord #20
                 PushWord #0
                 PushWord #SCRPIX
                 PushWord #0
                 PushWord #200
                 PushWord MyID
                 _EMStartUp
                 lda   #31
                 jsr   SfPasso
                 rts

SfPasso          sep   #$20
                 mx    %10
                 stal  $000300
                 rep   #$20
                 mx    %00
                 rts

* If the Toolbox could not be set up, say so on the game screen and wait
* for a key; the game then starts from the MM folder.
SfMostraErr      lda   SfErr
                 bne   :dire
                 rts
                 do    BENCH
:dire            rts
                 else
:dire            lda   #15
                 jsr   SetTextColor
                 stz   TxtX
                 lda   #80
                 sta   TxtY
                 lda   #MsgSfErr
                 sta   zpStr
                 lda   #^MsgSfErr
                 sta   zpStr+2
                 jsr   DrawCStr
                 lda   SfErr
                 jsr   DrawHex4
                 stz   TxtX
                 lda   #96
                 sta   TxtY
                 lda   #MsgSfTasto
                 sta   zpStr
                 lda   #^MsgSfTasto
                 sta   zpStr+2
                 jsr   DrawCStr
:lp              PushWord #0
                 PushWord #$0028             ; key down, auto-key
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 beq   :lp
                 rts
                 fin

* A as four hex digits at TxtX/TxtY.
DrawHex4         sta   HexVal
                 ldx   #4
:cifra           lda   HexVal
                 xba
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$000F
                 cmp   #10
                 bcc   :num
                 adc   #'A'-10-1
                 bra   :out
:num             adc   #'0'
:out             phx
                 jsr   DrawCharInk
                 plx
                 inc   TxtX
                 lda   HexVal
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   HexVal
                 dex
                 bne   :cifra
                 rts

* Loaded from *:System:Tools: minimum version 0 = whatever is there.
ToolList         dw    10
                 dw    4,0                   ; QuickDraw II (patch)
                 dw    6,0                   ; Event Manager (patch)
                 dw    14,0                  ; Window Manager
                 dw    15,0                  ; Menu Manager
                 dw    16,0                  ; Control Manager
                 dw    18,0                  ; QuickDraw Auxiliary
                 dw    20,0                  ; LineEdit
                 dw    21,0                  ; Dialog Manager
                 dw    23,0                  ; Standard File
                 dw    28,0                  ; List Manager

*=======================================================================
* Sound: Amiga samples via the Sound Manager free-form synth (gen 1).
* Music: Amiga 50/58 scores on DOC oscillators 28-31, waves at $8000.
* Apple-6 toggles music (F6); Apple-7/9 music volume; Apple--/= SFX volume.
*=======================================================================
AvviaSuono       stz   SndOn
                 stz   SfxOn
                 stz   PlayingId
                 stz   MusOn
                 stz   MusReady
                 stz   MusId
                 stz   MusPend
                 stz   MusMute
                 stz   CometHold
                 stz   MusLoadDuck
                 lda   #7
                 sta   MusLvl
                 lda   #8
                 sta   SfxLvl
                 lda   #$FFFF
                 sta   MusEgoLast
                 stz   SndWaitT
                 stz   SndWaitId
                 stz   SndTried
                 stz   SndPlays
                 stz   SndErr
                 stz   SfxErr
                 PushWord #8
                 PushWord #0
                 _LoadOneTool
                 bcc   :tool
                 lda   #1                   ; no TOOL.008 on this boot
                 sta   SndErr
                 rts
:tool            lda   SndDP
                 pha
                 _SoundStartUp
                 bcc   :ok
                 lda   #2                   ; SoundStartUp refused the DP
                 sta   SndErr
                 rts
* The Control Panel's volume lives in the low nibble of $E100CA and the
* system writes it to $C03C at its own interrupts; every write of ours to
* the DOC puts 15 there. So on a real IIgs each note began at 15 and fell
* to a third a beat later: the music pumped, choppy and faint (GSSquared
* does not look at that nibble). One volume while the game runs, 15; the
* player's own comes back in Shutdown.
:ok              sep   #$20
                 mx    %10
                 ldal  $E100CA
                 sta   VolSis
                 ora   #$0F
                 stal  $E100CA
                 rep   #$20
                 mx    %00
                 lda   #1
                 sta   SndOn
                 rts
VolSis           ds    2      ; the byte as it was

LoadSfx          stz   SfxOn
                 stz   zpSfx
                 stz   zpSfx+2
                 stz   SfxErr
                 lda   #$FFFF
                 sta   SfxHave
                 jsr   ApriSfxI
                 bcc   :aperto
                 lda   #3                   ; MM/SFXI not found
                 sta   SfxErr
                 rts
:aperto          anop
                 PushLong #SFXDIR
                 PushWord #$C000
                 jsr   GetBlock
                 bcc   :gotidx
                 lda   #4                   ; no RAM for the index
                 sta   SfxErr
                 bra   :chiudi
:gotidx          lda   BlockLo
                 sta   zpSfx
                 lda   BlockHi
                 sta   zpSfx+2
                 sta   ReadBuf+2
                 lda   BlockLo
                 sta   ReadBuf
                 lda   #SFXDIR
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 ldy   #0
                 lda   [zpSfx],y
                 cmp   #$5347               ; 'G','S'
                 bne   :nomagic
                 iny
                 iny
                 lda   [zpSfx],y
                 cmp   #$5846               ; 'F','X'
                 bne   :nomagic
                 PushLong #SFXALLOC
                 PushWord #$C000
                 jsr   GetBlock
                 bcc   :gotplay
                 lda   #6                   ; no RAM for a 32K bank
                 sta   SfxErr
                 rts
:gotplay         lda   BlockLo
                 clc
                 adc   #255                 ; DOC wants a 256-byte page
                 and   #$FF00
                 sta   SfxPlayLo
                 lda   BlockHi
                 sta   SfxPlayHi
                 lda   #1
                 sta   SfxOn
                 jsr   PrefetchClk          ; clock bank, before the foyer
                 rts
:nomagic         lda   #5                   ; SFXI is not GSFX
                 sta   SfxErr
                 rts
:chiudi          jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
                 rts

ApriSfxI         lda   #SufSfxI
                 sta   zpStr
                 lda   #^SufSfxI
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jmp   OpenTail

ApriSfxB         ldx   #0
:c               lda   SufSfx,x
                 and   #$00FF
                 sta   PathTail,x
                 inx
                 cpx   #3
                 bcc   :c
                 lda   SndBank
                 clc
                 adc   #'0'
                 sep   #$20
                 mx    %10
                 sta   PathTail+3
                 stz   PathTail+4
                 rep   #$20
                 mx    %00
                 jmp   OpenTail

* Load the bank that holds sound 28 so the first foyer ticks are not
* eaten by a 32K GS/OS read.
PrefetchClk      lda   SfxOn
                 beq   :no
                 lda   #28
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #8
                 tay
                 iny
                 iny                        ; pages
                 lda   [zpSfx],y
                 and   #$00FF
                 beq   :no
                 iny
                 iny                        ; vol / bank
                 lda   [zpSfx],y
                 xba
                 and   #$00FF
                 sta   SndBank
                 jsr   ApriSfxB
                 bcs   :no
                 lda   SfxPlayLo
                 sta   ReadBuf
                 lda   SfxPlayHi
                 sta   ReadBuf+2
                 lda   #SFXPLAY
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 lda   SndBank
                 sta   SfxHave
:no              rts

StopSfx          lda   SndOn
                 beq   :fine
                 PushWord #SFXSTOP          ; generator 1 only; leave the music
                 _FFStopSound
                 stz   PlayingId
:fine            rts

SuonoTick        jsr   RampTick
                 lda   SndWaitT
                 beq   :nowait
                 sec
                 sbc   Elapsed
                 beq   :fuoco
                 bcc   :fuoco
                 sta   SndWaitT
                 bra   :nowait
:fuoco           stz   SndWaitT
                 lda   SndWaitId
                 stz   SndWaitId
                 sta   SndWant
                 jsr   PlayOra              ; delayed comet / door, not through PlaySfx
:nowait          lda   PlayingId
                 beq   :sfxdone
                 lda   SndLoop
                 bne   :sfxdone
                 pha
                 PushWord #1
                 _FFSoundDoneStatus
                 pla
                 beq   :sfxdone
                 stz   PlayingId
:sfxdone         lda   MusPend
                 beq   :nopend
                 stz   MusPend
                 jsr   PlayMus
:nopend          jsr   MusTick
                 lda   ZmHB                 ; the heartbeat runs the score;
                 bne   :hb                  ; without it the main loop does
                 jsr   ZmTick
:hb              jsr   ZmKick
                 jsr   MusWatchEgo
                 rts

* GSFX index: 8-byte header then 128 records of 8:
* +0 freq, +2 pages (lo) / flags (hi), +4 vol (lo) / bank (hi),
* +6 page in the 32K bank. Samples live in MM/SFX0..n, one bank each.

PlaySfx          sta   SndWant
                 sta   Vars+VO_LASTSND
                 inc   SndTried
                 lda   SfxOn
                 bne   :s1
                 rts
:s1              lda   SndOn
                 bne   :s2
                 rts
:s2              lda   SndWant
                 bne   :s3
                 rts
:s3              cmp   #MAXSND
                 bcc   :s4
                 rts
:s4              cmp   #56                  ; one slow swoosh near the impact
                 bne   :chkd
                 lda   SndWaitId
                 cmp   #56
                 beq   :giaatt
                 lda   #300                 ; the meteor comes on screen then
                 sta   SndWaitT
                 lda   #56
                 sta   SndWaitId
:giaatt          rts
:chkd            cmp   #8
                 beq   :porta
                 cmp   #9
                 bne   :subito
:porta           lda   #1                   ; a hair after the graphic
                 sta   SndWaitT
                 lda   SndWant
                 sta   SndWaitId
                 rts
:subito          stz   SndWaitT
                 stz   SndWaitId
                 lda   SndWant
                 cmp   #57
                 bne   PlayOra
                 stz   CometHold            ; impact: stop filling with 56
PlayOra          jsr   StopSfx
                 lda   SndWant
                 asl   a
                 asl   a
                 asl   a                    ; *8
                 clc
                 adc   #8
                 tay
                 lda   [zpSfx],y            ; freq
                 sta   FFFreq
                 iny
                 iny
                 lda   [zpSfx],y            ; pages / flags
                 sta   FFPages
                 and   #$00FF
                 beq   :no
                 lda   [zpSfx],y
                 xba
                 and   #$00FF
                 sta   SndLoop
                 lda   SndWant
                 cmp   #56
                 bne   :keep
                 stz   SndLoop              ; one cycle, not an alarm
:keep            iny
                 iny
                 lda   [zpSfx],y            ; vol / bank
                 and   #$00FF
                 sta   SndVol
                 lda   [zpSfx],y
                 xba
                 and   #$00FF
                 sta   SndBank
                 iny
                 iny
                 lda   [zpSfx],y
                 and   #$00FF
                 sta   SndPage
                 lda   SndBank
                 cmp   SfxHave
                 beq   :gia
                 jsr   ApriSfxB
                 bcc   :load
:no              rts
:load            anop
                 lda   SfxPlayLo
                 sta   ReadBuf
                 lda   SfxPlayHi
                 sta   ReadBuf+2
                 lda   #SFXPLAY
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 lda   SndBank
                 sta   SfxHave
:gia             lda   SndWant
                 cmp   #54                  ; kids: first 2 pages, Start: the high note
                 bne   :lunghi
                 lda   #2
                 sta   FFPages
                 jsr   ChiStart
                 bcc   :due
                 lda   SndPage
                 clc
                 adc   #2
                 sta   SndPage
:due             lda   #2
                 bra   :corto
:lunghi          lda   SndWant
                 cmp   #56                  ; the meteor: whole, as the door
                 beq   :intero
                 cmp   #8                   ; the door that opens: a recorded
                 bne   :nonporta            ; creak, whole, from a 16K buffer
:intero
                 lda   FFPages
                 and   #$00FF
                 cmp   #65
                 bcc   :corto
                 lda   #64
                 bra   :corto
:nonporta        cmp   #57                  ; impact: the body is at the end
                 beq   :coda
                 lda   FFPages
                 and   #$00FF
                 cmp   #9
                 bcc   :corto
                 lda   #8                   ; long wave: first 2K (no IRQ)
                 bra   :corto
:coda            lda   FFPages
                 and   #$00FF
                 cmp   #9
                 bcc   :corto
                 sec
                 sbc   #8
                 clc
                 adc   SndPage
                 sta   SndPage
                 lda   #8
:corto           sta   FFPages
                 lda   SndPage
                 xba                        ; page * 256
                 clc
                 adc   SfxPlayLo
                 sta   FFWave
                 lda   SfxPlayHi
                 adc   #0
                 sta   FFWave+2
                 lda   #$0800
                 sta   FFBuf
                 lda   #$2000
                 sta   FFDoc
                 lda   SndWant
                 cmp   #56
                 beq   :grande
                 cmp   #8
                 bne   :buf
:grande          lda   #$0006               ; 16K at $4000: no refill, no IRQ
                 sta   FFBuf
                 lda   #$4000
                 sta   FFDoc
:buf             anop
                 lda   SndVol
                 ldx   SfxLvl
                 jsr   ScaleVol
                 sta   FFVol
                 stz   RampOn
                 ldx   SndWant
                 cpx   #56
                 bne   :piano
                 jsr   RampVia              ; the meteor comes closer: it grows
:piano           stz   FFNext
                 stz   FFNext+2
                 jsr   StopSfx
                 PushWord #SFXGEN
                 PushPtr FFSynth
                 _FFStartSound
                 inc   SndPlays
                 lda   SndWant
                 sta   PlayingId
                 rts

* The meteor's rumble starts faint when it comes on screen and grows to its
* full volume just before it lands (RAMPDUR frames): SetSoundVolume on its
* generator whenever the volume has moved.
RAMPDUR          =     190
RampVia          sta   RampFin              ; A = the full volume
                 lsr   a
                 lsr   a
                 sta   FFVol                ; a quarter to begin with
                 xba
                 and   #$FF00
                 sta   RampV                ; 8.8
                 lda   RampFin
                 sec
                 sbc   FFVol
                 xba
                 and   #$FF00
                 sta   ProdLo
                 stz   ProdHi
                 lda   #RAMPDUR
                 sta   DivB
                 jsr   DividiW
                 sta   RampStep
                 lda   FFVol
                 sta   RampLast
                 lda   #1
                 sta   RampOn
                 rts

RampTick         lda   RampOn
                 beq   :fine
                 lda   PlayingId
                 cmp   #56
                 bne   :basta
                 ldx   Elapsed
                 beq   :fine
                 lda   RampV
:lp              clc
                 adc   RampStep
                 bcs   :pieno
                 dex
                 bne   :lp
                 xba
                 and   #$00FF
                 cmp   RampFin
                 bcc   :metti
:pieno           lda   RampFin
                 stz   RampOn               ; full: leave it there
                 bra   :scrivi
:metti           pha
                 lda   RampV
                 ldx   Elapsed
:lp2             clc
                 adc   RampStep
                 dex
                 bne   :lp2
                 sta   RampV
                 pla
:scrivi          cmp   RampLast             ; through the Sound Manager, which
                 beq   :fine                ; keeps the generator's volume
                 sta   RampLast
                 pha
                 PushWord #1                ; generator 1 (SFXGEN)
                 _SetSoundVolume
:fine2           rts
:basta           stz   RampOn
:fine            rts

* Carry set if this click is the kid-select Start button (object 395 or 403).
ChiStart         ldx   CurSlot
                 lda   SlotNum,x
                 jsr   EStartId
                 bcs   :si
                 lda   ObjFound
                 jsr   EStartId
                 bcs   :si
                 lda   Vars+VO_ACTOBJ1
                 jsr   EStartId
:si              rts
EStartId         cmp   #395
                 beq   :yes
                 cmp   #403
                 beq   :yes
                 clc
                 rts
:yes             sec
                 rts

* ActorSounds - once per animation step. The first actor in the room whose
* animation passed a sound command starts his sound, and every counter is
* cleared (playActorSounds in the original: a walk cannot flood the queue).
SndCnt           phx
                 ldx   ActIdx
                 inc   ActSndCnt,x
                 plx
                 rts

ActorSounds      ldx   #0
:lp              lda   ActSndCnt,x
                 beq   :next
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :next
                 lda   ActSnd,x
                 pha
                 ldx   #0
:clr             stz   ActSndCnt,x
                 inx
                 inx
                 cpx   #NACT*2
                 bcc   :clr
                 pla
                 beq   :fine
                 jmp   StartSndA
:next            inx
                 inx
                 cpx   #NACT*2
                 bcc   :lp
:fine            rts

hStartSound      jsr   VOB1
StartSndA        ldx   ZmOn
                 beq   :vecchio
                 pha
                 jsr   ZmHas                ; Maniac: only the music is in
                 bcs   :sfx                 ; ZMUS, its effects stay samples
                 pla
                 jsr   ZmStart
                 stz   Esito
                 rts
:sfx             pla
:vecchio         pha
                 jsr   TryMus
                 bcc   :mus
                 pla
                 jsr   PlaySfx
                 bra   :ok
:mus             pla
:ok              stz   Esito
                 rts

* startMusic. Zak's intro waits on the music timer: with no score to play
* that timer would never move, so it counts seconds instead.
hStartMusic      jsr   VOB1
                 pha
                 ldx   ZmOn
                 beq   :vecchio
                 jsr   ZmStart
                 bcs   :vecchio             ; no such sound: the stand-in timer
                 pla
                 stz   MusFinta
                 stz   Esito
                 rts
:vecchio         lda   1,s
                 jsr   TryMus
                 bcc   :mus
                 pla
                 jsr   PlaySfx
                 lda   IsZak
                 beq   :ok
                 lda   #1
                 sta   MusFinta
                 stz   MusFintaT
                 stz   Vars+VO_MUSTIMER
                 bra   :ok
:mus             pla
                 stz   MusFinta
:ok              stz   Esito
                 rts

* One step of the stand-in music timer, once a second.
TickMusFinta     lda   MusFinta
                 beq   :fine
                 lda   MusFintaT
                 clc
                 adc   Elapsed
:ancora          cmp   #60
                 bcc   :resto
                 sec
                 sbc   #60
                 inc   Vars+VO_MUSTIMER
                 bra   :ancora
:resto           sta   MusFintaT
:fine            rts

hStopMusic       stz   MusFinta
                 jsr   StopMus
                 lda   PlayingId
                 cmp   #50
                 beq   :sfx
                 cmp   #58
                 bne   :ok
:sfx             jsr   StopSfx
:ok              stz   Esito
                 rts

hStopSound       jsr   VOB1
                 cmp   SndWaitId
                 bne   :play
                 stz   SndWaitT
                 stz   SndWaitId
:play            ldx   ZmOn
                 beq   :nozm
                 pha
                 jsr   ZmStop
                 pla
:nozm            pha
                 jsr   TryStopMus
                 pla
                 cmp   PlayingId
                 bne   :fine
                 jsr   StopSfx
:fine            stz   Esito
                 rts

hIsSound         jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 sta   MusTmp
                 ldx   ZmOn
                 beq   :vecchio
                 lda   MusTmp
                 jsr   ZmHas
                 bcs   :vecchio
                 lda   MusTmp
                 jsr   ZmIsRun
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts
:vecchio         anop
* No sample in the GSFX index: not running. Zak's intro waits on
* sound 81 (credits sting) which we do not pack; treating a stale
* PlayingId as live froze ESC-from-the-office on a dead wait.
                 lda   zpSfx
                 ora   zpSfx+2
                 beq   :nosfx
                 lda   MusTmp
                 cmp   #MAXSND
                 bcs   :nosfx
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #8
                 tay
                 iny
                 iny
                 lda   [zpSfx],y
                 and   #$00FF
                 bne   :cplay
:nosfx           lda   MusTmp
                 cmp   PlayingId
                 bne   :cmus
                 stz   PlayingId
                 bra   :cmus
:cplay           lda   MusTmp
                 ldx   DestVar
                 cmp   PlayingId
                 beq   :si
:cmus            lda   MusReady
                 beq   :zero
                 lda   MusTmp
                 cmp   MusId
                 beq   :muson
                 lda   MusTmp
                 cmp   #58
                 bne   :c50
                 ldy   #12
                 lda   [zpMusI],y
                 cmp   MusId
                 beq   :muson
                 bra   :zero
:c50             cmp   #50
                 bne   :zero
                 ldy   #10
                 lda   [zpMusI],y
                 cmp   MusId
                 bne   :zero
:muson           lda   MusOn
                 beq   :zero
:si              ldx   DestVar
                 lda   #1
                 sta   Vars,x
                 stz   Esito
                 rts
:zero            ldx   DestVar
                 lda   #0
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* Music - Amiga V2 scores, 4 DOC voices (osc 28-31), wavetables in
* DOC RAM at $8000. SFX stay on Sound Manager generator 1 / $2000.
* Do not write $E1: that register belongs to the Sound Manager; touching
* it (or filling DOC RAM from $0000) silences both music and SFX.
* Index MUSI, samples MUS0, one track from MUSQ. music/map.txt chooses
* which id is intro / house / each ego.
*=======================================================================
LoadMus          stz   MusReady
                 stz   MusOn
                 stz   ZmOn
                 lda   SndOn
                 bne   :doc
                 rts
:doc             lda   #SufMusI
                 sta   zpStr
                 lda   #^SufMusI
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jsr   OpenTail
                 bcc   :aperto
                 jmp   LoadZMus        ; no Amiga score on the disk: the PCjr one
:aperto          PushLong #MUSIDX
                 PushWord #$C000
                 jsr   GetBlock
                 bcc   :gotidx
                 jmp   :chiudi
:gotidx          lda   BlockLo
                 sta   zpMusI
                 sta   ReadBuf
                 lda   BlockHi
                 sta   zpMusI+2
                 sta   ReadBuf+2
                 lda   #MUSIDX
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 ldy   #0
                 lda   [zpMusI],y
                 cmp   #$4D47               ; 'G','M'
                 bne   :no
                 ldy   #2
                 lda   [zpMusI],y
                 cmp   #$5355               ; 'U','S'
                 bne   :no
* the samples: a 32K bank, page aligned, into DOC RAM $8000
                 PushLong #32768+256
                 PushWord #$C000
                 jsr   GetBlock
                 bcs   :no
                 lda   BlockLo
                 clc
                 adc   #255
                 and   #$FF00
                 sta   MusPlayLo
                 sta   ReadBuf
                 lda   BlockHi
                 sta   MusPlayHi
                 sta   ReadBuf+2
                 jsr   ApriMus0
                 bcs   :no
                 lda   #32768
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 jsr   DocCopyWaves
* room for the track being played
                 PushLong #MUSTRK
                 PushWord #$C000
                 jsr   GetBlock
                 bcs   :no
                 lda   BlockLo
                 sta   zpMus
                 lda   BlockHi
                 sta   zpMus+2
                 lda   #1
                 sta   MusReady
:no              rts
:chiudi          jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
                 rts

ApriMus0         lda   #SufMus0
                 sta   zpStr
                 lda   #^SufMus0
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jmp   OpenTail

ApriMusQ         lda   #SufMusQ
                 sta   zpStr
                 lda   #^SufMusQ
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jmp   OpenTail

TryMus           sta   MusWant
                 lda   MusReady
                 beq   :no
                 lda   MusWant
                 cmp   #50
                 bne   :c58
                 ldy   #10
                 lda   [zpMusI],y
                 bra   :use
:c58             cmp   #58
                 bne   :as
                 ldy   #12
                 lda   [zpMusI],y
:use             sta   MusWant
:as              lda   MusWant
                 beq   :no
                 jsr   FindTrack
                 bcs   :no
                 lda   #1
                 sta   MusPend              ; load on the next tick, not in the script
                 clc
                 rts
:no              sec
                 rts

TryStopMus       cmp   MusId
                 beq   :go
                 cmp   #50
                 beq   :go
                 cmp   #58
                 beq   :go
                 rts
:go              jmp   StopMus

FindTrack        ldy   #4
                 lda   [zpMusI],y
                 sta   MusTmp
                 ldy   #48
:lp              lda   MusTmp
                 beq   :miss
                 lda   [zpMusI],y
                 cmp   MusWant
                 beq   :hit
                 tya
                 clc
                 adc   #8
                 tay
                 dec   MusTmp
                 bra   :lp
:hit             iny
                 iny
                 lda   [zpMusI],y
                 sta   MusTLen
                 iny
                 iny
                 lda   [zpMusI],y
                 sta   MarkPos
                 iny
                 iny
                 lda   [zpMusI],y
                 sta   MarkPos+2
                 clc
                 rts
:miss            sec
                 rts

PlayMus          lda   MusReady
                 bne   :go
                 rts
:go              jsr   StopMus
                 jsr   ApriMusQ
                 bcc   :rd
                 rts
:rd              jsl   $E100A8
                 dw    SetMarkGS
                 adrl  MarkParm
                 lda   zpMus
                 sta   ReadBuf
                 lda   zpMus+2
                 sta   ReadBuf+2
                 lda   MusTLen
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 ldy   #0
                 lda   [zpMus],y
                 sta   MusN
                 iny
                 iny
                 lda   [zpMus],y
                 sta   MusN+2
                 iny
                 iny
                 lda   [zpMus],y
                 sta   MusN+4
                 iny
                 iny
                 lda   [zpMus],y
                 sta   MusN+6
                 lda   #8
                 sta   MusPtr
                 lda   MusN
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #8
                 sta   MusPtr+2
                 lda   MusN+2
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   MusPtr+2
                 sta   MusPtr+4
                 lda   MusN+4
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   MusPtr+4
                 sta   MusPtr+6
                 ldx   #0
:z               stz   MusEnd,x
                 lda   #$FFFF
                 sta   MusLastPg,x
                 inx
                 inx
                 cpx   #8
                 bcc   :z
                 stz   MusClock
                 lda   MusWant
                 sta   MusId
                 ldy   #8
                 lda   [zpMusI],y          ; house id
                 cmp   MusWant
                 bne   :noloop
                 lda   #1
                 bra   :lp
:noloop          lda   #0
:lp              sta   MusLoop
                 lda   #1
                 sta   MusOn
:no              rts

StopMus          stz   MusPend
                 jsr   ZmStopAll
                 lda   MusOn
                 beq   :off
                 jsr   DocHaltAll
:off             stz   MusOn
                 stz   MusId
                 rts

MusWatchEgo      lda   MusReady
                 beq   :no
                 lda   Vars+VO_ROOM
                 cmp   #45                  ; kid select
                 beq   :no
                 cmp   #33                  ; meteor / tree
                 beq   :no
                 cmp   #49                  ; fly-over after the tree
                 beq   :no
                 lda   Vars+VO_EGO
                 cmp   MusEgoLast
                 beq   :no
                 sta   MusEgoLast
                 cmp   #1
                 bcc   :no
                 cmp   #8
                 bcs   :no
                 asl   a
                 clc
                 adc   #16
                 tay
                 lda   [zpMusI],y
                 beq   :no
                 sta   MusWant
                 jsr   FindTrack
                 bcs   :no
                 jsr   PlayMus
:no              rts

MusTick          lda   MusOn
                 bne   :on
                 rts
:on              lda   Elapsed
                 beq   :rts                 ; busy-loop: do not eat the score
                 cmp   #4
                 bcc   :add
                 lda   #3                   ; hitch: lag a little, never fast-forward
:add             clc
                 adc   MusClock
                 sta   MusClock
                 ldx   #0
:ch              jsr   MusChan
                 inx
                 inx
                 cpx   #8
                 bcc   :ch
                 jsr   MusMaybeEnd
:rts             rts

* X = channel * 2. Fire every due event; halt the oscillator when done.
MusChan          phx
                 lda   MusN,x
                 beq   :hold
                 lda   #24
                 sta   MusBurst
:more            lda   MusBurst
                 beq   :hold
                 dec   MusBurst
                 lda   MusPtr,x
                 tay
                 lda   [zpMus],y            ; tick
                 cmp   MusClock
                 beq   :fire
                 bcc   :fire
                 bra   :hold
:fire            lda   MusN,x
                 beq   :hold
                 jsr   MusNote
                 lda   MusPtr,x
                 clc
                 adc   #8
                 sta   MusPtr,x
                 lda   MusN,x
                 dec   a
                 sta   MusN,x
                 bne   :more
:hold            lda   MusEnd,x
                 beq   :rts
                 cmp   MusClock
                 beq   :cut
                 bcs   :rts
:cut             jsr   MusQuiet
                 stz   MusEnd,x
:rts             plx
                 rts

MusNote          phx
                 phy
                 lda   [zpMus],y            ; tick
                 sta   MusEvTick
                 iny
                 iny
                 lda   [zpMus],y            ; DOC frequency
                 sta   MusFreq
                 iny
                 iny
                 lda   [zpMus],y            ; dur
                 clc
                 adc   MusEvTick            ; absolute end, not MusClock+dur
                 sta   MusEnd,x
                 iny
                 iny
                 lda   [zpMus],y            ; inst
                 and   #$00FF
                 sta   MusSlot
                 iny
                 lda   [zpMus],y            ; flags: bit0 = oneshot
                 and   #$0001
                 sta   MusOneShot
                 lda   MusSlot
                 asl   a
                 clc
                 adc   #32
                 tay
                 lda   [zpMusI],y
                 and   #$00FF
                 sta   MusPage
                 lda   [zpMusI],y
                 xba
                 and   #$00FF
                 beq   :ply
                 lda   MusEnd,x
                 cmp   MusClock
                 beq   :ply
                 bcc   :ply
                 jsr   DocSize
                 sta   MusWSize
                 jsr   DocNote
:ply             ply
                 plx
                 rts

MusQuiet         jmp   DocHalt

MusMaybeEnd      ldx   #0
:lp              lda   MusN,x
                 bne   :busy
                 lda   MusEnd,x
                 bne   :busy
                 inx
                 inx
                 cpx   #8
                 bcc   :lp
                 lda   MusLoop
                 beq   :house
                 lda   MusId
                 sta   MusWant
                 jsr   FindTrack
                 bcs   :die
                 lda   #1
                 sta   MusPend
                 rts
:house           ldy   #6
                 lda   [zpMusI],y          ; flags
                 and   #1
                 beq   :die
                 ldy   #8
                 lda   [zpMusI],y
                 beq   :die
                 cmp   MusId
                 beq   :die
                 sta   MusWant
                 jsr   FindTrack
                 bcs   :die
                 lda   #1
                 sta   MusPend
                 rts
:die             jsr   StopMus
:busy            rts

* Osc 28-31: last four, above the Sound Manager's generators.
MusOscT          dw    28,29,30,31
MusCtlT          dw    $0000,$0010,$0000,$0010

* A = wavetable pages (1,2,4,8) -> DOC $C0 size field, RES=0.
DocSize          phx
                 ldx   #0
:lp              cmp   #2
                 bcc   :ok
                 lsr   a
                 inx
                 bra   :lp
:ok              txa
                 asl   a
                 asl   a
                 asl   a
                 plx
                 rts

DocHaltAll       ldx   #0
:lp              jsr   DocHalt
                 inx
                 inx
                 cpx   #8
                 bcc   :lp
                 rts

DocHalt          phx
                 lda   #$FFFF
                 sta   MusLastPg,x
                 lda   SndOn
                 beq   :no
                 lda   MusOscT,x
                 clc
                 adc   #$00A0
                 tay
                 lda   MusCtlT,x
                 ora   #$0001
                 tyx
                 jsr   DocWr
:no              plx
                 rts

* X = channel*2. Retrigger without halt unless the wavetable changed.
DocNote          lda   SndOn
                 bne   :go
                 rts
:go              phx
                 php
                 sei
                 stx   MusCh
                 lda   MusLastPg,x
                 cmp   MusPage
                 beq   :same
                 jsr   DocHalt
                 ldx   MusCh
                 lda   MusPage
                 sta   MusLastPg,x
:same            lda   MusOscT,x
                 sta   MusOsc
                 tax
                 lda   MusFreq
                 and   #$00FF
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$0020
                 tax
                 lda   MusFreq
                 xba
                 and   #$00FF
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$0040
                 pha
                 jsr   MusDocVol
                 plx
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$0080
                 tax
                 lda   MusPage
                 clc
                 adc   #$0080
                 and   #$00FF
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$00C0
                 tax
                 lda   MusWSize
                 jsr   DocWr
                 ldx   MusCh
                 lda   MusCtlT,x
                 ldx   MusOneShot
                 beq   :free
                 ora   #$0002               ; oneshot, then auto-halt
:free            pha
                 lda   MusOsc
                 clc
                 adc   #$00A0
                 tax
                 pla
                 jsr   DocWr
                 plp
                 plx
                 rts

* A = byte, X = DOC register (0-255). I/O in bank $E1.
DocWr            php
                 sei
                 sep   #$20
                 mx    %10
                 pha
:w               lda   >$E1C03C
                 bmi   :w
                 lda   #$0F
                 sta   >$E1C03C
:w2              lda   >$E1C03C
                 bmi   :w2
                 txa
                 sta   >$E1C03E
:w3              lda   >$E1C03C
                 bmi   :w3
                 pla
                 sta   >$E1C03D
                 plp
                 mx    %00
                 rts

* Pages actually used in MUS0 (max of page+pages in the 8 slots).
DocWaveLen       ldy   #32
                 stz   MusTmp
                 lda   #8
                 sta   MusCh
:lp              lda   [zpMusI],y
                 pha
                 and   #$00FF
                 sta   MusPage
                 pla
                 xba
                 and   #$00FF
                 clc
                 adc   MusPage
                 cmp   MusTmp
                 bcc   :n
                 sta   MusTmp
:n               iny
                 iny
                 dec   MusCh
                 bne   :lp
                 lda   MusTmp
                 rts

* Copy MUS0 into DOC RAM $8000. 16-bit store to $C03E so the high
* address actually lands in $C03F; a 32K fill from $0000 had wiped
* the Sound Manager's wavetable at $2000 (SFX and music both gone).
DocCopyWaves     lda   SndOn
                 bne   :len
                 rts
:len             jsr   DocWaveLen
                 beq   :no
                 sta   MusTmp
                 lda   MusPlayLo
                 sta   zpDoc
                 lda   MusPlayHi
                 sta   zpDoc+2
                 php
                 sei
                 sep   #$20
                 mx    %10
:w               lda   >$E1C03C
                 bmi   :w
                 lda   #$4F                 ; RAM, no autoinc, vol 15
                 sta   >$E1C03C
:w2              lda   >$E1C03C
                 bmi   :w2
                 rep   #$20
                 mx    %00
                 lda   #$8000
                 sta   >$E1C03E
                 sep   #$30
                 mx    %11
:w3              lda   >$E1C03C
                 bmi   :w3
                 lda   #$6F                 ; RAM + autoinc
                 sta   >$E1C03C
                 ldx   MusTmp               ; pages (lo)
                 ldy   #$00
:lp              lda   >$E1C03C
                 bmi   :lp
                 lda   [zpDoc],y
                 sta   >$E1C03D
                 iny
                 bne   :lp
                 inc   zpDoc+1
                 dex
                 bne   :lp
:w4              lda   >$E1C03C
                 bmi   :w4
                 lda   #$0F                 ; DOC registers, vol 15
                 sta   >$E1C03C
                 plp
                 mx    %00
:no              rts

* A = 0-255, X = 0-8  ->  A * X / 8
ScaleVol         and   #$00FF
                 cpx   #0
                 beq   :z
                 cpx   #8
                 beq   :ok
                 sta   VolTmp
                 lda   #0
:lp              clc
                 adc   VolTmp
                 dex
                 bne   :lp
                 lsr   a
                 lsr   a
                 lsr   a
:ok              rts
:z               lda   #0
                 rts

MusDocVol        lda   MusMute
                 ora   MusLoadDuck
                 bne   :z
                 lda   #MUSVOL
                 ldx   MusLvl
                 jmp   ScaleVol
:z               lda   #0
                 rts

MusApplyVol      lda   ZmOn
                 beq   :maniac
                 jmp   ZmApplyVol
:maniac          lda   MusOn
                 beq   :no
                 ldx   #0
:lp              phx
                 lda   MusOscT,x
                 clc
                 adc   #$0040
                 pha
                 jsr   MusDocVol
                 plx
                 jsr   DocWr
                 plx
                 inx
                 inx
                 cpx   #8
                 bcc   :lp
:no              rts

MusDuck          lda   ZmHB                 ; the heartbeat keeps the score going
                 beq   :muta                ; through a load: no need to mute
                 rts
:muta            lda   #1
                 sta   MusLoadDuck
                 jmp   MusApplyVol          ; mute; do not halt (score stays in time)

MusUnduck        lda   MusLoadDuck
                 bne   :go
                 rts
:go              lda   MusOn
                 beq   :vol
                 PushLong #0
                 _GetTick
                 PullLong Tick
                 lda   Tick
                 sec
                 sbc   LastTick
                 beq   :vol
                 cmp   #120
                 bcc   :n
                 lda   #120
:n               sta   MusCatch
:lp              lda   MusCatch
                 beq   :caught
                 dec   MusCatch
                 lda   #1
                 sta   Elapsed
                 jsr   MusTick
                 bra   :lp
:caught          lda   Tick
                 sta   LastTick
:vol             stz   MusLoadDuck
                 jmp   MusApplyVol

*=======================================================================
* V2 PCjr sounds - music and effects of a DOS V2 game (ZMUS)
*=======================================================================
* tools/zak_music.py runs the game's own sound scripts offline and writes
* what the four voices do, 60 times a second, as a list of small events.
* Here there is nothing to interpret: a due event moves one of DOC
* oscillators 28-31 (three square waves and a noise). The queue is the
* player's own: one sound at a time, a new one wins over the one playing
* unless that has the higher priority, and a "restartable" sound that was
* pushed out waits and starts again once the other is done.
ZMHEAD           =     22022                ; 6 + 128 slots of 16 + 78 waves
ZXBASE           =     12                   ; first oscillator of the extra voices
ZMBUF            =     52000                ; the longest sound is 49K
ZMWAVES          =     2054                 ; where the waves start
ZMPAGES          =     78
ZMCACHE          =     24576                ; short sounds, kept after their first play
ZMSMALL          =     1500                 ; the longest sound that is kept

LoadZMus         stz   ZmOn
                 stz   ZmCur
                 stz   ZmNext
                 stz   LaneOK
                 stz   ZmLane
                 stz   MuCur
                 stz   MuNext
                 lda   SndOn
                 bne   :doc
                 rts
:doc             lda   #SufZMus
                 sta   zpStr
                 lda   #^SufZMus
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jsr   OpenTail
                 bcc   :aperto
                 rts                        ; this game has no ZMUS
:aperto          PushLong #ZMHEAD
                 PushWord #$C000
                 jsr   GetBlock
                 bcc   :gotidx
                 jmp   :chiudi
:gotidx          lda   BlockLo
                 sta   zpMusI
                 sta   ReadBuf
                 lda   BlockHi
                 sta   zpMusI+2
                 sta   ReadBuf+2
                 lda   #ZMHEAD
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 ldy   #0
                 lda   [zpMusI],y
                 cmp   #$4D5A               ; 'Z','M'
                 bne   :no
                 ldy   #2
                 lda   [zpMusI],y
                 cmp   #$5355               ; 'U','S'
                 bne   :no
                 PushLong #ZMBUF
                 PushWord #$C010            ; not across a bank: samples are copied from it
                 jsr   GetBlock
                 bcs   :no
                 lda   BlockLo
                 sta   zpMus
                 sta   ZmBufBase
                 lda   BlockHi
                 sta   zpMus+2
                 sta   ZmBufBase+2
* A cache for the short sounds (footsteps, clicks): playing one must not
* mean opening the file again.
                 stz   ZmCacheBase
                 stz   ZmCacheBase+2
                 PushLong #ZMCACHE
                 PushWord #$C000
                 jsr   GetBlock
                 bcs   :nocache
                 lda   BlockLo
                 sta   ZmCacheBase
                 lda   BlockHi
                 sta   ZmCacheBase+2
:nocache         jsr   ZmLaneBuf
                 lda   #2                   ; offset 0 means "not cached"
                 sta   ZmCacheUsed
                 ldx   #254
:clr             stz   ZmCacheOff,x
                 dex
                 dex
                 bpl   :clr
                 jsr   ZmDocWaves
                 lda   #1
                 sta   ZmOn
                 jsr   ZmHBOn
* Slot 127, if there is one, is no sound: it loads the Amiga samples
* that live in DOC RAM for good ($1000 up: footsteps, doors, the small
* ones), so playing them later loads nothing. VAR_LAST_SOUND is left
* as the game had it.
                 lda   #127
                 jsr   ZmHas
                 bcs   :no
                 lda   Vars+VO_LASTSND
                 pha
                 lda   #127
                 jsr   ZmStart
                 pla
                 sta   Vars+VO_LASTSND
:no              rts
:chiudi          jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
                 rts

* The waves go to DOC RAM $8000, 46 pages: one is the square wave.
ZmDocWaves       lda   zpMusI
                 clc
                 adc   #ZMWAVES
                 sta   zpDoc
                 lda   zpMusI+2
                 adc   #0
                 sta   zpDoc+2
                 lda   #ZMPAGES
                 sta   MusTmp
                 php
                 sei
                 sep   #$20
                 mx    %10
:w               lda   >$E1C03C
                 bmi   :w
                 lda   #$4F                 ; RAM, no autoinc, vol 15
                 sta   >$E1C03C
:w2              lda   >$E1C03C
                 bmi   :w2
                 rep   #$20
                 mx    %00
                 lda   #$8000
                 sta   >$E1C03E
                 sep   #$30
                 mx    %11
:w3              lda   >$E1C03C
                 bmi   :w3
                 lda   #$6F                 ; RAM + autoinc
                 sta   >$E1C03C
                 ldx   MusTmp
                 ldy   #$00
:lp              lda   >$E1C03C
                 bmi   :lp
                 lda   [zpDoc],y
                 sta   >$E1C03D
                 iny
                 bne   :lp
                 inc   zpDoc+1
                 dex
                 bne   :lp
:w4              lda   >$E1C03C
                 bmi   :w4
                 lda   #$0F                 ; DOC registers, vol 15
                 sta   >$E1C03C
                 plp
                 mx    %00
                 rts

* ZmEntry - A = sound number, Y = its record in the table (16 bytes).
ZmEntry          asl   a
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #6
                 tay
                 rts

* ZmHas - A = sound. Carry clear if ZMUS has it, set if not.
ZmHas            cmp   #128
                 bcs   :no
                 cmp   #1
                 bcc   :no
                 jsr   ZmEntry
                 iny
                 iny
                 iny
                 iny
                 lda   [zpMusI],y
                 beq   :no
                 clc
                 rts
:no              sec
                 rts

* ZmPrio / ZmRest - A = sound (0 = none), A = its priority / restartable.
ZmPrio           beq   :nessuno
                 jsr   ZmEntry
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpMusI],y
                 and   #$00FF
:nessuno         rts

ZmRest           beq   :nessuno
                 jsr   ZmEntry
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpMusI],y
                 and   #$007F               ; bit 7: the music lane
:nessuno         rts

* ZmLaneOf - A = sound (1-127). Carry set if it plays in the music lane:
* an Amiga score, which goes on beside the effects as on the Amiga.
ZmLaneOf         ldx   LaneOK
                 beq   :no
                 jsr   ZmEntry
                 tya
                 clc
                 adc   #9
                 tay
                 lda   [zpMusI],y
                 and   #$0080
                 beq   :no
                 sec
                 rts
:no              clc
                 rts

* ZmSwap - the playing sound's state and the music lane's change places.
* Only with ZmLock up, or inside the beat.
ZmSwap           lda   ZmCur
                 ldx   MuCur
                 sta   MuCur
                 stx   ZmCur
                 lda   ZmNext
                 ldx   MuNext
                 sta   MuNext
                 stx   ZmNext
                 lda   ZmPtr
                 ldx   MuPtr
                 sta   MuPtr
                 stx   ZmPtr
                 lda   ZmWait
                 ldx   MuWait
                 sta   MuWait
                 stx   ZmWait
                 lda   ZmLoopT
                 ldx   MuLoopT
                 sta   MuLoopT
                 stx   ZmLoopT
                 lda   ZmLoopOff
                 ldx   MuLoopOff
                 sta   MuLoopOff
                 stx   ZmLoopOff
                 lda   zpMus
                 ldx   MuMus
                 sta   MuMus
                 stx   zpMus
                 lda   zpMus+2
                 ldx   MuMus+2
                 sta   MuMus+2
                 stx   zpMus+2
                 lda   ZmBufBase
                 ldx   MuBuf
                 sta   MuBuf
                 stx   ZmBufBase
                 lda   ZmBufBase+2
                 ldx   MuBuf+2
                 sta   MuBuf+2
                 stx   ZmBufBase+2
                 lda   ZmLane
                 eor   #1
                 sta   ZmLane
                 rts

* ZmStart - A = sound to start. Carry set: the game has no such sound.
ZmStart          inc   ZmLock                 ; the beat leaves the score alone
                 jsr   ZmStart0
                 dec   ZmLock
                 rts

ZmStart0         sta   ZmNew
                 sta   Vars+VO_LASTSND
                 cmp   #1
                 bcc   :niente              ; 0 is no sound
                 cmp   #128
                 bcs   :niente
                 bra   :cerca
:niente          sec
                 rts
:cerca           jsr   ZmEntry
                 iny
                 iny
                 iny
                 iny
                 lda   [zpMusI],y           ; length: none = no such sound
                 beq   :niente
                 lda   ZmLane               ; music goes in its own lane
                 bne   :prio
                 lda   ZmNew
                 jsr   ZmLaneOf
                 bcc   :prio
                 jsr   ZmSwap
                 lda   ZmNew
                 jsr   ZmStart0             ; the same, in the music lane
                 php
                 jsr   ZmSwap
                 plp
                 rts
:prio            lda   ZmNew
                 jsr   ZmPrio
                 sta   ZmPrN
                 lda   ZmNext
                 jsr   ZmPrio
                 sta   ZmPrX
                 lda   ZmNew
                 jsr   ZmRest
                 sta   ZmReN
                 lda   ZmCur
                 jsr   ZmPrio
                 sta   ZmPrC
                 lda   ZmCur
                 beq   :via                 ; nothing playing: this one goes
                 lda   ZmPrC
                 cmp   ZmPrN
                 beq   :via
                 bcs   :coda                ; what plays has the higher priority
:via             lda   ZmCur
                 sta   ZmOld
                 lda   ZmNew
                 jsr   ZmChain
                 bcc   :partita
                 rts                        ; the file would not give it
:partita         lda   ZmOld                ; the one pushed out may come back
                 sta   ZmNew
                 lda   ZmPrC
                 sta   ZmPrN
                 lda   ZmOld
                 jsr   ZmRest
                 sta   ZmReN
:coda            lda   ZmNew
                 beq   :ok
                 cmp   ZmCur
                 beq   :ok
                 lda   ZmReN
                 beq   :ok
                 lda   ZmNext
                 beq   :metti
                 lda   ZmPrX
                 cmp   ZmPrN
                 beq   :metti
                 bcs   :ok                  ; what waits has the higher priority
:metti           lda   ZmNew
                 sta   ZmNext
:ok              clc
                 rts

* ZmChain - A = sound: read its events and start at the top. Carry set if
* the file would not give them.
ZmChain          sta   ZmId
                 jsr   UpTutto
                 jsr   ZmHaltAll
                 lda   ZmId
                 jsr   ZmEntry
                 sty   ZmY
                 lda   ZmId                 ; already in memory?
                 asl   a
                 tax
                 lda   ZmCacheOff,x
                 beq   :disco
                 clc
                 adc   ZmCacheBase
                 sta   zpMus
                 lda   ZmCacheBase+2
                 adc   #0
                 sta   zpMus+2
                 jmp   :letto
:disco           lda   ZmBufBase
                 sta   zpMus
                 lda   ZmBufBase+2
                 sta   zpMus+2
                 lda   #SufZMus
                 sta   zpStr
                 lda   #^SufZMus
                 sta   zpStr+2
                 jsr   CopiaSuf
                 jsr   OpenTail
                 bcc   :aperto
                 stz   ZmCur
                 sec
                 rts
:aperto          ldy   ZmY
                 lda   [zpMusI],y           ; where its events are
                 sta   MarkPos
                 iny
                 iny
                 lda   [zpMusI],y
                 sta   MarkPos+2
                 iny
                 iny
                 lda   [zpMusI],y           ; how many bytes
                 sta   ReadCount
                 stz   ReadCount+2
                 jsl   $E100A8
                 dw    SetMarkGS
                 adrl  MarkParm
                 lda   zpMus
                 sta   ReadBuf
                 lda   zpMus+2
                 sta   ReadBuf+2
                 jsr   ReadAndClose
                 jsr   ZmKeep
:letto           ldy   ZmY
                 tya
                 clc
                 adc   #10
                 tay
                 lda   [zpMusI],y
                 sta   ZmLoopT              ; $FFFF: plays once
                 iny
                 iny
                 lda   [zpMusI],y
                 sta   ZmLoopOff
                 stz   ZmPtr
                 ldy   #0
                 lda   [zpMus],y
                 and   #$00FF
                 sta   ZmWait
                 lda   ZmId
                 sta   ZmCur
                 stz   ZmMiss               ; the score starts when it is loaded
                 lda   LaneOK               ; with a music lane, an effect
                 beq   :tz                  ; leaves the music timer alone
                 lda   ZmLane
                 beq   :notz
:tz              stz   Vars+VO_MUSTIMER     ; a new sound starts its timer at 0
:notz            clc
                 rts

* ZmKeep - the sound just read (ZmId, ReadCount bytes at zpMus) goes into
* the cache if it is short and there is room; zpMus then points there.
ZmKeep           lda   ReadCount
                 cmp   #ZMSMALL+1
                 bcs   :fine
                 lda   ZmCacheBase
                 ora   ZmCacheBase+2
                 beq   :fine
                 lda   ReadCount
                 inc   a
                 and   #$FFFE
                 sta   ZmTmp
                 clc
                 adc   ZmCacheUsed
                 cmp   #ZMCACHE
                 bcs   :fine
                 lda   ZmCacheUsed
                 clc
                 adc   ZmCacheBase
                 sta   zpDoc
                 lda   ZmCacheBase+2
                 adc   #0
                 sta   zpDoc+2
                 ldy   #0
:cp              lda   [zpMus],y
                 sta   [zpDoc],y
                 iny
                 iny
                 cpy   ZmTmp
                 bcc   :cp
                 lda   ZmId
                 asl   a
                 tax
                 lda   ZmCacheUsed
                 sta   ZmCacheOff,x
                 clc
                 adc   ZmTmp
                 sta   ZmCacheUsed
                 lda   zpDoc
                 sta   zpMus
                 lda   zpDoc+2
                 sta   zpMus+2
:fine            rts

* ZmLaneBuf - a ZMUS with Amiga scores (slots with bit 7 of "restart")
* gets a second buffer, and with it the music lane.
ZmLaneBuf        lda   #1
:cerca           pha
                 jsr   ZmEntry
                 iny
                 iny
                 iny
                 iny
                 lda   [zpMusI],y           ; a sound there
                 beq   :salta
                 tya
                 clc
                 adc   #5
                 tay
                 lda   [zpMusI],y
                 and   #$0080
                 bne   :trovato
:salta           pla
                 inc   a
                 cmp   #128
                 bcc   :cerca
                 rts
:trovato         pla
                 PushLong #ZMBUF
                 PushWord #$C010            ; not across a bank, as ZMBUF
                 jsr   GetBlock
                 bcs   :no
                 lda   BlockLo
                 sta   MuBuf
                 sta   MuMus
                 lda   BlockHi
                 sta   MuBuf+2
                 sta   MuMus+2
                 lda   #1
                 sta   LaneOK
:no              rts

ZmBufBase        ds    4
ZmCacheBase      ds    4
ZmCacheUsed      ds    2
ZmCacheOff       ds    256

* ZmStop - A = sound: stop it if it plays, forget it if it waits.
ZmStop           inc   ZmLock
                 jsr   ZmStop0
                 dec   ZmLock
                 rts

ZmStop0          pha
                 jsr   ZmStopL
                 lda   LaneOK
                 beq   :una
                 jsr   ZmSwap
                 lda   1,s
                 jsr   ZmStopL
                 jsr   ZmSwap
:una             pla
                 rts

ZmStopL          cmp   ZmNext
                 bne   :cur
                 stz   ZmNext
:cur             cmp   ZmCur
                 bne   :fine
                 jmp   ZmFine
:fine            rts

ZmStopAll        inc   ZmLock
                 lda   ZmOn
                 beq   :fine
                 stz   ZmNext
                 stz   ZmCur
                 jsr   ZmHaltAll
                 lda   LaneOK
                 beq   :fine
                 jsr   ZmSwap
                 stz   ZmNext
                 stz   ZmCur
                 jsr   ZmHaltAll
                 jsr   ZmSwap
:fine            dec   ZmLock
                 rts

* The playing sound is over: halt, and bring in the one that was waiting.
ZmFine           jsr   ZmHaltAll
                 stz   ZmCur
                 lda   ZmNext
                 beq   :fine
                 lda   ZmInBeat             ; in the interrupt: no disk. The
                 bne   :fine                ; main loop starts what waits
                 stz   ZmNext
                 jsr   ZmChain
:fine            rts

* ZmKick - main loop: a sound that was waiting starts once the one playing
* has ended (the beat cannot read the file).
ZmKick           lda   ZmOn
                 beq   :ok
                 jsr   ZmKickL
                 lda   LaneOK
                 beq   :ok
                 inc   ZmLock
                 jsr   ZmSwap
                 jsr   ZmKickL
                 jsr   ZmSwap
                 dec   ZmLock
:ok              rts

ZmKickL          lda   ZmCur
                 bne   :fine
                 lda   ZmNext
                 beq   :fine
                 inc   ZmLock
                 lda   ZmNext
                 stz   ZmNext
                 jsr   ZmChain
                 dec   ZmLock
:fine            rts

* ZmIsRun - A = sound. A = 1 if it plays or waits to.
ZmIsRun          beq   :no
                 cmp   ZmCur
                 beq   :si
                 cmp   ZmNext
                 beq   :si
                 ldx   LaneOK
                 beq   :no
                 cmp   MuCur
                 beq   :si
                 cmp   MuNext
                 beq   :si
:no              lda   #0
                 rts
:si              lda   #1
                 rts

* Once a frame: bring the clock on and fire what is due.
ZmTick           lda   ZmOn
                 beq   :out
                 lda   Elapsed
                 beq   :out                 ; busy loop: do not eat the score
                 cmp   #31
                 bcc   :go
                 lda   #30                  ; real time up to half a second
:go              sta   ZmTk
                 lda   #UPPASSO*2
                 jsr   UpPagine
                 lda   ZmCur
                 beq   :mu
                 lda   ZmTk
                 jsr   ZmAdv
:mu              lda   MuCur
                 beq   :out
                 inc   ZmLock
                 jsr   ZmSwap
                 lda   ZmTk
                 jsr   ZmAdv
                 jsr   ZmSwap
                 dec   ZmLock
:out             rts

* ZmAdv - A ticks have gone by: bring the score on and fire what is due.
ZmAdv            sta   ZmTmp
                 jsr   UpAspetta            ; its instruments first: these ticks
                 bcs   :rts                 ; do not count
                 lda   ZmWait
                 sec
                 sbc   ZmTmp
                 sta   ZmWait
                 lda   #48
                 sta   ZmBurst
:more            lda   ZmWait
                 beq   :due
                 bpl   :rts
:due             lda   ZmBurst
                 beq   :rts
                 dec   a
                 sta   ZmBurst
                 jsr   ZmEvent
                 jsr   UpAspetta
                 bcs   :rts
                 lda   ZmCur
                 bne   :more
:rts             rts

* One event: 4 bytes, delta / voice+volume / frequency.
ZmEvent          ldy   ZmPtr
                 lda   [zpMus],y
                 xba
                 and   #$00FF
                 sta   ZmCtl
                 iny
                 iny
                 lda   [zpMus],y
                 sta   ZmFo
                 lda   ZmPtr
                 clc
                 adc   #4
                 sta   ZmPtr
                 lda   ZmCtl
                 and   #7
                 cmp   #5
                 beq   :fine
                 cmp   #4
                 beq   :timer
                 cmp   #6
                 beq   :drum
                 cmp   #3
                 bcc   :voce
                 beq   :voce
                 lda   ZmCtl                ; 7: a pause only, unless bit 7
                 and   #$0080               ; says one of the extra voices
                 beq   :prossimo
                 jsr   ZmExt
                 bra   :prossimo
:timer           lda   ZmFo
                 sta   Vars+VO_MUSTIMER
                 bra   :prossimo
* 6: a drum hit on voice 3. The two top bits of the frequency say which
* drum (1 hat, 2 snare, 3 kick): a sampled wave that plays once and stops.
:drum            lda   ZmFo
                 xba
                 and   #$00C0
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   ZmDrumC
                 lda   ZmFo
                 and   #$3FFF
                 sta   ZmFo
                 lda   ZmCtl
                 and   #$FFF8
                 ora   #3
                 sta   ZmCtl
                 jsr   ZmVoice
                 stz   ZmDrumC
                 bra   :prossimo
:voce            jsr   ZmVoice
:prossimo        ldy   ZmPtr
                 lda   [zpMus],y
                 and   #$00FF
                 clc
                 adc   ZmWait
                 sta   ZmWait
                 rts
:fine            lda   ZmLoopT
                 cmp   #$FFFF
                 beq   :basta
                 lda   ZmLoopOff            ; round again
                 sta   ZmPtr
                 bra   :prossimo
:basta           jmp   ZmFine

* ZmVoice - the event in ZmCtl / ZmFo is for voice (ZmCtl & 7).
ZmVoice          lda   ZmCtl
                 and   #7
                 asl   a
                 tax                        ; X = voice * 2
                 lda   ZmCtl
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$000F
                 sta   ZmStepN              ; volume step, 15 = silent
                 cmp   #15
                 bcs   :fermav
                 lda   ZmFo
                 bne   :suona
:fermav          jmp   ZmHaltV
:suona           anop
                 lda   ZmStepN
                 sta   ZmStep,x
                 stx   ZmX
* which wave: the square for the tones, one of two noises for voice 3
                 lda   #0
                 cpx   #6
                 bcs   :isnoise
                 lda   ZmFo                 ; a tone: bit 15 of the frequency
                 bpl   :nontri              ; says triangle (NES scores)
                 and   #$7FFF
                 sta   ZmFo
                 lda   #5
                 bra   :quale
:nontri          lda   ZmCtl                ; the reed, or a square
                 and   #$0080               ; whose harmonics fit the pitch
                 beq   :banda
                 lda   #1
                 bra   :quale
:banda           lda   ZmFo                 ; high notes alias on 256 bytes
                 and   #$3FFF
                 ldy   #0
                 cmp   #4000
                 bcc   :pg
                 ldy   #2
                 cmp   #8000
                 bcc   :pg
                 ldy   #3
                 cmp   #14000
                 bcc   :pg
                 ldy   #4
:pg              tya
                 bra   :quale
:isnoise         lda   ZmDrumC              ; a sampled drum?
                 beq   :rumore
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #16                  ; pages 24, 32, 40
                 bra   :quale
:rumore          lda   ZmFo                 ; bit 15: the raw hiss of the
                 bpl   :morbido             ; effects, pages 6-7 (zak_music
                 and   #$7FFF               ; RAW_NOISE)
                 sta   ZmFo
                 lda   #6
                 bra   :quale
:morbido         lda   ZmCtl
                 and   #$0080
                 bne   :bianco
                 lda   #16                  ; periodic noise: page 16
                 bra   :quale
:bianco          lda   #8                   ; white noise: page 8
:quale           sta   ZmKindN
                 phx
                 jsr   ZmWrite
                 plx
                 rts
:ferma           jmp   ZmHaltV

ZmHaltAll        lda   ZmOn
                 beq   :fine
                 lda   #0                   ; extra voices: all of them,
                 ldx   #32                  ; or with a music lane 0-7 for
                 ldy   LaneOK               ; the effects and 8-15 for it
                 beq   :tutte
                 ldx   #16
                 ldy   ZmLane
                 beq   :tutte
                 lda   #16
                 ldx   #32
                 sta   ZmHx0
                 stx   ZmHx1
                 tax
                 bra   :ex
:tutte           sta   ZmHx0
                 stx   ZmHx1
                 ldx   #0
:lp              phx
                 jsr   ZmHaltV
                 plx
                 inx
                 inx
                 cpx   #8
                 bcc   :lp
                 ldx   ZmHx0
:ex              lda   ZxRun,x
                 beq   :nx
                 phx
                 txa
                 lsr   a
                 sta   ZxN
                 jsr   ZxHalt
                 plx
:nx              inx
                 inx
                 cpx   ZmHx1
                 bcc   :ex
:fine            rts

* ZmHaltV - X = voice * 2.
ZmHaltV          lda   ZmRun,x
                 beq   :fine
                 stz   ZmRun,x
                 lda   MusOscT,x
                 clc
                 adc   #$00A0
                 tay
                 lda   MusCtlT,x
                 ora   #$0001
                 tyx
                 jsr   DocWr
:fine            rts

ZmDrumC         ds    2
ZmLock           ds    2      ; main loop is changing the score
LaneOK           ds    2      ; the music lane is there (an Amiga score)
ZmLane           ds    2      ; 1 while its state is swapped in
MuCur            ds    2      ; the music lane: what ZmSwap trades
MuNext           ds    2
MuPtr            ds    2
MuWait           ds    2
MuLoopT          ds    2
MuLoopOff        ds    2
MuMus            ds    4
MuBuf            ds    4
ZmTk             ds    2
ZmHx0            ds    2
ZmHx1            ds    2
ZmMiss           ds    2      ; beats skipped because of it
ZmInBeat         ds    2
ZmHB             ds    2      ; the heartbeat task is installed
ZmHBErr          ds    2      ; why _SetHeartBeat refused, if it did

* The heartbeat task (Misc Tools, 60 Hz): the score must not wait for a
* long screen or a disk read. The block: link, count, $A55A, code.
ZmHBBlock        adrl  0
ZmHBCnt          dw    1
                 dw    $A55A              ; the signature the ROM wants
                 php                        ; JSL from the tool: save it all
                 rep   #$30
                 pha
                 phx
                 phy
                 phd
                 phb
                 phk
                 plb
                 lda   GameDP
                 tcd
                 lda   ZmOn
                 beq   :out
                 lda   ZmLock
                 bne   :skip
                 lda   UpLeft               ; the rest of a sample
                 beq   :noup
                 lda   #UPPASSO
                 jsr   UpPagine
:noup            lda   ZmCur
                 ora   MuCur
                 beq   :out
                 lda   ZmMiss               ; the beats missed come too
                 inc   a
                 cmp   #31
                 bcc   :ok
                 lda   #30
:ok              stz   ZmMiss
                 sta   ZmTk
                 ldx   #1
                 stx   ZmInBeat
                 lda   ZmCur
                 beq   :mu
                 lda   ZmTk
                 jsr   ZmAdv
:mu              lda   MuCur                ; and the music lane
                 beq   :fatto
                 jsr   ZmSwap
                 lda   ZmTk
                 jsr   ZmAdv
                 jsr   ZmSwap
:fatto           stz   ZmInBeat
                 bra   :out
:skip            lda   ZmMiss
                 cmp   #30
                 bcs   :out
                 inc   ZmMiss
:out             lda   #1                   ; run again at the next beat
                 sta   ZmHBCnt
                 plb
                 pld
                 ply
                 plx
                 pla
                 plp
                 rtl

* ZmHBOn - once the score is loaded: ask for the beat.
ZmHBOn           lda   ZmHB
                 beq   :go
                 rts
:go              anop
                 stz   ZmLock
                 stz   ZmMiss
                 stz   ZmInBeat
                 lda   #1
                 sta   ZmHBCnt
                 lda   #0                   ; long pointer: bank word, then offset
                 sep   #$20
                 phk
                 pla
                 rep   #$20
                 pha
                 pea   ZmHBBlock
                 _SetHeartBeat
                 bcc   :ok
                 sta   ZmHBErr
                 rts
:ok              lda   #1
                 sta   ZmHB
                 rts

ZmHBOff          lda   ZmHB
                 beq   :fine
                 stz   ZmHB
                 stz   ZmOn
                 lda   #0                   ; long pointer: bank word, then offset
                 sep   #$20
                 phk
                 pla
                 rep   #$20
                 pha
                 pea   ZmHBBlock
                 _DelHeartBeat
:fine            rts
ZmVolTab         dw    140,111,88,70,56,44,35,28,22,18,14,11,9,7,6,0
*=======================================================================
* ZmExt - the extra voices: sixteen oscillators from ZXBASE up
*=======================================================================
* A MIDI score needs more than the four voices of the PCjr. An event of
* voice 7 with bit 7 set addresses oscillator n (low byte of the word):
*   high byte 0   the volume step in the control byte (15 = halt it)
*   high byte 1   a note: four more bytes follow, page, size code, frequency
*   high byte 3   the same, but the oscillator keeps running: its phase and
*                  volume stay (a bend, a change of wave) - the NES scores
*   high byte 4   the volume to the byte (see :fine4)
ZmExt            lda   ZmFo
                 and   #$00FF
                 sta   ZxN
                 lda   ZmCtl
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$000F
                 sta   ZmStepN
                 lda   ZmFo
                 xba
                 and   #$00FF
                 cmp   #2
                 bne   :nonup
                 jmp   ZxUpload
:nonup           cmp   #4
                 beq   :fine4
                 ldx   #0                   ; 3: a note that keeps its phase
                 cmp   #3
                 bne   :nk
                 ldx   #1
:nk              stx   ZxKeep
                 cmp   #0
                 bne   :nota
                 lda   ZmStepN
                 cmp   #15
                 bcs   :ferma
                 lda   ZxN
                 asl   a
                 tax
                 lda   ZxRun,x
                 beq   :fine
                 lda   ZmStepN
                 sta   ZxStep,x
                 jsr   ZxVolOf
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$40
                 tax
                 pla
                 jmp   DocWr
:ferma           jmp   ZxHalt
:fine            rts
* 4: the volume to the byte (the DOC's own scale): the high nibble in the
* control byte, the low one over the oscillator number.
:fine4           lda   ZmFo
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$000F
                 sta   ZxFr
                 lda   ZmStepN
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 ora   ZxFr
                 ora   #$0100               ; (what ZxVolOf takes for a byte)
                 sta   ZxFr
                 lda   ZxN
                 and   #$000F
                 sta   ZxN
                 asl   a
                 tax
                 lda   ZxRun,x
                 beq   :fine
                 lda   ZxFr
                 sta   ZxStep,x
                 jsr   ZxVolOf
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$40
                 tax
                 pla
                 jmp   DocWr
:nota            ldy   ZmPtr
                 lda   [zpMus],y
                 sta   ZxPgSz
                 and   #$00FF               ; its table is still to come: all
                 ora   #$0080               ; of it now
                 cmp   UpDoc
                 bcc   :cisei
                 sbc   UpDoc
                 cmp   UpLeft
                 bcs   :cisei
                 jsr   UpTutto
                 ldy   ZmPtr
:cisei           anop
                 iny
                 iny
                 lda   [zpMus],y
                 sta   ZxFr
                 lda   ZmPtr
                 clc
                 adc   #4
                 sta   ZmPtr
                 lda   ZxN
                 asl   a
                 tax
                 lda   ZxKeep
                 bne   :k1
                 lda   ZmStepN
                 sta   ZxStep,x
:k1              lda   #1
                 sta   ZxRun,x
                 php
                 sei
                 lda   ZxKeep
                 bne   :keep
                 jsr   ZxDaCapo             ; it starts from the top
:keep
                 lda   ZxFr
                 and   #$00FF
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE
                 tax
                 pla
                 jsr   DocWr
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$20
                 tax
                 lda   ZxFr
                 xba
                 and   #$00FF
                 jsr   DocWr
                 lda   ZxKeep
                 bne   :nov
                 lda   ZmStepN
                 jsr   ZxVolOf
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$40
                 tax
                 pla
                 jsr   DocWr
:nov             lda   ZxPgSz
                 and   #$00FF
                 clc
                 adc   #$0080
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$80
                 tax
                 pla
                 jsr   DocWr
                 lda   ZxPgSz
                 xba
                 and   #$00FF
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$C0
                 tax
                 pla
                 jsr   DocWr
                 lda   ZxN                  ; free-running, side by side
                 and   #1
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$A0
                 tax
                 pla
                 jsr   DocWr
                 plp
                 rts

* ZxUpload - a recorded sample comes with the sound that plays it, and goes
* into DOC RAM when that sound starts. The event is followed by one word
* (low byte: first page, the high byte of the DOC address; high byte: how
* many pages) and then that many 256-byte pages. Two sounds can share the
* same region of DOC RAM, and main memory keeps nothing of it afterwards.
*
* On the real chip every byte waits its turn, and 8K in one go, with the
* interrupts off, took several beats away from the music (the emulators
* write at once and never showed it). So UPPRIMA pages go now and UPPASSO
* at every beat: two pages a beat are more than any sample plays. A score
* (UpHold) waits for all of its instruments before its first note.
ZxUpload         jsr   UpTutto              ; what another sound left behind
                 ldy   ZmPtr
                 lda   [zpMus],y
                 sta   ZxFr
                 lda   ZmPtr
                 clc
                 adc   #2
                 sta   ZmPtr                ; now at the data
                 clc
                 adc   zpMus
                 sta   UpSrc
                 lda   zpMus+2
                 adc   #0
                 sta   UpSrc+2
                 lda   ZxFr
                 and   #$00FF
                 sta   UpDoc                ; the first page
                 lda   ZxFr
                 xba
                 and   #$00FF
                 sta   UpLeft               ; the page count
                 xba                        ; ... times 256
                 clc
                 adc   ZmPtr
                 sta   ZmPtr                ; the next event follows the data
                 lda   ZmLane
                 sta   UpWho
                 ldx   #1
                 lda   LaneOK               ; no lanes: only scores come with
                 beq   :punt                ; samples of theirs (Maniac)
                 ldx   ZmLane
:punt            stx   UpHold
                 lda   #UPPRIMA
                 jmp   UpPagine

UPPRIMA          =     3
UPPASSO          =     2
UpSrc            ds    4      ; where the rest of the sample is
UpDoc            ds    2      ; its next page in DOC RAM
UpLeft           ds    2      ; how many are still to go
UpHold           ds    2      ; the sound waits for them
UpWho            ds    2      ; the lane it is in

* UpTutto - all that is left, now. UpPagine - A pages of it.
UpTutto          lda   UpLeft
                 bne   UpPagine
                 rts
UpPagine         sta   UpN
                 lda   zpDoc                ; the main loop may be using it
                 pha
                 lda   zpDoc+2
                 pha
:giro            lda   UpLeft
                 beq   :fine
                 lda   UpN
                 beq   :fine
                 dec   UpN
                 lda   UpSrc
                 sta   zpDoc
                 lda   UpSrc+2
                 sta   zpDoc+2
                 php
                 sei
                 sep   #$20
                 mx    %10
:w               lda   >$E1C03C
                 bmi   :w
                 lda   #$4F
                 sta   >$E1C03C
:w2              lda   >$E1C03C
                 bmi   :w2
                 rep   #$20
                 mx    %00
                 lda   UpDoc
                 xba
                 sta   >$E1C03E
                 sep   #$30
                 mx    %11
:w3              lda   >$E1C03C
                 bmi   :w3
                 lda   #$6F
                 sta   >$E1C03C
                 ldy   #$00
:lp              lda   >$E1C03C
                 bmi   :lp
                 lda   [zpDoc],y
                 sta   >$E1C03D
                 iny
                 bne   :lp
:w4              lda   >$E1C03C
                 bmi   :w4
                 lda   #$0F
                 sta   >$E1C03C
                 plp
                 mx    %00
                 inc   UpDoc
                 dec   UpLeft
                 lda   UpSrc
                 clc
                 adc   #$0100
                 sta   UpSrc
                 bcc   :giro
                 inc   UpSrc+2
                 bra   :giro
:fine            pla
                 sta   zpDoc+2
                 pla
                 sta   zpDoc
                 rts
UpN              ds    2

* UpAspetta - carry set if the sound of this lane waits for its samples.
UpAspetta        lda   UpLeft
                 beq   :no
                 lda   UpHold
                 beq   :no
                 lda   UpWho
                 cmp   ZmLane
                 bne   :no
                 sec
                 rts
:no              clc
                 rts

* ZxDaCapo - oscillator ZxN stops, and its next note starts from the top.
* In free-run the DOC keeps its place when it is halted from here, and the
* next note goes on from there: near the end of the sample, where it dies
* at once. The scores came out all chopped on a real IIgs; GSSquared starts
* over by itself. Halted in one-shot mode the place goes back to zero: so
* one-shot for a moment, halted, and a scan of all the oscillators (40 us)
* to let the chip see it. $C02E is on the slow side: a microsecond a read
* whatever the processor runs at.
ZxDaCapo         ldy   #$0002
                 jsr   ZxCtl
                 ldy   #$0003
                 jsr   ZxCtl
                 ldx   #48
:l               lda   >$E1C02E
                 dex
                 bne   :l
                 rts

* ZxCtl - the control register of oscillator ZxN: Y and its side.
ZxCtl            sty   ZxCt
                 lda   ZxN
                 and   #1
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 ora   ZxCt
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$A0
                 tax
                 pla
                 jmp   DocWr
ZxCt             ds    2

* ZxHalt - oscillator ZxN stops. ZxHaltReg: only the register.
ZxHalt           lda   ZxN
                 asl   a
                 tax
                 stz   ZxRun,x
ZxHaltReg        lda   ZxN
                 and   #1
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 ora   #$0001
                 pha
                 lda   ZxN
                 clc
                 adc   #ZXBASE+$A0
                 tax
                 pla
                 jmp   DocWr

ZxVolTab         dw    150,122,100,82,67,55,45,37,30,25,20,16,13,11,8,0

* ZxVolOf - A = volume step, A = what the DOC register gets.
ZxVolOf          cmp   #$0100
                 bcc   :tab
                 and   #$00FF               ; already a DOC volume
                 bra   :have
:tab             asl   a
                 tax
                 lda   ZxVolTab,x
:have            beq   :z
                 pha
                 lda   MusMute
                 ora   MusLoadDuck
                 bne   :muto
                 pla
                 ldx   MusLvl
                 jmp   ScaleVol
:muto            pla
:z               lda   #0
                 rts

ZxN              ds    2
ZxKeep           ds    2
ZxFr             ds    2
ZxPgSz           ds    2
ZxRun            ds    32     ; per extra voice: it is going
ZxStep           ds    32     ; and its volume step


* ZmVolOf - A = volume step, A = what the DOC register gets.
ZmVolOf          asl   a
                 tax
                 lda   ZmVolTab,x
                 beq   :z
                 pha
                 lda   MusMute
                 ora   MusLoadDuck
                 bne   :muto
                 pla
                 ldx   MusLvl
                 jmp   ScaleVol
:muto            pla
:z               lda   #0
                 rts

* ZmWrite - voice ZmX/2 gets frequency ZmFo, volume step ZmStepN and the
* wave ZmKindN (page, from $8000). Only what changed is written once the
* oscillator runs.
ZmWrite          php
                 sei
                 ldx   ZmX
                 lda   MusOscT,x
                 sta   MusOsc
                 lda   ZmFo
                 and   #$00FF
                 pha
                 lda   MusOsc
                 tax
                 pla
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$0020
                 tax
                 lda   ZmFo
                 xba
                 and   #$00FF
                 jsr   DocWr
                 lda   ZmStepN
                 jsr   ZmVolOf
                 pha
                 lda   MusOsc
                 clc
                 adc   #$0040
                 tax
                 pla
                 jsr   DocWr
                 ldx   ZmX
                 lda   ZmRun,x
                 beq   :parti
                 lda   ZmKind,x             ; same wave: nothing else to do
                 cmp   ZmKindN
                 bne   :onda
                 plp
                 rts
:parti           anop
:onda            ldx   ZmX
                 lda   ZmKindN
                 sta   ZmKind,x
                 lda   MusOsc
                 clc
                 adc   #$0080
                 tax
                 lda   ZmKindN
                 clc
                 adc   #$0080
                 and   #$00FF
                 jsr   DocWr
                 lda   MusOsc
                 clc
                 adc   #$00C0
                 tax
                 lda   #0                   ; 256 bytes
                 ldy   ZmKindN
                 cpy   #6
                 bne   :non6
                 lda   #$08                 ; 512: the raw noise of pages 6-7
                 bra   :dimok
:non6            cpy   #8
                 bcc   :dimok
                 lda   #$18                 ; 2048 bytes
:dimok           jsr   DocWr
                 ldx   ZmX
                 lda   ZmRun,x
                 bne   :gia
                 lda   #1
                 sta   ZmRun,x
                 lda   MusOsc
                 clc
                 adc   #$00A0
                 tax
                 ldy   ZmX
                 lda   MusCtlT,y
                 jsr   DocWr
:gia             plp
                 rts

* The sound level changed (Apple-7/9, mute): the voices sounding now.
ZmApplyVol       inc   ZmLock
                 jsr   ZmApplyVol0
                 dec   ZmLock
                 rts

ZmApplyVol0      ldx   #0
:lp              lda   ZmRun,x
                 beq   :next
                 phx
                 lda   ZmStep,x
                 jsr   ZmVolOf
                 sta   ZmTmp
                 plx
                 phx
                 lda   MusOscT,x
                 clc
                 adc   #$0040
                 tax
                 lda   ZmTmp
                 jsr   DocWr
                 plx
:next            inx
                 inx
                 cpx   #8
                 bcc   :lp
                 ldx   #0
:ex              lda   ZxRun,x
                 beq   :nx
                 phx
                 lda   ZxStep,x
                 jsr   ZxVolOf
                 sta   ZmTmp
                 plx
                 phx
                 txa
                 lsr   a
                 clc
                 adc   #ZXBASE+$40
                 tax
                 lda   ZmTmp
                 jsr   DocWr
                 plx
:nx              inx
                 inx
                 cpx   #32
                 bcc   :ex
                 rts

*=======================================================================
* ReadAndClose - read ReadCount bytes into ReadBuf and close
*=======================================================================
* GS/OS answers "end of file" when more bytes are asked for than there
* are: that is normal, only the count that actually arrived matters.
ReadAndClose     lda   ZmOn                 ; while the disk works the score
                 beq   :leggi               ; does not tick: hold the DOC
                 lda   MusLoadDuck          ; silent, or the last notes drone
                 pha
                 jsr   MusDuck
                 jsr   :leggi
                 pla
                 bne   :resta               ; already ducked by a room load
                 stz   MusLoadDuck
                 jmp   MusApplyVol
:resta           rts
:leggi           jsl   $E100A8
                 dw    ReadGS
                 adrl  ReadParm
                 jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
                 rts

*=======================================================================
* The actors
*=======================================================================
* A V2 character is an assembly: up to sixteen "limbs", each with its
* own frames, and a table saying, for every direction and movement,
* which frame each limb uses and how far to shift it. Drawing starts
* from a fixed offset of (-72, -100), which is how the game keeps the
* character standing on its feet.
*=======================================================================
* SlotCostume - A = costume number. Returns X = slot*2 in the store,
*               loading it if it is not there yet. Carry set if it cannot.
*=======================================================================
SlotCostume      sta   CostWant
                 ldx   #0
:cerca           lda   CostNum,x
                 cmp   CostWant
                 bne   :avanti
                 brl   :trovato
:avanti          inx
                 inx
                 cpx   #NCOST*2
                 bcc   :cerca

* not there: load it over the oldest one
                 lda   CostWant
                 cmp   NumCos
                 bcc   :numok
                 brl   :male
:numok           asl   a
                 tax
                 lda   CosOffs,x
                 sta   ScrOff
                 bne   :offok
                 brl   :male
:offok           cmp   #$FFFF
                 bne   :offok2
                 brl   :male
:offok2          ldx   CostWant
                 sep   #$20
                 mx    %10
                 lda   CosRoom,x
                 sta   FileNo
                 rep   #$20
                 mx    %00
                 lda   FileNo
                 and   #$00FF
                 sta   FileNo

                 lda   CostNext
                 sta   CostSlot
                 clc
                 adc   #2
                 cmp   #NCOST*2
                 bcc   :giro
                 lda   #0
:giro            sta   CostNext

                 lda   CostSlot             ; slot * COSTLEN (8192)
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a                    ; (slot*2)<<12 = slot*8192
                 sta   CostOff
                 clc
                 adc   zpCost
                 sta   DestLo
                 lda   zpCost+2
                 adc   #0
                 sta   DestHi
                 lda   #COSTLEN
                 sta   DestMax
                 jsr   CCAzzera             ; this slot gets new bytes: the cel cache forgets
                 jsr   LoadResIn
                 bcc   :caricato
                 brl   :male
:caricato        anop
* Zak costume 31: stock LFL leaves the pointing cel's armpit hollow
* (cols 7-14, rows 16-18). Patch the RAM copy after decipher so the
* fix lands even when SFGet pointed at an unpatched ZakEnh folder.
                 lda   IsZak
                 beq   :segnato
                 lda   CostWant
                 cmp   #31
                 bne   :segnato
                 jsr   PatchCost31Arm
:segnato         ldx   CostSlot
                 lda   CostWant
                 sta   CostNum,x
                 clc
                 rts
:trovato         clc
                 rts
:male            sec
                 rts

* PatchCost31Arm - overwrite cel +104 in the buffer at zpStr (just
* loaded). Cel31Arm lives with the other tables; keep this stub short
* so SlotCostume's bcs :male still fits in a branch.
CEL31ARM_OFF     =     104
CEL31ARM_LEN     =     141
PatchCost31Arm   ldx   #0
                 ldy   #CEL31ARM_OFF
                 sep   #$20
                 mx    %10
:lp              lda   Cel31Arm,x
                 sta   [zpStr],y
                 inx
                 iny
                 cpx   #CEL31ARM_LEN
                 bcc   :lp
                 rep   #$20
                 mx    %00
                 rts

*=======================================================================
* BaseCostume - X = slot*2, points zpStr at the costume
*=======================================================================
BaseCostume      txa
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a                    ; (slot*2)<<12 = slot*8192
                 clc
                 adc   zpCost
                 sta   zpStr
                 lda   zpCost+2
                 adc   #0
                 sta   zpStr+2
                 rts

*=======================================================================
* The state of the limbs
*=======================================================================
* A V2 animation does not describe the whole character: it names only
* the limbs that change. The head, for instance, is placed by frame 2
* (the starting one) and that is all; the walking and standing frames
* touch only legs, torso and arms. So the state has to be kept on the
* actor, one limb at a time, and updated piecemeal. Drawing the
* "standing" frame directly gives a character with no head.
*
* For every limb we keep where it sits in the command list (CostPos),
* the slice of the list that belongs to it (CostStart/CostEnd) and which
* animation it came from (CostFrm, needed when the actor turns round).
* CostPos is $FFFF when the limb is off.
*=======================================================================
* LimbOff - X = the slot of limb LimbNo of actor ActIdx
*=======================================================================
LimbOff          lda   ActIdx               ; actor*2 -> actor*32
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   LimbNo
                 adc   LimbNo
                 tax
                 rts

*=======================================================================
* ResetLimbs - every limb off
*=======================================================================
ResetLimbs       stz   LimbNo
:lp              jsr   LimbOff
                 lda   #$FFFF
                 sta   CostPos,x
                 sta   CostFrm,x
                 stz   CostStart,x
                 stz   CostEnd,x
                 inc   LimbNo
                 lda   LimbNo
                 cmp   #16
                 bcc   :lp
                 ldx   ActIdx
                 stz   CostStop,x
                 rts

*=======================================================================
* CostDecode - A = frame. Updates the limbs that animation names,
*              leaving the others alone.
*=======================================================================
CostDecode       sta   DecFrame
                 rep   #$30
                 mx    %00
                 ldx   ActIdx
                 lda   ActCost,x
                 bne   :c_e
                 rts
:c_e             jsr   SlotCostume
                 bcc   :ok
                 rts
:ok              jsr   BaseCostume

                 ldy   #4
                 lda   [zpStr],y
                 and   #$00FF
                 sta   NAnim
                 ldy   #7
                 lda   [zpStr],y
                 sta   CmdOff

                 lda   DecFrame             ; facing plus four times the
                 asl   a                    ; frame
                 asl   a
                 ldx   ActIdx
                 clc
                 adc   ActFace,x
                 sta   AnimNo
                 cmp   NAnim                ; NAnim is a count: 0..NAnim-1
                 bcc   :dentro
                 rts
:dentro          asl   a
                 clc
                 adc   #41
                 tay
                 lda   [zpStr],y
                 bne   :c_anim
                 rts
:c_anim          sta   AnimPtr

                 ldy   AnimPtr
                 lda   [zpStr],y
                 sta   LimbMask
                 inc   AnimPtr
                 inc   AnimPtr
                 stz   LimbNo

:arto            lda   LimbMask
                 and   #$8000
                 bne   :attivo
                 brl   :avanti
:attivo          ldy   AnimPtr
                 lda   [zpStr],y
                 and   #$00FF
                 inc   AnimPtr
                 cmp   #$00FF               ; off: here the extra byte does not
                 bne   :acceso              ; there
                 brl   :spegni
:acceso          anop
                 sta   LimbJ
                 ldy   AnimPtr
                 lda   [zpStr],y
                 and   #$00FF
                 inc   AnimPtr
                 sta   LimbExtra

                 lda   CmdOff               ; $79 and $7A do not draw:
                 clc                        ; stop and restart the limb
                 adc   LimbJ
                 tay
                 lda   [zpStr],y
                 and   #$00FF
                 cmp   #$007A
                 beq   :riparti
                 cmp   #$0079
                 beq   :ferma

                 jsr   LimbOff
                 lda   LimbJ
                 sta   CostStart,x
                 sta   CostPos,x
                 lda   LimbExtra
                 and   #$007F
                 clc
                 adc   LimbJ
                 sta   CostEnd,x
                 lda   LimbExtra
                 and   #$0080
                 beq   :nociclo
                 lda   CostPos,x
                 ora   #$8000               ; the high bit means "loop"
                 sta   CostPos,x
:nociclo         lda   AnimNo
                 sta   CostFrm,x
                 bra   :avanti

:spegni          jsr   LimbOff
                 lda   #$FFFF
                 sta   CostPos,x
                 stz   CostStart,x
                 lda   AnimNo
                 sta   CostFrm,x
                 bra   :avanti

:ferma           jsr   BitArto
                 ldx   ActIdx
                 ora   CostStop,x
                 sta   CostStop,x
                 bra   :avanti
:riparti         jsr   BitArto
                 eor   #$FFFF
                 ldx   ActIdx
                 and   CostStop,x
                 sta   CostStop,x

:avanti          lda   LimbMask
                 asl   a
                 sta   LimbMask
                 beq   :fine
                 inc   LimbNo
                 lda   LimbNo
                 cmp   #16
                 bcs   :fine
                 brl   :arto
:fine            rts

*=======================================================================
* BitArto - A = the bit of limb LimbNo
*=======================================================================
BitArto          lda   #1
                 ldy   LimbNo
                 beq   :fine
:lp              asl   a
                 dey
                 bne   :lp
:fine            rts

*=======================================================================
* StartAnim - A = frame: decode it and remember it
*=======================================================================
* Changing animation or facing changes the picture, so it has to be
* flagged: since ActDirty is raised only on real changes, without this
* the turn never reached the screen.
StartAnim        pha
                 jsr   CostDecode
                 pla
                 ldx   ActIdx
                 sta   ActFrame,x
                 jmp   SegnaAttore

*=======================================================================
* SetFacing - A = facing (0 left, 1 right, 2 front, 3 back)
*=======================================================================
* Turning means redoing every limb with the same animation as before but
* the new facing.
SetFacing        ldx   ActIdx
                 cmp   ActFace,x
                 bne   :cambia
                 rts
* CostDecode walks LimbNo itself, so this loop has its own counter.
* Each limb may come from a different chore (head vs walk). Calling
* StartAnim once per limb re-decoded the same chore up to sixteen times;
* we remember which frame numbers we have already applied.
:cambia          sta   ActFace,x
                 jsr   SegnaAttore
                 ldx   #62
                 lda   #0
:clr             sta   AnimSeen,x
                 dex
                 dex
                 bpl   :clr
                 stz   SetLimb
:lp              lda   SetLimb
                 sta   LimbNo
                 jsr   LimbOff
                 lda   CostFrm,x
                 cmp   #$FFFF
                 beq   :avanti
                 lsr   a                    ; the facing was in the two bits
                 lsr   a                    ; low: the frame is left
                 sta   DecFrame
                 cmp   #64
                 bcs   :ridecod             ; rare: no room in the seen table
                 tax
                 sep   #$20
                 mx    %10
                 lda   AnimSeen,x
                 bne   :gia8
                 lda   #1
                 sta   AnimSeen,x
                 rep   #$20
                 mx    %00
                 lda   DecFrame
                 jsr   CostDecode
                 bra   :avanti
:gia8            rep   #$20
                 mx    %00
                 bra   :avanti
:ridecod         jsr   CostDecode
:avanti          inc   SetLimb
                 lda   SetLimb
                 cmp   #16
                 bcc   :lp
                 rts

*=======================================================================
* ShowActor - the character comes on stage
*=======================================================================
* Three passes, in the original's order: standing, then the head, then
* the mouth closed. Each adds its limbs to the ones already placed.
ShowActor        lda   IsZak
                 bne   :zak
                 jsr   ResetLimbs
                 ldx   ActIdx
                 lda   ActFace,x            ; anyone who never turned
                 bne   :hagia               ; looks forward
                 lda   #2
                 sta   ActFace,x
:hagia           jsr   PosaSuScena
                 bra   :vis
* Coming on stage is the one moment the limbs are cleared, and the one
* place all three poses are laid down: showActor in the original clears
* the costume and then runs the standing frame, the init frame and the
* mouth-closed frame, which in V2 are chores 1, 2 and 4. Without the
* clearing a chore lit in another room follows the character about - the
* Caponian clerk kept the hat of his phone-company disguise into the
* aliens' room.
:zak             jsr   ApplicaPalCost
                 jsr   ResetLimbs
                 jsr   PosaSuScena
                 jsr   AssegnaCasella
:vis             ldx   ActIdx
                 lda   #1
                 sta   ActVis,x
                 lda   ActX,x
                 sta   ActOldX,x
                 lda   ActY,x
                 sta   ActOldY,x
                 rts

* Standing still is the standing chore and nothing else, which is what
* the original does when a walk ends: startAnimActor(_standFrame), and
* in V2 the standing frame is chore 1. Laying the other two down as well
* is what rubbed out the Caponian clerk's disguise: the game lights it
* once with animateActor 24, chore 6, which draws limbs 1 to 6, and
* chores 2 and 4 cover limbs 3 and 4 between them. Chore 1 touches only
* 1, 2, 5 and 6, so what the disguise put on the other two stays.
FermaPose        lda   #1
                 jmp   StartAnim

* The three poses of coming on stage: standing, the init frame, the
* mouth closed. Only ShowActor, and only after the limbs are cleared.
PosaSuScena      lda   #1
                 jsr   StartAnim
                 lda   #2
                 jsr   StartAnim
                 lda   #4
                 jmp   StartAnim

* actorOps Color: costume colour index -> the colour that is drawn.
* V2 (both games) starts from identity 0..15, then Color(index, colour)
* writes ActPal[index]=colour. DrawPal is that table plus the two
ResetPalUno      lda   ActIdx               ; identity 0..15 for one actor
                 asl   a
                 asl   a
                 asl   a
                 tax
                 ldy   #0
                 sep   #$20
                 mx    %10
:b               tya
                 sta   ActPal,x
                 inx
                 iny
                 cpy   #16
                 bcc   :b
                 rep   #$20
                 mx    %00
                 rts

PreparaPalAttore lda   ActIdx
                 asl   a
                 asl   a
                 asl   a
                 tax
                 ldy   #0
                 sep   #$20
                 mx    %10
:c               lda   ActPal,x
                 sta   DrawPal,y
                 inx
                 iny
                 cpy   #16
                 bcc   :c
                 lda   #12                  ; V2 EGA: colour 12 is always skin
                 sta   DrawPal+12
                 ldy   #6
                 lda   [zpStr],y            ; costume colour byte: that
                 and   #$0F                 ; index is drawn as palette[0]
                 tay
                 lda   DrawPal
                 sta   DrawPal,y
                 rep   #$20
                 mx    %00
                 rts

PalettaAttori    stz   ActIdx
:lp              jsr   ResetPalUno
                 lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :lp
* Zak's own colours are the boot script's: Color(9,0) and Color(14,0)
* for the opening (the boss's office, the titles), Color(9,9) and
* Color(14,14) before "Later that night": the pyjamas in the dream are
* blue, as on the Amiga and in ScummVM. They used to be forced black here
* and in ApplicaPalCost on every frame, which threw the second pair away.
                 rts

* Costume colours that the scripts only remap on one actor, or that
* vanish into the background (dream cloud, office carpet).
ApplicaPalCost   lda   IsZak
                 bne   :c_e
                 rts
:c_e             ldx   ActIdx
                 lda   ActElev,x
                 sta   TmpW2                ; 0: pointing alien, else the hat
                 lda   ActCost,x
                 sta   TmpW
                 txa
                 asl   a
                 asl   a
                 asl   a
                 tax
                 sep   #$20
                 mx    %10
                 lda   TmpW
                 cmp   #32
                 bne   :n32
                 lda   #0
                 sta   ActPal+1,x
                 sta   ActPal+9,x
                 sta   ActPal+14,x
                 bra   :zak1
:n32             cmp   #28              ; the two aliens: the suit is
                 beq   :nero28              ; colour 1 (and 6). DOS paints
                 cmp   #31                  ; both suits black. Leave 4,
                 bne   :zak1                ; 12 and 14: tie, cuff, skin.
* Costume 31 (flying hat): colour 1 = glasses band + stems. DOS paints
* it black (palette 0 is still drawn — file-0 alone is transparent).
* Keep pal[6]=6 (brim shading).
                 lda   #0
                 sta   ActPal+1,x
                 lda   #6
                 sta   ActPal+6,x
                 lda   #9
                 sta   ActPal+9,x
                 lda   #8
                 sta   ActPal+8,x
                 bra   :zak1
:nero28          lda   #0
                 sta   ActPal+1,x
                 sta   ActPal+6,x
:zak1            anop
:8ok             rep   #$20
                 mx    %00
                 rts

*=======================================================================
* MostraAttori - assemble whoever is in this room
*=======================================================================
* This has to happen as soon as the room is ready, BEFORE the scripts
* speak. Left until drawing time, ShowActor arrives after the animation
* the script has just asked for and wipes it: that is how the meteor
* stayed frozen on the crash picture.
MostraAttori     lda   ActIdx
                 pha
                 stz   ActIdx
:lp              ldx   ActIdx
                 lda   ActCost,x
                 beq   :prossimo
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :prossimo
                 lda   ActVis,x
                 bne   :prossimo
                 jsr   ShowActor
:prossimo        lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :lp
                 pla
                 sta   ActIdx
                 rts

*=======================================================================
* MostraUno - assemble actor ActNo if it is here and not assembled yet
*=======================================================================
MostraUno        lda   RoomH
                 beq   :fine
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fine
                 lda   ActVis,x
                 bne   :fine
                 lda   ActIdx
                 pha
                 stx   ActIdx
                 jsr   ShowActor
                 pla
                 sta   ActIdx
:fine            rts

*=======================================================================
* DrawActors - the characters that are in this room
*=======================================================================
* V2 paints back to front by feet Y. Drawing in actor-number order left
* Sandy stuck on top of Dr Fred in the intro: he walked "behind" her.
DrawActors       lda   RoomH
                 bne   :c_e
                 rts
:c_e             stz   DrawSoloSporco
                 jsr   RiempiOrdine
                 jsr   OrdinaPerY
                 jmp   DisegnaOrdine

DrawAttoriSporchi lda  RoomH
                 bne   :c_e
                 rts
:c_e             lda   #1
                 sta   DrawSoloSporco
                 jsr   RiempiOrdine
                 jsr   OrdinaPerY
                 jmp   DisegnaOrdine

RiempiOrdine     stz   ActNOrd
                 ldx   #0
:lp              lda   ActCost,x
                 beq   :n
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :n
                 lda   ActVis,x
                 beq   :n
                 lda   DrawSoloSporco
                 beq   :add
                 lda   ActSporco,x
                 beq   :n
:add             ldy   ActNOrd
                 txa
                 sta   ActOrd,y
                 iny
                 iny
                 sty   ActNOrd
:n               inx
                 inx
                 cpx   #NACT*2
                 bcc   :lp
                 rts

* Insertion sort: smaller ActY first (further away), then actor number.
OrdinaPerY       lda   ActNOrd
                 cmp   #4
                 bcc   :fine
                 lda   #2
                 sta   OrdI
:outer           ldx   OrdI
                 lda   ActOrd,x
                 sta   OrdAct
                 tax
                 lda   ActY,x
                 sta   OrdY
                 lda   OrdI
                 sta   OrdJ
:inner           lda   OrdJ
                 beq   :place
                 tax
                 sec
                 sbc   #2
                 tay
                 lda   ActOrd,y
                 sta   OrdTmp
                 tax
                 lda   ActY,x
                 cmp   OrdY
                 beq   :place
                 bcc   :place
                 lda   OrdTmp
                 ldx   OrdJ
                 sta   ActOrd,x
                 sty   OrdJ
                 bra   :inner
:place           lda   OrdAct
                 ldx   OrdJ
                 sta   ActOrd,x
                 lda   OrdI
                 clc
                 adc   #2
                 sta   OrdI
                 cmp   ActNOrd
                 bcc   :outer
:fine            rts

DisegnaOrdine    ldx   #0
:lp              cpx   ActNOrd
                 bcs   :fine
                 lda   ActOrd,x
                 sta   ActIdx
                 phx
                 jsr   DrawActor
                 plx
                 inx
                 inx
                 bra   :lp
:fine            rts

*=======================================================================
* DrawActor - one character, limb by limb
*=======================================================================
* The walk box the actor stands on says whether any of the background
* passes in front of him: that is the box's mask byte, and it holds for
* the whole drawing.
DrawActor        rep   #$30
                 mx    %00
                 jsr   ApplicaPalCost
                 stz   MascAtt
                 stz   TvSoftMask
                 lda   NumBox
                 bne   :cisono
                 brl   :senza
:cisono          anop
* Zak room 49's box is the whole cloud with mask 3. Zak (costume
* 30) stands on the ground: without the mask he is drawn in front
* of the cross. Costume 31 (pointing alien and flying hat) must
* not use that plane: it ate the arm, and the same mask punched
* a black hole in the hat.
                 lda   IsZak
                 beq   :conmask
                 lda   CurRoom
                 cmp   #49
                 bne   :conmask
                 ldx   ActIdx
                 lda   ActCost,x
                 and   #$00FF
                 cmp   #31
                 bne   :conmask
                 brl   :senza
:conmask         lda   #1
                 sta   BoxLockOk
                 ldx   ActIdx
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 lda   IsZak
                 beq   :mmfoot
* Prefer ActBox when the feet are still inside it. Room 3 stairs box 0
* (mask 3) overlaps box 1 by one Y of slack: CasellaDelPunto alone kept
* mask 3 on the bottom step and left a doorway trail while walking down.
                 lda   ActBox,x
                 cmp   #$FFFF
                 beq   :mmfoot
                 cmp   NumBox
                 bcs   :mmfoot
                 jsr   DentroCasella
                 bcs   :mmfoot
                 ldx   ActIdx
                 lda   ActBox,x
                 bra   :gottmp
:mmfoot          jsr   CasellaDelPunto
:gottmp          stz   BoxLockOk
                 sta   TmpW
                 cmp   #$FFFF
                 bne   :trovata
                 ldx   ActIdx
                 lda   ActBox,x
                 bra   :hobox
* Living-room TV (room 2, locked box 4): Annie and Melissa (spacesuit)
* are putActor'd there and must keep mask 3. Zak walking past must NOT
* pick up that box from underfoot or he is drawn inside the set.
:trovata         lda   IsZak
                 beq   :usatmp
                 lda   CurRoom
                 cmp   #2
                 bne   :usatmp
                 ldx   ActIdx
                 lda   ActBox,x
                 cmp   #4
                 beq   :intv                ; stored TV box wins
                 lda   TmpW
                 cmp   #4
                 bne   :usatmp
                 lda   ActBox,x             ; underfoot is TV, actor is not
                 cmp   NumBox
                 bcc   :hobox
                 lda   #0
                 bra   :hobox
:intv                             lda   #4
                 jsr   CasellaN             ; glass = objs 114-116 @ (120,32)
                 lda   #28                  ; 64x32; hood peeks at ~y30
                 sta   TvSoftY1
                 lda   #64                  ; screen bottom (was 72: overdraw
                 sta   TvSoftY2             ; on the silver TV lip)
* CelPx is room space; do NOT add ScrollX.
                 lda   #112                 ; 120-8 slack
                 sta   TvSoftX1
                 lda   #192                 ; 120+64+8 slack
                 sta   TvSoftX2
                 lda   #1
                 sta   TvSoftMask
                 lda   #4
                 bra   :hobox
:usatmp          lda   TmpW
:hobox           sta   TmpW                 ; keep box number
* The box says whether the background covers this character. Stepping
* through a door or a window he is outside every box for a frame or two,
* and losing the box must not be read as "nothing covers him": the baker
* going back in through his window flashed over the bakery door that is
* supposed to hide him. Keep the mask he had until he stands somewhere
* again. ScummVM does the same by never letting a walkbox go invalid.
:domask          lda   TmpW
                 cmp   NumBox
                 bcc   :boxbuona
                 ldx   ActIdx
                 lda   ActMasc,x
                 sta   MascAtt
                 bra   :senza
:boxbuona        jsr   MascheraCasella
                 sta   MascAtt
                 ldx   ActIdx
                 sta   ActMasc,x

:senza           ldx   ActIdx
                 lda   ActCost,x
                 jsr   SlotCostume
                 bcc   :ok
                 rts
:ok              jsr   BaseCostume          ; zpStr = start of the costume
                 jsr   PreparaPalAttore
                 jsr   PreparaCelPal
                 ldy   #7
                 lda   [zpStr],y
                 sta   CmdOff               ; the animation commands

* In V2 the right-facing direction has no artwork of its own: it is the
* left one mirrored. The engine always draws mirrored, except when the
* character looks left and the costume does not say otherwise.
                 lda   #1
                 sta   MirrorOn
                 ldx   ActIdx
                 lda   ActFace,x
                 bne   :specchia
                 ldy   #5
                 lda   [zpStr],y
                 and   #$0080
                 bne   :specchia
                 stz   MirrorOn
:specchia        anop

                 lda   #$7FFF               ; the measurement starts empty
                 sta   SprX1
                 sta   SprY1
                 lda   #0
                 sta   SprX2
                 sta   SprY2

                 lda   #XMOVE0
                 sta   XMove
                 lda   #YMOVE0
                 sta   YMove
                 stz   LimbNo

:arto            jsr   LimbOff
                 lda   CostPos,x
                 cmp   #$FFFF               ; limb off
                 beq   :avanti
                 and   #$7FFF
                 sta   LimbJ
                 jsr   BitArto              ; limb stopped by a $79
                 ldx   ActIdx
                 and   CostStop,x
                 bne   :avanti

                 lda   CmdOff
                 clc
                 adc   LimbJ
                 tay
                 lda   [zpStr],y
                 and   #$007F
                 cmp   #$007B               ; nothing to draw
                 beq   :avanti
                 sta   LimbCmd
                 jsr   DrawLimb

:avanti          inc   LimbNo
                 lda   LimbNo
                 cmp   #16
                 bcc   :arto

* the measured box, clipped to the room
                 ldx   ActIdx
                 lda   SprX1
                 bpl   :x1ok
                 lda   #0
:x1ok            and   #$FFFC
                 sta   ActBX1,x
                 lda   SprY1
                 bpl   :y1ok
                 lda   #0
:y1ok            sta   ActBY1,x
                 lda   SprX2
                 bmi   :vuoto
                 clc
                 adc   #3
                 and   #$FFFC
                 cmp   RoomW
                 bcc   :x2ok
                 lda   RoomW
:x2ok            sta   ActBX2,x
                 lda   SprY2
                 cmp   RoomH
                 bcc   :y2ok
                 lda   RoomH
:y2ok            cmp   #ROOMROWS
                 bcc   :y2ok2
                 lda   #ROOMROWS
:y2ok2           sta   ActBY2,x
                 rts
:vuoto           stz   ActBX1,x             ; it has drawn nothing
                 stz   ActBY1,x
                 stz   ActBX2,x
                 stz   ActBY2,x
                 rts

*=======================================================================
* DrawLimb - the picture of one limb, with its offsets
*=======================================================================
DrawLimb         lda   LimbNo               ; where its frames are
                 asl   a
                 clc
                 adc   #9
                 tay
                 lda   [zpStr],y
                 sta   FramePtr
                 bne   :c_eframe
                 rts
:c_eframe        lda   LimbCmd
                 asl   a
                 clc
                 adc   FramePtr
                 tay
                 lda   [zpStr],y
                 sta   CelPtr

                 lda   CelPtr               ; a frame table that landed on
                 cmp   #12                  ; the header is not a picture
                 bcs   :c_eptr
                 rts
:c_eptr          cmp   #COSTLEN-12          ; nor is one past the slot
                 bcc   :c_eslot
                 rts
:c_eslot         ldy   CelPtr               ; sizes and offsets
                 lda   [zpStr],y
                 sta   CelW
                 bne   :c_ew
                 rts
:c_ew            cmp   #80                  ; a garbled limb is 200+ wide and
                 bcc   :c_ewok              ; paints the room with the costume
                 rts
:c_ewok          ldy   CelPtr
                 iny
                 iny
                 lda   [zpStr],y
                 sta   CelH
                 bne   :c_eh
                 rts
:c_eh            cmp   #100
                 bcc   :alta
                 rts
:alta            anop
                 ldy   CelPtr
                 iny
                 iny
                 iny
                 iny
                 lda   [zpStr],y
                 clc
                 adc   XMove
                 sta   CelX
                 ldy   CelPtr
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpStr],y
                 clc
                 adc   YMove
                 sta   CelY
                 ldy   CelPtr
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpStr],y
                 clc
                 adc   XMove
                 sta   XMove
                 ldy   CelPtr
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpStr],y
                 sta   TmpW
                 lda   YMove
                 sec
                 sbc   TmpW
                 sta   YMove

* Where it lands on screen. The scripts count x in steps of eight and y
* in steps of two: that is the V2 scale. Without mirroring the piece
* sits to the left of the anchor instead of to the right.
* The anchor is the actor's x times eight, plus one strip: V2 draws the
* costume a strip to the right of the position the scripts walk to, and
* two strips when the character looks left (facing 270, our face 0).
* ScummVM does the same in Actor_v2::prepareDrawActorCostume and admits
* it does not know why either. The proof it belongs here is the baker in
* room 3: the script parks him at x 18 and the wall mask starts at room
* x 141, so without the strip his left arm lands at 136 and five columns
* of him stick out beside the bakery window. The test is the face, not
* the mirror flag, because a costume can force mirroring on its own.
                 ldx   ActIdx
                 lda   ActX,x
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   #8
                 ldy   ActFace,x
                 bne   :ancora
                 clc
                 adc   #8
:ancora          sta   TmpW
                 ldy   MirrorOn
                 beq   :arovescio
                 clc
                 adc   CelX
                 sta   CelX
                 bra   :messax
:arovescio       sec
                 sbc   CelX
                 sec
                 sbc   CelW
                 sta   CelX
:messax          anop
                 lda   ActY,x
                 asl   a
                 pha
                 lda   IsZak
                 bne   :elev
                 pla
                 clc
                 adc   CelY
                 sta   CelY
                 bra   :gy
:elev            pla
                 sec
                 sbc   ActElev,x            ; setActorElevation, in pixels
                 clc
                 adc   CelY
                 sta   CelY
:gy              anop
* Grow the sprite's box by this piece. Clip to zero before comparing:
* that way every number is positive and the comparison need not care
* about signs (with cmp and bpl a piece left of the edge gave the
* opposite answer, and left rubbish on screen).
                 lda   CelX
                 bpl   :sx0
                 lda   #0
:sx0             cmp   SprX1
                 bcs   :nonpiusx
                 sta   SprX1
:nonpiusx        lda   CelY
                 bpl   :su0
                 lda   #0
:su0             cmp   SprY1
                 bcs   :nonpiusu
                 sta   SprY1
:nonpiusu        lda   CelX
                 clc
                 adc   CelW
                 bpl   :dx0
                 lda   #0
:dx0             cmp   SprX2
                 bcc   :nonpiudx
                 sta   SprX2
:nonpiudx        lda   CelY
                 clc
                 adc   CelH
                 bpl   :giu0
                 lda   #0
:giu0            cmp   SprY2
                 bcc   :nonpiugiu
                 sta   SprY2
:nonpiugiu       anop

                 lda   CelPtr
                 clc
                 adc   #12
                 sta   CelSrc
* Zak costume 31 is the flying hat only (dream). Side view is 20x22:
* colour-1 glasses band on the crown (keep) + thin stems below the brim.
* The cel's row 15 is a solid colour-1 bar that reads as a black blob and
* swallows the stems — HatClip+HatRowSkip punch only that band (and any
* leftover gap fill), never the crown band on rows 9-11.
* Front/back hat is 18x22 (chin scrap only). Tiny 4x2 crumbs are dropped.
                 stz   HatClip
                 lda   IsZak
                 beq   :paint
                 ldx   ActIdx
                 lda   ActCost,x
                 and   #$00FF
                 cmp   #31
                 bne   :paint
                 lda   CelW
                 cmp   #20
                 beq   :w20
                 cmp   #18
                 beq   :cappello
                 lda   CelH                 ; 4x2 crumbs only
                 cmp   #3
                 bcs   :paint
                 rts
:w20             ldx   ActIdx               ; side face: clip stem-blob bar
                 lda   ActFace,x
                 cmp   #2
                 bcs   :paint
                 lda   #1
                 sta   HatClip
                 bra   :paint
:cappello        lda   #1                   ; 18x22: chin scrap via HatRowSkip
                 sta   HatClip
:paint           jsr   PaintCel
                 stz   HatClip
                 rts

*=======================================================================
* PaintCel - the compressed picture, column by column
*=======================================================================
* Same scheme as the backgrounds but with colour and run length in the
* same byte, and with colour zero meaning "transparent".
* The pending run must be cleared: it lasts to the end of the cel, no
* further.
* Two ways to write the same picture. PaintCelDue is the one that pairs
* the columns up and stores whole bytes; the old column-at-a-time path
* stays for the two cels that need a per-pixel decision - the flying hat
* and the television glass - and for proving the new one draws exactly
* the same thing (PaintUno forces it from a test).
PaintCel         lda   PaintUno
                 bne   PaintCelUno
                 lda   HatClip
                 bne   PaintCelUno
                 lda   TvSoftMask
                 bne   PaintCelUno
                 brl   PaintCelDue

PaintCelUno      stz   CelCol
                 stz   CelRun
                 lda   Vars+VO_LIGHTS
                 and   #8
                 sta   CelLit
:colonna         lda   MirrorOn
                 bne   :dritto
                 lda   CelW                 ; mirrored: the last column
                 sec                        ; of the drawing comes first
                 sbc   CelCol
                 dec   a
                 bra   :sommo
:dritto          lda   CelCol
:sommo           clc
                 adc   CelX
                 sta   CelPx                ; column on the screen
                 stz   CelRow

:pixel           lda   CelRun
                 bne   :dentro
                 jsr   ProssimoRun

:dentro          lda   CelH
                 sec
                 sbc   CelRow
                 bne   :ceriga
                 brl   :finecol
:ceriga          sta   RunNow
                 lda   CelRun
                 cmp   RunNow
                 bcs   :cap
                 sta   RunNow
:cap             lda   CelRun
                 sec
                 sbc   RunNow
                 sta   CelRun

                 lda   CelSkip
                 beq   :opaco
                 bra   :trasp
:opaco           lda   MascAtt
                 bne   :lento
:veloce          lda   CelPx
                 bmi   :trasp
                 cmp   RoomW
                 bcs   :trasp
                 jsr   CelRunFast
                 bra   :dopo
:lento           jsr   CelRunMask
                 bra   :dopo
:trasp           lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
:dopo            lda   CelRow
                 cmp   CelH
                 bcs   :finecol
                 brl   :pixel

:finecol         inc   CelCol
                 lda   CelCol
                 cmp   CelW
                 bcs   :fine
                 brl   :colonna
:fine            rts

*=======================================================================
* ProssimoRun - the next run of the cel's stream
*=======================================================================
* Colour and length share a byte, and a length of zero means the length
* is in the byte after. Colour zero in the file is transparent, but
* actorOps Color may paint a real colour as zero (Zak's black suit), so
* what decides is where the zero came from, not the colour that comes
* out. Leaves CelColor remapped and dimmed, CelSkip and CelRun.
ProssimoRun      ldy   CelSrc
                 lda   [zpStr],y
                 and   #$00FF
                 inc   CelSrc
                 sta   TmpW
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$001E               ; the colour, as a word index
                 tax
                 lda   CelPal,x
                 sta   CelColor
                 cmp   #$FFFF
                 bne   :opaco
                 lda   #1
                 sta   CelSkip
                 bra   :lungo
:opaco           stz   CelSkip
:lungo           lda   TmpW
                 and   #$000F
                 sta   CelRun
                 bne   :fine
                 ldy   CelSrc               ; the length is in the next byte
                 lda   [zpStr],y
                 and   #$00FF
                 sta   CelRun
                 inc   CelSrc
:fine            rts

*=======================================================================
* PreparaCelPal - the sixteen colours of the file, ready to paint with
*=======================================================================
* The remap and the dimming are the same for every run of every cel this
* character is drawn with, so they are done once here instead of once a
* run. $FFFF is the file's colour zero: transparent. actorOps Color can
* paint a real colour as zero, and that one still comes out of DrawPal
* like any other - what decides is where the zero was written, not the
* colour that comes out.
PreparaCelPal    lda   Vars+VO_LIGHTS
                 and   #8
                 sta   CelLit
                 lda   #$FFFF
                 sta   CelPal
                 ldy   #1
                 ldx   #2
:lp              lda   CelLit
                 beq   :buio
                 lda   DrawPal,y
                 and   #$00FF
                 bra   :metti
:buio            lda   #8                   ; lights out: one dark colour
:metti           sta   CelPal,x
                 inx
                 inx
                 iny
                 cpy   #16
                 bcc   :lp
                 rts

*=======================================================================
* PaintCelDue - the cel written a whole byte at a time
*=======================================================================
* Two neighbouring screen columns share one byte, so a pair of them can
* be put down with a single store instead of the four read-modify-writes
* a pixel at a time costs. The two columns cannot be decoded side by
* side - one run of the file can end in one column and carry on into the
* next - so each is decoded on its own into a list of runs, and the two
* lists are then merged. Wherever a run of one overlaps a run of the
* other the byte is the same all the way down, which is what leaves the
* inner loop with nothing to do but store it.
* A column whose partner would fall in the other byte (the cel starts on
* an odd column, or it has an odd number of them) goes out on its own
* through the old per-run routines, and so does a pair that hangs over
* the edge of the room.
PaintCelDue      stz   CelRun
                 lda   Vars+VO_LIGHTS
                 and   #8
                 sta   CelLit
                 lda   RoomH
                 cmp   #ROOMROWS
                 bcc   :hok
                 lda   #ROOMROWS
:hok             sta   HMax
                 stz   StreamCol
* Whether the first column has to go out alone. Drawn the right way
* round the columns run left to right from CelX, so they pair up when
* CelX is even; mirrored they run right to left from the far end, and
* the first of a pair is then the odd one.
                 lda   MirrorOn
                 beq   :rovescio
                 lda   CelX
                 and   #1
                 bra   :messa
:rovescio        lda   CelX
                 clc
                 adc   CelW
                 dec   a
                 and   #1
                 eor   #1
:messa           sta   SolaPrima
                 jsr   CCInizio             ; in the cache: drawn from there
                 bcc   :ciclo
                 rts
:ciclo           lda   StreamCol
                 cmp   CelW
                 bcc   :c_e
                 jmp   CCFine
:c_e             stz   ListaOff
                 jsr   DecodeColonna
                 lda   StreamCol
                 jsr   XdiColonna
                 sta   XA
                 inc   StreamCol
                 lda   SolaPrima
                 beq   :coppia
                 stz   SolaPrima
                 jsr   CCRecSingle
                 stz   ListaOff
                 lda   XA
                 sta   SingX
                 jsr   BlitSingola
                 bra   :ciclo

:coppia          lda   StreamCol
                 cmp   CelW
                 bcc   :c_eseconda
                 jsr   CCRecSingle
                 stz   ListaOff             ; odd number of columns
                 lda   XA
                 sta   SingX
                 jsr   BlitSingola
                 jmp   CCFine
:c_eseconda      lda   #RUNUNO
                 sta   ListaOff
                 jsr   DecodeColonna
                 lda   StreamCol
                 jsr   XdiColonna
                 sta   XB
                 inc   StreamCol
* Which of the two is the left-hand pixel of the byte.
                 lda   MirrorOn
                 beq   :sxB
                 lda   XA
                 sta   PairX
                 stz   ListaSx
                 lda   #RUNUNO
                 sta   ListaDx
                 bra   :pronti
:sxB             lda   XB
                 sta   PairX
                 lda   #RUNUNO
                 sta   ListaSx
                 stz   ListaDx
:pronti          lda   PairX
                 bmi   :duesole
                 inc   a
                 cmp   RoomW
                 bcs   :duesole
                 jsr   CCRecPair
                 jsr   BlitCoppia
                 brl   :ciclo
:duesole         stz   CCRec                ; (never while recording: the cel is inside)
                 stz   ListaOff
                 lda   XA
                 sta   SingX
                 jsr   BlitSingola
                 lda   #RUNUNO
                 sta   ListaOff
                 lda   XB
                 sta   SingX
                 jsr   BlitSingola
                 brl   :ciclo

* XdiColonna - A holds a column of the file, out comes its screen column.
XdiColonna       sta   TmpW
                 lda   MirrorOn
                 bne   :dritto
                 lda   CelW                 ; mirrored: the last column of
                 sec                        ; the drawing comes first
                 sbc   TmpW
                 dec   a
                 sta   TmpW
:dritto          lda   TmpW
                 clc
                 adc   CelX
                 rts

*=======================================================================
* DecodeColonna - one column of the cel into a list of runs
*=======================================================================
* ListaOff says which of the two lists. A run that reaches the foot of
* the column is cut there and the rest of it is left in CelRun for the
* next column, exactly as the per-pixel path leaves it.
DecodeColonna    ldx   ListaOff             ; the list index stays in X
                 stz   RigaCol
:lp              lda   CelRun
                 bne   :c_e
* ProssimoRun, inlined and working through Y so that X can hold the list
* index for the whole column. Colour and length share a byte, a length of
* zero means the length is in the byte after, and the file's colour zero
* is transparent, which CelPal already carries as $FFFF.
                 ldy   CelSrc
                 lda   [zpStr],y
                 and   #$00FF
                 inc   CelSrc
                 sta   TmpW
                 lsr   a
                 lsr   a
                 lsr   a
                 and   #$001E
                 tay
                 lda   CelPal,y
                 sta   CelColor
                 lda   TmpW
                 and   #$000F
                 sta   CelRun
                 bne   :c_e
                 ldy   CelSrc
                 lda   [zpStr],y
                 and   #$00FF
                 sta   CelRun
                 inc   CelSrc
:c_e             lda   RigaCol
                 clc
                 adc   CelRun
                 cmp   CelH
                 bcc   :tutto
                 sec                      ; it reaches the foot of the
                 sbc   CelH               ; column: what is left of it
                 sta   CelRun             ; belongs to the next one
                 lda   CelH
                 bra   :metti
:tutto           stz   CelRun
:metti           sta   RigaCol
                 lda   CelColor
                 sta   RunCol,x
                 lda   RigaCol
                 sta   RunEnd,x
                 inx
                 inx
                 lda   RigaCol
                 cmp   CelH
                 bcc   :lp
                 lda   #$7FFF             ; a stop, in case the merge ever
                 sta   RunEnd,x           ; looks one past the end
                 lda   #$FFFF
                 sta   RunCol,x
                 rts

*=======================================================================
* The cel cache
*=======================================================================
* A walk repeats the same few cels, and two thirds of the time a cel
* takes went into reading its runs (DecodeColonna) and merging pairs of
* columns (CoppiaMerge); the stores are the small part. So the first time
* a cel is drawn, what those two produce is written down, step by step in
* the order they are drawn: a column on its own keeps its list of runs, a
* pair keeps its merged stretches (first row, row after the last, left
* colour shifted up, right colour; $FFFF where a side is transparent).
* The next time the cel comes round, those steps are replayed: the rows
* the room shows, the mask of what stands in front and the stores are the
* same routines as before.
*
* The key is the cel's address in the costume store, its width and
* height, which way round it is drawn, whether its first column pairs up,
* and the sixteen colours it is drawn in (lights and actor palette
* included). Loading any resource empties the cache, since a costume slot
* gets new bytes at the same address. A cel that does not fit inside the
* room goes the old way; so does everything with NoFast set.
*
* The block is a bank of its own: 256 buckets of 48 bytes (generation,
* where the steps are, the key), then the steps, allocated one after
* another until there is no room and everything starts again.
*
* Steps: a word, $01nn (column nn on its own) or $02nn (columns nn and
* nn+1), then a count, then 4 bytes a run or 8 bytes a stretch. A zero
* word ends the cel.
*=======================================================================
CCAlloca         stz   CCOn
                 PushLong #$FF00
                 PushWord #$C010            ; locked, fixed, inside one bank
                 jsr   GetBlock
                 bcc   :ok
                 PushLong #$8000
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :fine                ; no cache: everything as before
                 lda   #$8000-CCMARGINE
                 bra   :top
:ok              lda   #$FF00-CCMARGINE
:top             sta   CCTop
                 lda   BlockLo
                 sta   zpCC
                 lda   BlockHi
                 sta   zpCC+2
                 ldy   #0                   ; every bucket empty
                 lda   #0
:pul             sta   [zpCC],y
                 iny
                 iny
                 cpy   #CCDATA
                 bcc   :pul
                 stz   CCGen
                 lda   #1
                 sta   CCOn
                 jsr   CCReset
:fine            rts

* CCAzzera - forget every cel (a resource is being loaded)
CCAzzera         lda   CCOn
                 beq   CCRFine
CCReset          inc   CCGen
                 bne   :gen
                 inc   CCGen                ; 0 is what an empty bucket holds
:gen             lda   #CCDATA
                 sta   CCPtr
                 stz   CCRec
CCRFine          rts

*-----------------------------------------------------------------------
* CCInizio - at the start of PaintCelDue. Carry set: the cel came out of
* the cache and is drawn. Carry clear: draw it as usual (CCRec says
* whether to write it down on the way).
*-----------------------------------------------------------------------
CCInizio         stz   CCRec
                 lda   CCOn
                 bne   :c_e
:no              clc
                 rts
:c_e             lda   NoFast
                 bne   :no
                 lda   #0                   ; every column inside the room
                 jsr   XdiColonna
                 bmi   :no
                 cmp   RoomW
                 bcs   :no
                 lda   CelW
                 dec   a
                 jsr   XdiColonna
                 bmi   :no
                 cmp   RoomW
                 bcs   :no
                 lda   zpStr                ; the key
                 clc
                 adc   CelSrc
                 sta   CCKey
                 lda   zpStr+2
                 adc   #0
                 and   #$00FF
                 sta   CCKey+2
                 lda   CelW
                 sta   CCKey+4
                 lda   CelH
                 sta   CCKey+6
                 lda   MirrorOn
                 sta   CCKey+8
                 lda   SolaPrima
                 sta   CCKey+10
                 ldx   #0
:pal             lda   CelPal,x
                 sta   CCKey+12,x
                 inx
                 inx
                 cpx   #32
                 bcc   :pal
                 lda   CCKey                ; the bucket: a hash of the address
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   CCT
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 eor   CCT
                 eor   CelW
                 and   #CCNB-2              ; two buckets a set: a cel drawn
                 asl   a                    ; two ways (mirrored, another
                 asl   a                    ; palette) hashes to one place,
                 asl   a                    ; and with one bucket each threw
                 asl   a                    ; the other out every frame
                 sta   CCT
                 asl   a
                 clc
                 adc   CCT
                 sta   CCB
                 jsr   CCProva
                 bcs   :preso
                 lda   CCB
                 clc
                 adc   #48
                 jsr   CCProva
                 bcc   :manca
:preso           jsr   CCDisegna
                 sec
                 rts
:manca           ldy   CCB                  ; the first bucket's cel moves to
                 ldx   #48/2                ; the second, the new one goes
:sposta          lda   [zpCC],y             ; first
                 pha
                 tya
                 clc
                 adc   #48
                 tay
                 pla
                 sta   [zpCC],y
                 tya
                 sec
                 sbc   #48-2
                 tay
                 dex
                 bne   :sposta
                 lda   CCPtr                ; write it down this time
                 cmp   CCTop
                 bcc   :posto
                 jsr   CCReset
:posto           lda   CCPtr
                 sta   CCStart
                 sta   CCW
                 lda   #1
                 sta   CCRec
                 clc
                 rts

* CCProva - A = a bucket: carry set if it holds this cel (CCY = its steps)
CCProva          tay
                 lda   [zpCC],y
                 cmp   CCGen
                 bne   :no
                 iny
                 iny
                 lda   [zpCC],y
                 sta   CCY                  ; where its steps are
                 iny
                 iny
                 ldx   #0
:cfr             lda   [zpCC],y
                 cmp   CCKey,x
                 bne   :no
                 iny
                 iny
                 inx
                 inx
                 cpx   #44
                 bcc   :cfr
                 sec
                 rts
:no              clc
                 rts

* CCSpazio - carry set (and the recording given up) if a step might not fit
CCSpazio         lda   CCW
                 cmp   CCTop
                 bcc   :ok
                 stz   CCRec
                 sec
                 rts
:ok              clc
                 rts

*-----------------------------------------------------------------------
* CCRecSingle - the column just decoded into list 0 goes out on its own
*-----------------------------------------------------------------------
CCRecSingle      lda   CCRec
                 beq   :fine
                 jsr   CCSpazio
                 bcs   :fine
                 ldy   CCW
                 lda   StreamCol
                 dec   a
                 ora   #$0100
                 sta   [zpCC],y
                 iny
                 iny
                 sty   CCN
                 iny
                 iny
                 ldx   #0
:lp              lda   RunEnd,x
                 sta   [zpCC],y
                 iny
                 iny
                 lda   RunCol,x
                 sta   [zpCC],y
                 iny
                 iny
                 lda   RunEnd,x
                 inx
                 inx
                 cmp   CelH
                 bcc   :lp
                 sty   CCW
                 txa
                 lsr   a
                 ldy   CCN
                 sta   [zpCC],y
:fine            rts

*-----------------------------------------------------------------------
* CCRecPair - the pair about to go to BlitCoppia: its stretches over the
* whole height of the cel, the way CoppiaMerge walks them
*-----------------------------------------------------------------------
CCRecPair        lda   CCRec
                 bne   :c_e
                 rts
:c_e             jsr   CCSpazio
                 bcc   :ok
                 rts
:ok              ldy   CCW
                 lda   StreamCol
                 sec
                 sbc   #2
                 ora   #$0200
                 sta   [zpCC],y
                 iny
                 iny
                 sty   CCN
                 iny
                 iny
                 stz   CCT
                 stz   CCS
                 lda   ListaSx
                 sta   CCIx
                 lda   ListaDx
                 sta   CCIy
:lp              lda   CCS
                 cmp   CelH
                 bcc   :ancora
                 brl   :fatto
:ancora          ldx   CCIx
                 lda   RunEnd,x
                 ldx   CCIy
                 cmp   RunEnd,x
                 bcc   :min
                 lda   RunEnd,x
:min             sta   CCE
                 ldx   CCIx
                 lda   RunCol,x
                 cmp   #$FFFF
                 beq   :sxv
                 asl   a
                 asl   a
                 asl   a
                 asl   a
:sxv             sta   CCV1
                 ldx   CCIy
                 lda   RunCol,x
                 sta   CCV2
                 and   CCV1
                 cmp   #$FFFF
                 beq   :salta               ; both sides transparent
                 lda   CCS                  ; rows doubled, as RowOff counts
                 asl   a
                 sta   [zpCC],y
                 iny
                 iny
                 lda   CCE
                 asl   a
                 sta   [zpCC],y
                 iny
                 iny
                 lda   CCV1                 ; then the byte to store and how:
                 cmp   #$FFFF               ; 0 both pixels, 2 the left one,
                 beq   :solodx              ; 4 the right one
                 lda   CCV2
                 cmp   #$FFFF
                 beq   :solosx
                 ora   CCV1
                 ldx   #0
                 bra   :scrivi
:solosx          lda   CCV1
                 ldx   #2
                 bra   :scrivi
:solodx          lda   CCV2
                 ldx   #4
:scrivi          sta   [zpCC],y
                 iny
                 iny
                 txa
                 sta   [zpCC],y
                 iny
                 iny
                 inc   CCT
:salta           lda   CCE
                 sta   CCS
                 ldx   CCIx
                 cmp   RunEnd,x
                 bne   :n1
                 inx
                 inx
                 stx   CCIx
:n1              ldx   CCIy
                 cmp   RunEnd,x
                 beq   :n2
                 brl   :lp
:n2              inx
                 inx
                 stx   CCIy
                 brl   :lp
:fatto           sty   CCW
                 lda   CCT
                 ldy   CCN
                 sta   [zpCC],y
                 rts

*-----------------------------------------------------------------------
* CCFine - the cel is drawn: if it was written down, close it and file it
*-----------------------------------------------------------------------
CCFine           lda   CCRec
                 beq   :fine
                 stz   CCRec
                 ldy   CCW
                 lda   #0
                 sta   [zpCC],y
                 iny
                 iny
                 sty   CCPtr
                 ldy   CCB
                 lda   CCGen
                 sta   [zpCC],y
                 iny
                 iny
                 lda   CCStart
                 sta   [zpCC],y
                 iny
                 iny
                 ldx   #0
:k               lda   CCKey,x
                 sta   [zpCC],y
                 iny
                 iny
                 inx
                 inx
                 cpx   #44
                 bcc   :k
:fine            rts

*-----------------------------------------------------------------------
* CCDisegna - replay the steps at CCY
*-----------------------------------------------------------------------
CCDisegna        lda   CelW
                 sta   StreamCol            ; as the decoder would leave it
:step            ldy   CCY
                 lda   [zpCC],y
                 bne   :c_e
                 rts
:c_e             sta   CCT
                 and   #$00FF
                 sta   CCCol
                 iny
                 iny
                 lda   [zpCC],y
                 sta   CCN
                 iny
                 iny
                 sty   CCY
                 lda   CCT
                 cmp   #$0200
                 bcs   :coppia
                 ldx   #0                   ; a column on its own: its runs
:r               lda   [zpCC],y             ; back into list 0
                 sta   RunEnd,x
                 iny
                 iny
                 lda   [zpCC],y
                 sta   RunCol,x
                 iny
                 iny
                 inx
                 inx
                 dec   CCN
                 bne   :r
                 sty   CCY
                 stz   ListaOff
                 lda   CCCol
                 jsr   XdiColonna
                 sta   SingX
                 jsr   BlitSingola
                 bra   :step
:coppia          lda   CCCol
                 jsr   XdiColonna
                 sta   XA
                 lda   CCCol
                 inc   a
                 jsr   XdiColonna
                 sta   XB
                 lda   MirrorOn             ; which one is the left pixel,
                 beq   :b                   ; as PaintCelDue decides it
                 lda   XA
                 bra   :px
:b               lda   XB
:px              sta   PairX
                 jsr   CoppiaPrep
                 bcc   :tratti
                 lda   CCN                  ; none of its rows shows
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   CCY
                 sta   CCY
                 bra   :step
:tratti          lda   CCN
                 bne   :c_etratti
                 brl   :step
:c_etratti       lda   PairBits             ; nothing in front of him and no
                 bne   :t                   ; row cut off: the short way
                 lda   RigaLo
                 bne   :t
                 lda   RigaHi
                 cmp   CelH
                 bne   :t
                 jsr   CCVeloce
                 brl   :step
:t               ldy   CCY
                 lda   [zpCC],y
                 lsr   a
                 cmp   RigaLo
                 bcs   :s1
                 lda   RigaLo
:s1              sta   CCS
                 iny
                 iny
                 lda   [zpCC],y
                 lsr   a
                 cmp   RigaHi
                 bcc   :e1
                 lda   RigaHi
:e1              sta   CCE
                 iny
                 iny
                 lda   [zpCC],y             ; the byte and how (CCRecPair)
                 sta   ValPair
                 iny
                 iny
                 lda   [zpCC],y
                 iny
                 iny
                 sty   CCY
                 ldx   #$FFFF
                 stx   ValSx
                 stx   ValDx
                 cmp   #2
                 bcc   :dueval
                 beq   :unsx
                 lda   ValPair
                 sta   ValDx
                 bra   :valok
:unsx            lda   ValPair
                 sta   ValSx
                 bra   :valok
:dueval          lda   ValPair
                 and   #$00F0
                 sta   ValSx
                 lda   ValPair
                 and   #$000F
                 sta   ValDx
:valok
                 lda   CCE
                 cmp   CCS
                 beq   :nx
                 bcc   :nx
                 sec
                 sbc   CCS
                 sta   ContaR
                 lda   CCS
                 clc
                 adc   CelY
                 asl   a
                 sta   RigaIdx
                 lda   ValSx
                 cmp   #$FFFF
                 beq   :dx
                 lda   ValDx
                 cmp   #$FFFF
                 beq   :sx
                 ora   ValSx
                 sta   ValPair
                 jsr   RigheDue
                 bra   :nx
:sx              jsr   RigheSx
                 bra   :nx
:dx              jsr   RigheDx
:nx              dec   CCN
                 beq   :passo
                 brl   :t
:passo           brl   :step


*-----------------------------------------------------------------------
* CCVeloce - a pair's stretches when no mask covers it and no row is cut
* off: the rows straight from the cache, the stores inline. CCN of them
* at CCY.
*-----------------------------------------------------------------------
CCVeloce         lda   CelY
                 asl   a
                 sta   CCS                  ; the cel's first row, doubled
:t               ldy   CCY                  ; a stretch: first and end row
                 lda   [zpCC],y             ; doubled, the byte, how
                 clc
                 adc   CCS
                 tax
                 iny
                 iny
                 lda   [zpCC],y
                 adc   CCS
                 sta   CCE
                 iny
                 iny
                 lda   [zpCC],y
                 sta   CCV1
                 iny
                 iny
                 lda   [zpCC],y
                 iny
                 iny
                 sty   CCY
                 cmp   #2
                 bcc   :due
                 beq   :sx
                 sep   #$20                 ; the right pixel
                 mx    %10
:l4              ldy   RowOff,x
                 lda   [zpCel],y
                 and   #$F0
                 ora   CCV1
                 sta   [zpCel],y
                 inx
                 inx
                 cpx   CCE
                 bne   :l4
                 rep   #$20
                 mx    %00
                 bra   :nx
:due             lda   CCV1                 ; both
                 sep   #$20
                 mx    %10
:l2              ldy   RowOff,x
                 sta   [zpCel],y
                 inx
                 inx
                 cpx   CCE
                 bne   :l2
                 rep   #$20
                 mx    %00
                 bra   :nx
:sx              sep   #$20                 ; the left pixel
                 mx    %10
:l3              ldy   RowOff,x
                 lda   [zpCel],y
                 and   #$0F
                 ora   CCV1
                 sta   [zpCel],y
                 inx
                 inx
                 cpx   CCE
                 bne   :l3
                 rep   #$20
                 mx    %00
:nx              dec   CCN
                 beq   :fine
                 brl   :t
:fine            rts

*=======================================================================
* zpObj - the room with its objects and no characters
*=======================================================================
* Taking a character off the picture used to mean putting the bare room
* back under him (PuliscoRett, from zpBg) and then drawing again, from
* their compressed images, every object that square touches
* (RidisegnaRett): in the kitchen with Edna that was the door, the
* cupboards, the table, every frame. The objects only change when a
* script changes one, so the room as composed is kept in a buffer of its
* own and a character's square comes straight back from there.
*
* zpObj is taken when the room is composed (ObjFoto), before the
* characters go on, and follows every object that changes (AggiornaOggetto
* calls SalvaRettObj on the square it has just put back). It is only
* trusted when the picture it was taken from was clean: Zak's compose
* starts from zpBg, Maniac's draws its objects on the picture as it is,
* which is clean only right after a room is decoded (PixPulito) or in the
* dark. Otherwise ObjValido stays at zero and the old way is used until
* the next room. NoFast=1 always takes the old way.
*=======================================================================
ObjAlloca        stz   ObjOn
                 stz   ObjValido
                 PushLong #PIXSIZE
                 PushWord #$C010
                 jsr   GetBlock
                 bcs   :fine                ; no room: everything as before
                 lda   BlockLo
                 sta   zpObj
                 lda   BlockHi
                 sta   zpObj+2
                 lda   #1
                 sta   ObjOn
:fine            rts

* ObjFoto - the end of a compose, before the characters. zpObj is built
* on its own, not copied from zpPix: Maniac draws its objects onto the
* picture as it stands, and right after a room is loaded the characters are
* already on it - a copy took them along, and taking a character off
* brought his ghost back. So: the bare room (zpBg), and the objects drawn
* onto it by DrawObjects itself, with zpPix pointed at zpObj meanwhile
* (it stamps the same masks a second time, which changes nothing).
* In the dark nothing is needed: a square goes back black (NeroRett).
ObjFoto          stz   ObjValido
                 lda   ObjOn
                 beq   :fine
                 lda   BuioStato
                 beq   :valido
                 lda   #0
                 sta   DstX
                 sta   DstY
                 lda   RoomW
                 sta   BlkW
                 lda   RoomH
                 sta   BlkH
                 lda   zpBg
                 sta   zpSrcR
                 lda   zpBg+2
                 sta   zpSrcR+2
                 lda   zpObj
                 sta   zpDstR
                 lda   zpObj+2
                 sta   zpDstR+2
                 jsr   RettCopia
                 jsr   ScambiaPixObj
                 jsr   DrawObjects
                 jsr   ScambiaPixObj
:valido          lda   #1
                 sta   ObjValido
:fine            rts

ScambiaPixObj    lda   zpPix
                 ldx   zpObj
                 sta   zpObj
                 stx   zpPix
                 lda   zpPix+2
                 ldx   zpObj+2
                 sta   zpObj+2
                 stx   zpPix+2
                 rts

* SalvaRettObj - an object changed: its square, as just put back, into zpObj
SalvaRettObj     lda   ObjValido
                 beq   :fine
                 lda   zpPix
                 sta   zpSrcR
                 lda   zpPix+2
                 sta   zpSrcR+2
                 lda   zpObj
                 sta   zpDstR
                 lda   zpObj+2
                 sta   zpDstR+2
                 jmp   RettCopia
:fine            rts

* CancRett - a character's old square back: from zpObj when it can be
* trusted (ObjUsato says so, and RidisSeServe then has nothing to do),
* otherwise the bare room as before
CancRett         stz   ObjUsato
                 lda   ObjValido
                 beq   :vecchio
                 lda   NoFast
                 bne   :vecchio
                 lda   #1
                 sta   ObjUsato
                 lda   Vars+VO_LIGHTS
                 and   #6
                 bne   :luce
                 jmp   NeroRett
:luce            lda   zpObj
                 sta   zpSrcR
                 lda   zpObj+2
                 sta   zpSrcR+2
                 lda   zpPix
                 sta   zpDstR
                 lda   zpPix+2
                 sta   zpDstR+2
                 jmp   RettCopia
:vecchio         jmp   PuliscoRett

RidisSeServe     lda   ObjUsato
                 beq   :fai
                 rts
:fai             jmp   RidisegnaRett

*=======================================================================
* BlitSingola - a column on its own, through the old per-run routines
*=======================================================================
BlitSingola      stz   CelRow
                 lda   SingX
                 sta   CelPx
                 ldx   ListaOff
:lp              lda   CelRow
                 cmp   CelH
                 bcc   :c_e
                 rts
:c_e             lda   RunEnd,x
                 sec
                 sbc   CelRow
                 beq   :avanti
                 sta   RunNow
                 lda   RunCol,x
                 cmp   #$FFFF
                 beq   :trasp
                 sta   CelColor
                 phx
                 lda   MascAtt
                 bne   :lento
                 lda   CelPx
                 bmi   :fuori
                 cmp   RoomW
                 bcs   :fuori
                 jsr   CelRunFast
                 bra   :dopo
:fuori           plx
                 bra   :trasp
:lento           jsr   CelRunMask
:dopo            plx
                 bra   :avanti
:trasp           lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
:avanti          inx
                 inx
                 bra   :lp

*=======================================================================
* BlitCoppia - the two lists merged, a byte at a time
*=======================================================================
BlitCoppia       jsr   CoppiaPrep
                 bcc   CoppiaMerge
                 rts
* CoppiaPrep - where the pair lands and which rows of the cel show.
* Carry set if none of them does. Shared with the cel cache.
CoppiaPrep       lda   PairX
                 lsr   a
                 clc
                 adc   zpPix                ; the picture at this pair of
                 sta   zpCel                ; columns, so a row's own offset
                 lda   zpPix+2              ; is all the loops below need
                 adc   #0
                 sta   zpCel+2
                 lda   PairX
                 lsr   a
                 lsr   a
                 lsr   a
                 clc
                 adc   zpMask
                 sta   zpCelM
                 lda   zpMask+2
                 adc   #0
                 sta   zpCelM+2
                 lda   PairX
                 and   #7
                 asl   a
                 tax
                 lda   BitMasc,x            ; the left pixel's bit, and the
                 sta   BitSx                ; one beside it: x is even, so
                 lsr   a                    ; they share a byte
                 sta   BitDx
                 ora   BitSx
                 sta   PairBits
                 lda   MascAtt
                 bne   :conmask
                 stz   BitSx                ; nothing covers him here, and
                 stz   BitDx                ; every test below comes out free
                 stz   PairBits
* Which rows of the cel land on the screen. Settled once: the merge below
* runs for every pair of runs in the cel, and a clip test inside it costs
* more than the drawing does.
:conmask         lda   CelY
                 bpl   :daccapo
                 eor   #$FFFF               ; it starts above the room
                 inc   a
                 bra   :lofatto
:daccapo         lda   #0
:lofatto         sta   RigaLo
                 lda   HMax
                 sec
                 sbc   CelY
                 bmi   :vuoto
                 cmp   CelH
                 bcc   :hifatto
                 lda   CelH
:hifatto         sta   RigaHi
                 cmp   RigaLo
                 beq   :vuoto
                 bcs   :c_erighe
:vuoto           sec
                 rts
:c_erighe        clc
                 rts
CoppiaMerge      lda   RigaLo
                 sta   RigaMrg
                 ldx   ListaSx              ; the two lists stay in the index
                 ldy   ListaDx              ; registers from here on
* Whatever is above the top of the room is walked past once, so that the
* merge never has to ask where it starts.
:psx             lda   RunEnd,x
                 cmp   RigaLo
                 bcc   :psxav
                 bne   :psxfatto
:psxav           inx
                 inx
                 bra   :psx
:psxfatto        lda   RunEnd,y
                 cmp   RigaLo
                 bcc   :pdxav
                 bne   :pdxfatto
:pdxav           iny
                 iny
                 bra   :psxfatto
:pdxfatto        anop

:merge           lda   RigaMrg
                 cmp   RigaHi
                 bcc   :c_e
                 rts
:c_e             lda   RunEnd,y             ; the stretch ends where the
                 cmp   RunEnd,x             ; first of the two runs ends
                 bcc   :piccolo
                 lda   RunEnd,x
:piccolo         sta   FineMrg
                 cmp   RigaHi               ; or at the foot of the room
                 bcc   :contok
                 lda   RigaHi
:contok          sec
                 sbc   RigaMrg
                 beq   :avanti
                 bmi   :avanti
                 sta   ContaR
                 lda   RigaMrg              ; the row it starts on, doubled
                 clc                        ; for the row tables
                 adc   CelY
                 asl   a
                 sta   RigaIdx
* Which of the four cases this stretch is. Worked out here, from the two
* runs the lists are on: both lists move on about as often as a stretch
* ends, so doing it when one moves costs two goes instead of one.
                 lda   RunCol,x
                 cmp   #$FFFF
                 beq   :sxvuoto
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   ValSx
                 lda   RunCol,y
                 cmp   #$FFFF
                 beq   :solosx
                 sta   ValDx
                 ora   ValSx
                 sta   ValPair
                 stx   IdxSx
                 sty   IdxDx
                 jsr   RigheDue
                 bra   :torna
:solosx          stx   IdxSx
                 sty   IdxDx
                 jsr   RigheSx
                 bra   :torna
:sxvuoto         lda   RunCol,y
                 cmp   #$FFFF
                 beq   :avanti              ; both of them transparent
                 sta   ValDx
                 stx   IdxSx
                 sty   IdxDx
                 jsr   RigheDx
:torna           ldx   IdxSx
                 ldy   IdxDx

:avanti          lda   FineMrg
                 sta   RigaMrg
                 cmp   RunEnd,x
                 bne   :nosx
                 inx
                 inx
:nosx            lda   FineMrg
                 cmp   RunEnd,y
                 bne   :nodx
                 iny
                 iny
:nodx            brl   :merge

RigheDue         ldx   RigaIdx
                 lda   ContaR
                 asl   a
                 clc
                 adc   RigaIdx
                 sta   FineIdx
                 lda   PairBits
                 bne   :conmask
* Nothing covers him here, so there is nothing to ask: a store a row.
                 sep   #$20
                 mx    %10
                 lda   ValPair
:lv              ldy   RowOff,x
                 sta   [zpCel],y
                 inx
                 inx
                 cpx   FineIdx
                 bne   :lv
                 rep   #$20
                 mx    %00
                 rts

:conmask         sep   #$20
                 mx    %10
:lp              ldy   MaskRow,x
                 lda   [zpCelM],y
                 and   PairBits
                 beq   :pieno
                 cmp   PairBits
                 beq   :salta               ; both of them behind it
                 and   BitSx
                 bne   :mezzodx
                 ldy   RowOff,x             ; the right one is behind it
                 lda   [zpCel],y
                 and   #$0F
                 ora   ValSx
                 sta   [zpCel],y
                 bra   :salta
:mezzodx         ldy   RowOff,x             ; the left one is behind it
                 lda   [zpCel],y
                 and   #$F0
                 ora   ValDx
                 sta   [zpCel],y
                 bra   :salta
:pieno           ldy   RowOff,x
                 lda   ValPair
                 sta   [zpCel],y
:salta           inx
                 inx
                 cpx   FineIdx
                 bne   :lp
                 rep   #$20
                 mx    %00
                 rts

* RigheSx - only the left pixel is painted.
RigheSx          ldx   RigaIdx
                 lda   ContaR
                 asl   a
                 clc
                 adc   RigaIdx
                 sta   FineIdx
                 sep   #$20
                 mx    %10
:lp              lda   BitSx
                 beq   :disegna
                 ldy   MaskRow,x
                 lda   [zpCelM],y
                 and   BitSx
                 bne   :salta
:disegna         ldy   RowOff,x
                 lda   [zpCel],y
                 and   #$0F
                 ora   ValSx
                 sta   [zpCel],y
:salta           inx
                 inx
                 cpx   FineIdx
                 bne   :lp
                 rep   #$20
                 mx    %00
                 rts

* RigheDx - only the right pixel is painted.
RigheDx          ldx   RigaIdx
                 lda   ContaR
                 asl   a
                 clc
                 adc   RigaIdx
                 sta   FineIdx
                 sep   #$20
                 mx    %10
:lp              lda   BitDx
                 beq   :disegna
                 ldy   MaskRow,x
                 lda   [zpCelM],y
                 and   BitDx
                 bne   :salta
:disegna         ldy   RowOff,x
                 lda   [zpCel],y
                 and   #$F0
                 ora   ValDx
                 sta   [zpCel],y
:salta           inx
                 inx
                 cpx   FineIdx
                 bne   :lp
                 rep   #$20
                 mx    %00
                 rts

* HatRowSkip - carry set: skip a hat pixel.
* Side face (0/1): skip remapped-black (costume 1→0) on rows 15-18,
* cols 7-14 — solid bar under the brim. Keeps crown glasses and stems.
* Front 18x22: skip only remapped-black on rows 18+ (chin scrap). Do NOT
* skip colour C/4 — that is the nose (rows 18-20); skipping all pixels
* there left a stub nose.
HatRowSkip       lda   HatClip
                 beq   :hno
                 ldx   ActIdx
                 lda   ActFace,x
                 cmp   #2
                 bcs   :front
* side: blob band
                 lda   CelColor
                 bne   :hno
                 lda   CelRow
                 cmp   #15
                 bcc   :hno
                 cmp   #19
                 bcs   :hno
                 lda   CelCol
                 cmp   #7
                 bcc   :hno
                 cmp   #15
                 bcs   :hno
                 bra   :hsi
:front           lda   CelW
                 cmp   #18
                 bne   :hno
                 lda   CelRow
                 cmp   #18
                 bcc   :hno
                 lda   CelColor             ; 0 = chin scrap after remap
                 bne   :hno                 ; keep nose (C, 4, …)
:hsi             sec
                 rts
:hno             clc
                 rts

* TvMaskPunch - carry clear: paint through walkbehind inside the TV glass.
* Only overrides a set mask bit; never skips pixels outside the rect.
TvMaskPunch      lda   TvColOk              ; the column was tested once, at
                 beq   :tno                 ; the top of CelRunMask
                 lda   SoftY
                 cmp   TvSoftY1
                 bcc   :tno
                 cmp   TvSoftY2
                 bcs   :tno
                 clc
                 rts
:tno             sec
                 rts

* CelRunFast - RunNow opaque pixels, no walk-box mask, CelPx on screen.
* Clip to the visible rows once. CelRow still advances by the full run
* (PaintCel has already eaten that many pixels from the stream). The
* pixel loop only writes; it does not use X as a counter.
CelRunFast       lda   CelRow
                 clc
                 adc   CelY
                 sta   CelRy
                 lda   CelPx
                 bmi   :tuttofuori
                 cmp   RoomW
                 bcs   :tuttofuori
                 lsr   a
                 sta   TmpW
                 lda   CelPx
                 and   #1
                 sta   Dispari
                 lda   CelColor
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW2
:skip            lda   RunNow
                 bne   :c_e
                 rts
:c_e             jsr   HatRowSkip
                 bcs   :salta
                 lda   CelRy
                 bmi   :salta
                 cmp   RoomH
                 bcs   :tuttofuori
                 cmp   #ROOMROWS
                 bcs   :tuttofuori
* HatClip needs a per-row re-check: a vertical colour-1 run that starts
* above the blob band would otherwise paint the whole run in :pronto.
                 lda   HatClip
                 bne   :uno
                 bra   :pronto
:salta           inc   CelRy
                 inc   CelRow
                 dec   RunNow
                 bra   :skip
:tuttofuori      lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
                 rts

:uno             lda   CelRy
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   TmpW
                 tay
                 lda   Dispari
                 bne   :unoB
                 sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$0F
                 ora   TmpW2
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
                 bra   :unoAv
:unoB            sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$F0
                 ora   CelColor
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
:unoAv           inc   CelRy
                 inc   CelRow
                 dec   RunNow
                 brl   :skip

:pronto          lda   RoomH
                 cmp   #ROOMROWS
                 bcc   :hok
                 lda   #ROOMROWS
:hok             sec
                 sbc   CelRy
                 beq   :resto
                 bcc   :resto
                 cmp   RunNow
                 bcc   :vis
                 lda   RunNow
:vis             sta   CelVis
                 lda   CelRy
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   TmpW
                 tay
                 lda   Dispari
                 bne   :lpbasso

:lpalto          sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$0F
                 ora   TmpW2
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
                 tya
                 clc
                 adc   Pitch
                 tay
                 dec   CelVis
                 bne   :lpalto
                 bra   :resto

:lpbasso         sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$F0
                 ora   CelColor
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
                 tya
                 clc
                 adc   Pitch
                 tay
                 dec   CelVis
                 bne   :lpbasso

:resto           lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
                 rts

* CelRunMask - same clip, then the walk-box bit (fence, furniture).
* The column's mask bit and nibble stay fixed; Dispari is not retested.
CelRunMask       lda   CelRow
                 clc
                 adc   CelY
                 sta   CelRy
                 lda   CelPx
                 bmi   :tuttofuori
                 cmp   RoomW
                 bcs   :tuttofuori
                 lsr   a
                 sta   TmpW
                 lda   CelPx
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   CelMcol
                 lda   CelPx
                 and   #7
                 asl   a
                 tax
                 lda   BitMasc,x
                 sta   CelMbit
                 lda   CelPx
                 and   #1
                 sta   Dispari
                 lda   CelColor
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW2
* The television punches a hole in the walkbehind inside the glass. Which
* column that is does not change down a run, so it is settled here once
* instead of twice for every masked pixel of everyone on the set.
                 stz   TvColOk
                 lda   TvSoftMask
                 beq   :tvfatto
                 lda   CelPx
                 cmp   TvSoftX1
                 bcc   :tvfatto
                 cmp   TvSoftX2
                 bcs   :tvfatto
                 lda   #1
                 sta   TvColOk
:tvfatto         anop
:skip            lda   RunNow
                 bne   :c_e
                 rts
:c_e             jsr   HatRowSkip
                 bcs   :salta
                 lda   CelRy
                 bmi   :salta
                 cmp   RoomH
                 bcs   :tuttofuori
                 cmp   #ROOMROWS
                 bcs   :tuttofuori
                 lda   HatClip
                 bne   :unoM
                 brl   :pronto
:salta           inc   CelRy
                 inc   CelRow
                 dec   RunNow
                 bra   :skip
:tuttofuori      lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
                 rts

* One pixel when HatClip (same reason as CelRunFast).
:unoM            lda   CelRy
                 sta   SoftY
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   TmpW
                 sta   PixOff
                 lda   MaskRow,x
                 clc
                 adc   CelMcol
                 sta   MskOff
                 lda   Dispari
                 bne   :unoMB
                 ldy   MskOff
                 lda   [zpMask],y
                 and   CelMbit
                 beq   :uAdraw
                 lda   TvColOk              ; the common case is "masked pixel,
                 beq   :uAav                ; skip it": no call for that
                 jsr   TvMaskPunch
                 bcs   :uAav
:uAdraw          ldy   PixOff
                 sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$0F
                 ora   TmpW2
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
                 bra   :uAav
:unoMB           ldy   MskOff
                 lda   [zpMask],y
                 and   CelMbit
                 beq   :uBdraw
                 lda   TvColOk
                 beq   :uAav
                 jsr   TvMaskPunch
                 bcs   :uAav
:uBdraw          ldy   PixOff
                 sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$F0
                 ora   CelColor
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
:uAav            inc   CelRy
                 inc   CelRow
                 dec   RunNow
                 brl   :skip

:pronto          lda   RoomH
                 cmp   #ROOMROWS
                 bcc   :hok
                 lda   #ROOMROWS
:hok             sec
                 sbc   CelRy
                 bne   :nz
                 brl   :resto
:nz              bcs   :cvis
                 brl   :resto
:cvis            cmp   RunNow
                 bcc   :vis
                 lda   RunNow
:vis             sta   CelVis
                 lda   CelRy
                 sta   SoftY
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   TmpW
                 sta   PixOff
                 lda   MaskRow,x
                 clc
                 adc   CelMcol
                 sta   MskOff
                 lda   Dispari
                 bne   :lpbasso

:lpalto          ldy   MskOff
                 lda   [zpMask],y
                 and   CelMbit
                 beq   :drawA
                 lda   TvColOk
                 beq   :sa
                 jsr   TvMaskPunch
                 bcs   :sa
:drawA           ldy   PixOff
                 sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$0F
                 ora   TmpW2
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
:sa              lda   PixOff
                 clc
                 adc   Pitch
                 sta   PixOff
                 lda   MskOff
                 clc
                 adc   MaskPitch
                 sta   MskOff
                 inc   SoftY
                 dec   CelVis
                 bne   :lpalto
                 bra   :resto

:lpbasso         ldy   MskOff
                 lda   [zpMask],y
                 and   CelMbit
                 beq   :drawB
                 lda   TvColOk
                 beq   :sb
                 jsr   TvMaskPunch
                 bcs   :sb
:drawB           ldy   PixOff
                 sep   #$20
                 mx    %10
                 lda   [zpPix],y
                 and   #$F0
                 ora   CelColor
                 sta   [zpPix],y
                 rep   #$20
                 mx    %00
:sb              lda   PixOff
                 clc
                 adc   Pitch
                 sta   PixOff
                 lda   MskOff
                 clc
                 adc   MaskPitch
                 sta   MskOff
                 inc   SoftY
                 dec   CelVis
                 bne   :lpbasso

:resto           lda   CelRow
                 clc
                 adc   RunNow
                 sta   CelRow
                 rts

*=======================================================================
* ResetVM - variables to zero, no script alive
*=======================================================================
ResetVM          jsr   Disgela
                 lda   #$FFFF               ; no room's mask is cached yet
                 sta   Masc0Room
                 ldx   #0
                 lda   #0
:var             sta   Vars,x
                 inx
                 inx
                 cpx   #NVARS*2
                 bcc   :var
                 ldx   #0
:bit             sta   BitVars,x
                 inx
                 inx
                 cpx   #512
                 bcc   :bit
                 ldx   #0
:slot            sta   SlotStat,x
                 inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :slot
                 ldx   #0
                 lda   #0
:attore          sta   ActRoom,x
                 sta   ActCost,x
                 sta   ActX,x
                 sta   ActY,x
                 sta   ActElev,x
                 sta   ActFrame,x
                 sta   ActVis,x
                 lda   #2                   ; facing 0 is left, not "unset"
                 sta   ActFace,x
                 lda   #$FFFF
                 sta   ActBox,x
                 lda   #0
                 sta   ActMasc,x
                 lda   #0
                 inx
                 inx
                 cpx   #NACT*2
                 bcc   :attore
                 ldx   #0
                 lda   #$FFFF
:costume         sta   CostNum,x
                 inx
                 inx
                 cpx   #NCOST*2
                 bcc   :costume
                 stz   CostNext

                 ldx   #0
:obj             txy
                 lda   [zpOI],y
                 sta   ObjFlag,x
                 inx
                 inx
                 cpx   #MAXOBJ
                 bcc   :obj
                 ldx   #0                   ; no pseudo-room names yet:
                 lda   #0                   ; the boot script registers them
:mappa           sep   #$20
                 mx    %10
                 sta   MappaStanze,x
                 rep   #$20
                 mx    %00
                 inx
                 cpx   #128
                 bcc   :mappa

                 lda   #0
                 ldx   #0
:inv             sta   InvObj,x
                 sta   InvPos,x
                 sta   InvLen,x
                 inx
                 inx
                 cpx   #INVSLOTS*2
                 bcc   :inv
                 stz   InvTop
                 stz   SentN
                 stz   DiscoAperto

                 stz   CurRoom
                 stz   Redraw
                 stz   ActTutti
                 stz   VerbHoverLast
                 stz   SentHotLast
                 stz   InvHotLast
                 stz   HoverNow
                 stz   OvrPC
                 stz   CutLiv
                 lda   #$FFFF
                 sta   TxtYCache
                 lda   #80                  ; Zak's intro: the slow zoom and
                 sta   Vars+VO_MACHSPD      ; the long dream both want > 40
                 stz   CredVis
                 stz   CutIface
                 jsr   PalettaAttori
                 rts

*=======================================================================
* StartScript - A = number of the global script
*=======================================================================
StartScript      sta   ScrNo
                 cmp   NumScr
                 bcs   :no

* where it lives: room and position inside the file
                 asl   a
                 tax
                 lda   ScrOffs,x
                 sta   ScrOff
                 cmp   #$FFFF
                 beq   :no
                 ora   #0
                 beq   :no
                 ldx   ScrNo
                 sep   #$20
                 mx    %10
                 lda   ScrRoom,x
                 sta   ScrRm
                 rep   #$20
                 mx    %00
                 lda   ScrRm
                 and   #$00FF
                 sta   ScrRm

* Another run of the same script does not sit alongside the one already
* there: it replaces it, the way runScript does. Without this, the click
* script (number 4) stayed hanging in its "What is" loop - an endless
* loop with a breakHere inside, which ends only when somebody stops it -
* and every click hung another one. After a dozen clicks there were no
* free slots left: from then on no command started at all, neither the
* sentences nor "New Kid".
                 lda   ScrNo
                 jsr   FermaScript

* a free slot
                 jsr   FreeSlot
                 bcs   :no
                 sta   SlotIdx

* the code lands in the store, in the piece that belongs to this slot
                 lda   SlotIdx
                 jsr   SlotBase
                 sta   PoolOff
                 lda   ScrRm
                 sta   FileNo
                 jsr   LoadResource
                 bcs   :no

                 lda   SlotIdx              ; the tables step by two
                 asl   a
                 tax
                 lda   ScrNo
                 sta   SlotNum,x
                 lda   #VIVO
                 sta   SlotStat,x
                 stz   SlotFrz,x            ; born now: no scene froze it
                 stz   SlotPausa,x
                 lda   #DA_POOL
                 sta   SlotWhere,x
                 lda   PoolOff
                 clc
                 adc   #4                   ; the resource header
                 sta   SlotBaseT,x
                 lda   #0
                 sta   SlotPC,x
                 sta   SlotDelLo,x
                 sta   SlotDelHi,x        ; (the high part of the delay)
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* SlotBase - A = slot, returns its place inside the store
*=======================================================================
SlotBase         asl   a                    ; ten doublings: slot*1024
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a                    ; slot*2048
                 clc
                 adc   TmpW                 ; slot*3072, that is SLOTLEN
                 rts

*=======================================================================
* FreeSlot - the first dead slot, carry if they are all taken
*=======================================================================
* Never the slot running right now, not even if the room change has just
* declared it dead: that code is still executing, and reassigning it
* would change where it reads its instructions from under its feet.
* From there on it would run the bytes of the new room as code.
FreeSlot         ldx   #0
:lp              cpx   CurSlot
                 beq   :prossimo
                 lda   SlotStat,x
                 beq   :trovato
:prossimo        inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 inc   SlotFail             ; a script that could not start
                 sec
                 rts
:trovato         phx
                 jsr   ContaSlot
                 plx
                 txa
                 lsr   a
                 clc
                 rts

* ContaSlot - note the most scripts ever running together (the debug line
* shows it), so a full table can be seen instead of guessed at.
ContaSlot        ldx   #0
                 ldy   #1                   ; the one about to start
:lp              lda   SlotStat,x
                 beq   :vuoto
                 iny
:vuoto           inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 cpy   SlotMax
                 bcc   :fine
                 beq   :fine
                 sty   SlotMax
:fine            rts

*=======================================================================
* LoadResource - bring the resource at FileNo/ScrOff into the store
*=======================================================================
LoadResource     lda   zpRes
                 clc
                 adc   PoolOff
                 sta   DestLo
                 lda   zpRes+2
                 adc   #0                   ; the carry goes into the bank
                 sta   DestHi
                 lda   #SLOTLEN
                 sta   DestMax
*                 (falls through into LoadResIn)

*=======================================================================
* LoadResIn - read a resource from file FileNo at position ScrOff and
*             put it where DestLo/DestHi say, at most DestMax bytes
*=======================================================================
LoadResIn        jsr   OpenLFL
                 bcs   :male
                 lda   ScrOff
                 sta   MarkPos
                 stz   MarkPos+2
                 jsl   $E100A8
                 dw    SetMarkGS
                 adrl  MarkParm
                 bcs   :chiudi

                 lda   DestLo
                 sta   ReadBuf
                 lda   DestHi
                 sta   ReadBuf+2
                 lda   DestMax
                 sta   ReadCount
                 stz   ReadCount+2
                 jsr   ReadAndClose
                 lda   ReadXfer
                 ora   ReadXfer+2
                 beq   :male

                 lda   ReadBuf
                 sta   zpStr
                 lda   ReadBuf+2
                 sta   zpStr+2
                 lda   ReadXfer
                 cmp   DestMax
                 bcc   :quanti
                 lda   DestMax
:quanti          jsr   Decipher
                 clc
                 rts
:chiudi          jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
:male            sec
                 rts

*=======================================================================
* Orologio - how many sixtieths of a second have gone by
*=======================================================================
* Script delays are counted in sixtieths, as in the original game: if we
* decremented them once per program loop a delay(60) would last a blink
* instead of a second.
Orologio         PushLong #0          ; room for the result
                 _GetTick
                 PullLong Tick
                 lda   Tick
                 sec
                 sbc   LastTick
                 sta   Elapsed
                 cmp   #30                  ; after half a second's pause
                 bcc   :ok                  ; (loads) are not made up for
                 lda   #1
                 sta   Elapsed
:ok              lda   Tick
                 sta   LastTick
                 rts

*=======================================================================
* MsgTick - the message on screen lasts a while, then goes away
*=======================================================================
MsgTick          jsr   AudTick
                 lda   MsgTimer
                 beq   :fine
                 sec
                 sbc   Elapsed
                 bpl   :ancora
                 lda   #0
:ancora          sta   MsgTimer
                 bne   :fine

                 jsr   ProssimaPagina       ; is there another page?
                 bcs   :finepagine
                 jsr   TempoPagina
                 sta   MsgTimer
                 lda   #1
                 sta   Vars+VO_HAVEMSG
                 inc   MsgNew
                 rts

:finepagine      lda   MsgDopo              ; is another one queued?
                 beq   :basta
                 sta   zpStr
                 lda   #^MsgIIGS
                 sta   zpStr+2
                 stz   MsgDopo
                 jsr   CopiaMsg
                 lda   #235
                 sta   MsgTimer
                 lda   #1
                 sta   Vars+VO_HAVEMSG
                 inc   MsgNew
                 rts
:basta           jsr   SmettiParlare
                 stz   Vars+VO_HAVEMSG      ; now the game can go on
                 sep   #$20
                 mx    %10
                 lda   #0
                 sta   MsgText
                 sta   MsgPrev
                 rep   #$20
                 mx    %00
                 inc   MsgNew
:fine            rts

*=======================================================================
* SpegniMsg - throw away the sentence on screen
*=======================================================================
* TaciMsg - drop the line without StartAnim (ESC). SpegniMsg still
* closes the mouth: Maniac room changes need that.
TaciMsg          stz   ParlaOra
SpegniMsg        jsr   SmettiParlare
                 stz   MsgKeep
                 stz   MsgPag
                 stz   MsgTimer
                 stz   MsgDopo
                 stz   MsgLen
                 stz   Vars+VO_HAVEMSG
                 sep   #$20
                 mx    %10
                 lda   #0
                 sta   MsgText
                 sta   MsgPrev
                 rep   #$20
                 mx    %00
                 inc   MsgNew
                 rts

*=======================================================================
* RunScripts - one pass over every live slot
*=======================================================================
RunScripts       stz   Alive
                 stz   Sciolti
                 ldx   #0
                 stx   SlotIdx2
:lp              ldx   SlotIdx2
                 lda   SlotStat,x
                 beq   :prossimo
                 inc   Alive
                 lda   SlotFrz,x            ; frozen by a cutscene: it neither
                 bne   :prossimo            ; runs nor counts its delay down
                 inc   Sciolti

                 lda   SlotDelLo,x
                 ora   SlotDelHi,x
                 beq   :esegui
                 lda   SlotDelLo,x          ; down by however much passed
                 sec
                 sbc   Elapsed
                 sta   SlotDelLo,x
                 lda   SlotDelHi,x
                 sbc   #0
                 sta   SlotDelHi,x
                 bpl   :prossimo
                 lda   #0                   ; below zero: it has expired
                 sta   SlotDelLo,x
                 sta   SlotDelHi,x
                 bra   :prossimo

:esegui          lda   SlotPausa,x          ; after a breakHere: only when
                 beq   :via                 ; a game frame is due
                 lda   FrameDue
                 beq   :prossimo
                 stz   SlotPausa,x
:via             stz   SlotFuori            ; nobody is running here: a mark
                 txa                        ; left by a room change is old
                 lsr   a
                 jsr   ExecSlot

:prossimo        lda   SlotIdx2
                 clc
                 adc   #2
                 sta   SlotIdx2
                 cmp   #SLOTS*2
                 bcc   :lp
* Nobody left to run and somebody frozen: the script that opened the scene
* was stopped before its endCutscene (an ESC that kills it, say). Thaw them
* all rather than leave the game standing still for ever.
                 lda   Sciolti
                 bne   :fine
                 lda   FrzLiv
                 beq   :fine
                 jmp   Disgela
:fine            rts

*=======================================================================
* Congela / Scongela / Disgela - a cutscene freezes the other scripts
*=======================================================================
* ScummVM's cutscene (V2: setUserState with the freeze bit) freezes every
* script but the one running it, and endCutscene thaws them; a frozen
* script neither runs nor counts its delay down. The comments here said
* so, the code did not: Edna's chase (script 36) went on during the lab
* scene in Maniac, caught the kid, and the scene was still talking while
* he sat in the dungeon. Counted per script, as ScummVM does, so scenes
* inside scenes come undone in order.
*=======================================================================
Congela          inc   FrzLiv
                 ldx   #0
:lp              lda   SlotStat,x
                 beq   :nx
                 cpx   CurSlot
                 beq   :nx
                 inc   SlotFrz,x
:nx              inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts

Scongela         lda   FrzLiv
                 beq   :fine
                 dec   FrzLiv
                 ldx   #0
:lp              lda   SlotFrz,x
                 beq   :nx
                 dec   SlotFrz,x
:nx              inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
:fine            rts

Disgela          stz   FrzLiv
                 ldx   #0
:lp              stz   SlotFrz,x
                 inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts

*=======================================================================
* ExecSlot - run slot A until it yields or ends
*=======================================================================
ExecSlot         asl   a
                 tax
                 stx   CurSlot

                 lda   SlotWhere,x
                 bne   :nondeposito
                 lda   zpRes
                 sta   zpCode
                 lda   zpRes+2
                 sta   zpCode+2
                 bra   :base
:nondeposito     cmp   #DA_MANO
                 bne   :dastanza
                 lda   zpInv                ; the script of an object that is
                 sta   zpCode               ; is carrying: its description
                 lda   zpInv+2              ; was copied here when it was
                 sta   zpCode+2             ; was picked up
                 bra   :base
:dastanza        lda   zpRaw
                 sta   zpCode
                 lda   zpRaw+2
                 sta   zpCode+2
:base            lda   SlotBaseT,x
                 clc
                 adc   zpCode
                 sta   zpCode
                 lda   zpCode+2
                 adc   #0
                 sta   zpCode+2
                 lda   SlotPC,x
                 sta   PC

:passo           ldy   PC
                 lda   [zpCode],y
                 and   #$00FF
                 sta   Op
                 inc   PC
                 asl   a
                 tax
                 jsr   (OpTab,x)

* If meanwhile somebody turned off this very slot - another run of the
* same script, a stopScript - the code is no longer its own and we stop
* at once, like ScummVM clearing _currentScript. The status is already
* dead, there is nothing more to write.
                 lda   SlotFuori
                 bne   :spento
                 lda   Esito
                 beq   :passo

                 ldx   CurSlot
                 lda   Esito
                 cmp   #FINE
                 beq   :morto
                 lda   PC
                 sta   SlotPC,x
                 stz   Esito
                 rts
:morto           lda   #MORTO
                 sta   SlotStat,x
                 stz   Esito
                 rts
:spento          stz   SlotFuori
                 stz   SlotUcciso
                 stz   Esito
                 rts

*=======================================================================
* The building blocks for reading arguments
*=======================================================================
* FetchB - the next byte of code
* The pointer must be advanced BEFORE reading: an inc at the end would
* redo the flags on the value of PC, and callers here look at the zero
* of the byte just read (that is how strings end).
FetchB           ldy   PC
                 inc   PC
                 lda   [zpCode],y
                 and   #$00FF
                 rts

* FetchW - the next word (signed, little endian)
FetchW           ldy   PC
                 inc   PC
                 inc   PC
                 lda   [zpCode],y
                 rts

* ReadVar - A = variable index, returns the value
* In V2 indices 14, 15 and 16 are indirect: they say where to look.
ReadVar          and   #$00FF
                 cmp   #14
                 bcc   :diretta
                 cmp   #17
                 bcs   :diretta
                 asl   a
                 tax
                 lda   Vars,x
                 and   #$00FF
:diretta         asl   a
                 tax
                 lda   Vars,x
                 rts

* DestVar2 - A = index of the destination variable, returns X = index*2.
* Careful: only READS go through the indirection of variables 14-16.
* When writing, the original engine uses the index as it stands.
ResolveVar       and   #$00FF
                 asl   a
                 tax
                 rts

* VarOrByte / VarOrWord, one for each of the three bits
VOB1             lda   Op
                 and   #$0080
                 bne   :var
                 jmp   FetchB
:var             jsr   FetchB
                 jmp   ReadVar

VOB2             lda   Op
                 and   #$0040
                 bne   :var
                 jmp   FetchB
:var             jsr   FetchB
                 jmp   ReadVar

VOB3             lda   Op
                 and   #$0020
                 bne   :var
                 jmp   FetchB
:var             jsr   FetchB
                 jmp   ReadVar

VOW1             lda   Op
                 and   #$0080
                 bne   :var
                 jmp   FetchW
:var             jsr   FetchB
                 jmp   ReadVar

VOW2             lda   Op
                 and   #$0040
                 bne   :var
                 jmp   FetchW
:var             jsr   FetchB
                 jmp   ReadVar

VOW3             lda   Op
                 and   #$0020
                 bne   :var
                 jmp   FetchW
:var             jsr   FetchB
                 jmp   ReadVar

* Salta - add the signed displacement that follows to the PC
Salta            jsr   FetchW
                 clc
                 adc   PC
                 sta   PC
                 rts

* SkipW - throw away a word (jump not taken)
SkipW            inc   PC
                 inc   PC
                 rts

* SkipStrPrint - the print string: bit 7 ends the word, below eight
* there is a code, and from four up the code carries a byte.
SkipStrPrint     jsr   FetchB
                 beq   :fine
                 and   #$007F
                 cmp   #8
                 bcs   SkipStrPrint
                 cmp   #4
                 bcc   SkipStrPrint
                 jsr   FetchB
                 bra   SkipStrPrint
:fine            rts

* SkipStrZero - string ended by zero, with the codes $FF and $FE
SkipStrZero      jsr   FetchB
                 beq   :fine
                 cmp   #$00FE
                 bcc   SkipStrZero
                 jsr   FetchB
                 cmp   #4
                 bcc   SkipStrZero
                 cmp   #8
                 bcs   SkipStrZero
                 jsr   FetchB
                 bra   SkipStrZero
:fine            rts

*=======================================================================
* The opcodes
*=======================================================================
hBad             lda   Op
                 sta   BadOp
                 lda   #FINE
                 sta   Esito
                 rts

hNop             stz   Esito
                 rts

* $98 is o2_restart: no operands. Apple-8 asks first; the opcode does
* the same. After a yes the VM must not keep reading the old script:
* ResetVM has already killed this slot, but ExecSlot would still step.
hRestart         jsr   ChiediRestart
                 bcc   :no
                 lda   #1
                 sta   SlotFuori
:no              stz   Esito
                 rts

*=======================================================================
* The camera
*=======================================================================
* A room can be up to 960 pixels wide, the screen shows 320 of them.
* The camera is the point at the centre of that window: from it we get
* ScrollX, the left edge. It moves in steps of eight pixels, because
* that is how the game thinks (columns are eight wide) and because that
* way the shift is always a whole number of bytes.
*
* Three modes: stopped where it is, travelling towards a point
* (panCameraTo), or attached to a character (actorFollowCamera).
*=======================================================================
* To work out who moves the camera when it misbehaves, we record the
* last three commands that touched it:
*   1 setCameraAt from a script   2 panCameraTo from a script
*   3 actorFollowCamera           4 setCameraAt of loadRoomWithEgo
*   5 follow of loadRoomWithEgo   6 room change
*   7 pan arrived
CAM_FERMA        =     0
CAM_SEGUI        =     1
CAM_VIAGGIO      =     2

* Move the camera one step and update ScrollX. Once per frame.
MoveCamera       lda   RoomW
                 cmp   #SCRW2+1             ; room no wider than the
                 bcs   :larga               ; screen: nothing to do
                 stz   ScrollX
                 stz   CamCur
                 rts

:larga           lda   CamCur               ; always on multiples of eight
                 and   #$FFF8
                 sta   CamCur

                 cmp   Vars+VO_CAMMIN
                 bcs   :nonsotto
                 clc
                 adc   #8
                 sta   CamCur
                 brl   CamMoved
:nonsotto        lda   Vars+VO_CAMMAX
                 cmp   CamCur
                 bcs   :nonsopra
                 lda   CamCur
                 sec
                 sbc   #8
                 sta   CamCur
                 brl   CamMoved

:nonsopra        lda   CamMode
                 cmp   #CAM_SEGUI
                 bne   :nonsegue
                 jsr   EgoX                 ; has the character gone
                 bcs   :nonsegue            ; out of the middle band?
                 sec
                 sbc   ScrollX
                 bmi   :attacca
                 cmp   #80                  ; fewer than ten columns from
                 bcc   :attacca             ; left
                 cmp   #240                 ; more than thirty from the left
                 bcs   :attacca
                 bra   :nonsegue
:attacca         lda   #1
                 sta   CamGo

:nonsegue        lda   CamGo
                 beq   :dest
                 jsr   EgoX
                 bcs   :dest
                 sta   CamDest

:dest            lda   CamDest              ; the target stays within limits
                 cmp   Vars+VO_CAMMIN
                 bcs   :d1
                 lda   Vars+VO_CAMMIN
                 sta   CamDest
:d1              lda   Vars+VO_CAMMAX
                 cmp   CamDest
                 bcs   :d2
                 sta   CamDest

:d2              lda   CamCur               ; one step towards the target
                 cmp   CamDest
                 beq   :arrivata
                 bcs   :indietro
                 clc
                 adc   #8
                 sta   CamCur
                 bra   :controlla
:indietro        sec
                 sbc   #8
                 sta   CamCur

:controlla       lda   CamGo                ; arrived on top of the
                 beq   CamMoved             ; character?
                 jsr   EgoX
                 bcs   CamMoved
                 and   #$FFF8
                 cmp   CamCur
                 bne   CamMoved
                 stz   CamGo
                 bra   CamMoved
:arrivata        lda   CamMode
                 cmp   #CAM_VIAGGIO
                 bne   CamMoved
                 lda   #7
                 jsr   NotaCam
                 lda   #CAM_FERMA
                 sta   CamMode

* From CamCur to ScrollX: the left edge is the centre minus half a
* screen, kept inside the room.
CamMoved         lda   CamCur
                 cmp   #SCRW2/2
                 bcs   :nonpoco
                 lda   #SCRW2/2
                 sta   CamCur
:nonpoco         lda   RoomW
                 sec
                 sbc   #SCRW2/2
                 cmp   CamCur
                 bcs   :ok
                 sta   CamCur
:ok              lda   CamCur
                 sec
                 sbc   #SCRW2/2
                 and   #$FFF8
                 cmp   ScrollX
                 beq   :uguale
                 sta   ScrollX
                 lda   #1                   ; changed: redraw everything
                 sta   Redraw
* VAR_CAMERA_POS_X is in the same units as x, not in pixels, and the
* three scripts that read it all say so. Script 9 hands it straight back
* to setCameraAt, which multiplies by eight: that only stands still if
* the value was divided. Script 124 asks whether it equals 20, and 20 is
* half a screen - the leftmost the camera ever goes. And Edna's script
* 153 waits for 47, which in this kitchen is the sink, about where the
* counter ends: pass it and she notices you, with the width of the room
* still between you. In pixels 47 would be true before you had taken a
* step, and she would set off the moment you came through the door.
:uguale          lda   CamCur
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   Vars+VO_CAMPOS
* Maniac only: the camera trails the character by up to ten columns, so
* a script waiting for the camera to reach a column (Edna's 153 waits
* for 47) fired only when Dave had gone ten columns further, almost on
* top of her. Report the followed character's column when he is ahead of
* the camera, so such waits fire where the original player saw them.
                 lda   IsZak
                 bne   :fineCam
                 lda   CamFollow
                 jsr   ActIndex
                 bcs   :fineCam
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fineCam
                 lda   ActX,x
                 cmp   Vars+VO_CAMPOS
                 bcc   :fineCam
                 sta   Vars+VO_CAMPOS
:fineCam         rts

*=======================================================================
* EgoX - where the player character is. Carry set if unknown.
*=======================================================================
EgoX             lda   CamFollow
                 jsr   ActIndex
                 bcs   :male
                 tax
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :male
                 lda   ActX,x               ; in pixels: the camera counts
                 asl   a                    ; this way, the scripts do not
                 asl   a
                 asl   a
                 clc
                 rts
:male            sec
                 rts

*=======================================================================
* SetCameraAt / PanCameraTo / FollowCamera
*=======================================================================
* The scroll must be updated at once: if it waits for the next tick, a
* redraw with the old value slips in between and the room is seen
* arriving in two stages.
NotaCam          pha
                 lda   CamChi2
                 sta   CamChi3
                 lda   CamChi
                 sta   CamChi2
                 pla
                 sta   CamChi
                 rts

SetCameraAt      sta   CamDest
                 sta   CamCur
                 stz   CamGo
                 lda   #CAM_FERMA           ; stop following, or the office
                 sta   CamMode              ; camera walks away with Zak
                 jsr   ClampCam
                 jmp   CamMoved

PanCameraTo      sta   CamDest
                 lda   #CAM_VIAGGIO
                 sta   CamMode
                 stz   CamGo
                 rts

* Attaching the camera to a character also means following him where he
* is: if he is in another room, we change room. That is how the game
* enters the mansion after the title - no loadRoom does it.
FollowCamera     sta   CamFollow
                 stz   CamGo

                 lda   CamFollow
                 jsr   ActIndex
                 bcs   :fine
                 tax
                 lda   ActRoom,x
                 beq   :fine                ; he is nowhere
                 cmp   CurRoom
                 beq   :stessa
                 jsr   ChangeRoom

* The "follow" must be written afterwards, not before: ChangeRoom puts
* the camera back to stopped, and if it had already been set it would be
* cancelled. This is what left the character off screen with the room
* frozen - the camera followed nobody until somebody else came in,
* because that ran the whole thing again from the start.
:stessa          lda   #CAM_SEGUI
                 sta   CamMode
                 stz   CamGo
                 jsr   EgoX
                 bcs   :fine
                 sta   CamCur
                 sta   CamDest
                 jsr   ClampCam
                 jsr   CamMoved
:fine            rts

ClampCam         lda   CamCur
                 cmp   Vars+VO_CAMMIN
                 bcs   :c1
                 lda   Vars+VO_CAMMIN
                 sta   CamCur
:c1              lda   Vars+VO_CAMMAX
                 cmp   CamCur
                 bcs   :c2
                 sta   CamCur
:c2              rts

*=======================================================================
* The opcodes: $32 setCameraAt, $12 panCameraTo, $52 actorFollowCamera
*=======================================================================
hSetCamera       pha
                 lda   #1
                 jsr   NotaCam
                 pla
                 jsr   VOB1
                 asl   a                    ; the game counts in columns of
                 asl   a                    ; eight? no: in pixels, but on a
                 asl   a                    ; bytes. So x8.
                 jsr   SetCameraAt
                 stz   Esito
                 rts

hPanCamera       lda   #2
                 jsr   NotaCam
                 ldx   CurSlot              ; which script ordered it
                 lda   SlotNum,x
                 cmp   #1000
                 bcc   :segnato
                 lda   #999
:segnato         sta   CamQuale
                 jsr   VOB1
                 asl   a
                 asl   a
                 asl   a
                 jsr   PanCameraTo
                 stz   Esito
                 rts

hFollowCam       lda   #3
                 jsr   NotaCam
                 jsr   VOB1
                 jsr   FollowCamera
                 stz   Esito
                 rts

*=======================================================================
* hAnimate ($11) - animateActor
*=======================================================================
* The number carries two things at once: the facing in the low two bits,
* the command in the rest. And the command has to be reversed (63 minus
* what is there, plus two) to get back to the old numbering the engine
* uses.
hAnimate         jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   AnimArg
                 lda   ActNo
                 jsr   ActIndex
                 bcc   :okact
                 brl   :fine
:okact           stx   ActIdx
                 lda   AnimArg
                 and   #$0003
                 sta   AnimDir
                 lda   AnimArg
                 lsr   a
                 lsr   a
                 sta   AnimChore
                 lda   #$3F
                 sec
                 sbc   AnimChore
                 clc
                 adc   #2
                 cmp   #2                   ; stop walking
                 beq   :ferma
                 cmp   #3                   ; turn at once
                 beq   :subito
                 cmp   #4                   ; turn slowly: same for now
                 beq   :verso
                 lda   AnimChore            ; V2: the chore is anim>>2, as-is
* Zak Melissa TV: animate 32 = chore 8. That turns L2 off and lights L6,
* the 32x19 hood/visor cel ScummVM shows (not chore 9's small helmet).
                 jsr   StartAnim
                 bra   :fine
:ferma           ldx   ActIdx
                 stz   ActMoving,x
                 jsr   FermaPose
                 bra   :fine
* Turning is only a turn: every limb keeps the chore it is on and is
* drawn again facing the other way, which is what SetFacing does. It must
* not put the character back in his standing pose - that would drop the
* limbs another chore had lit, and those are often the whole point of the
* scene: Melissa's hood on the television, the Caponian clerk's disguise
* at the phone company, which the game lights with animateActor 24 and
* never lights again.
* "At once" does not stop who is walking, as in ScummVM: Zak turns on
* himself while he walks to where the crystal lays him down. Zak only.
:subito          lda   IsZak
                 bne   :gira
:verso           ldx   ActIdx
                 stz   ActMoving,x
:gira            lda   AnimDir
                 jsr   SetFacing
:fine            stz   Esito
                 rts

*=======================================================================
* AnimActors - one animation step for everyone
*=======================================================================
* Every limb has its own slice of the command list (from CostStart to
* CostEnd) and walks through it one position at a time. With the high
* bit set the walk stops at the end, otherwise it starts over.
AnimActors       stz   ActIdx
:att             ldx   ActIdx
                 lda   ActCost,x
                 beq   :prossimo
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :prossimo
                 lda   ActVis,x
                 beq   :prossimo
                 jsr   AnimUno
:prossimo        lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :att
                 rts

AnimUno          rep   #$30
                 mx    %00
                 ldx   ActIdx
                 lda   ActMoving,x          ; leftover walk cycle: stand
                 bne   :okcam
                 lda   ActFrame,x
                 bne   :okcam
                 jsr   FermaPose
                 rts
:okcam           ldx   ActIdx
                 lda   ActCost,x            ; this costume's commands
                 jsr   SlotCostume
                 bcc   :cok
                 rts
:cok
                 jsr   BaseCostume
                 ldy   #7
                 lda   [zpStr],y
                 sta   CmdOff
                 stz   LimbNo
:arto            jsr   LimbOff
                 lda   CostPos,x
                 cmp   #$FFFF
                 beq   :avanti
                 and   #$7FFF
                 sta   LimbJ                ; where he is now
                 lda   CmdOff               ; a command with bit 7 set makes
                 clc                        ; a sound (his footsteps)
                 adc   LimbJ
                 tay
                 lda   [zpStr],y
                 and   #$0080
                 beq   :nosnd
                 jsr   SndCnt
:nosnd           lda   CostPos,x
                 and   #$8000
                 sta   LimbExtra            ; the "do not loop" bit
                 bne   :unavolta

                 lda   LimbJ                ; wrapping round
                 cmp   CostEnd,x
                 bcc   :avantiuno
                 lda   CostStart,x
                 bra   :messo
:avantiuno       inc   a
                 bra   :messo

:unavolta        lda   LimbJ                ; to the end and stops there
                 cmp   CostEnd,x
                 beq   :messo
                 inc   a

:messo           ora   LimbExtra
                 sta   CostPos,x

* The picture changed only if the new command points at a different
* frame. A limb sitting on a one-position animation changes nothing, and
* flagging it made the screen redraw on every tick for ever.
                 and   #$7FFF
                 clc
                 adc   CmdOff
                 tay
                 lda   [zpStr],y
                 and   #$007F
                 sta   TmpW
                 cmp   #$0078               ; command $78: sound as well
                 bne   :n78
                 jsr   SndCnt
:n78             lda   CmdOff
                 clc
                 adc   LimbJ
                 tay
                 lda   [zpStr],y
                 and   #$007F
                 cmp   TmpW
                 beq   :avanti
                 jsr   SegnaAttore
:avanti          inc   LimbNo
                 lda   LimbNo
                 cmp   #16
                 bcs   :fine
                 jmp   :arto
:fine            rts

*=======================================================================
* MoveActors - one walking step for whoever is moving
*=======================================================================
* No walk boxes on the way for now: we go in a straight line, one step
* per tick along the longer axis and one now and then along the other,
* keeping the error. That is how you draw a line without dividing.
* Only actors in the room on screen walk: the real engine does the same
* (walkActors checks isInCurrentRoom). Without this check a character
* left halfway across another room kept moving in secret, and the script
* waiting for him woke up in the wrong place. That is how the meteor
* script, left waiting since the intro, started its pan to the mailbox
* while you were already in front of the mansion.
MoveActors       stz   ActIdx
:att             ldx   ActIdx
                 lda   ActMoving,x
                 beq   :prossimo
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :prossimo
                 jsr   MoveUno
:prossimo        lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :att
                 rts

MoveUno          ldx   ActIdx
                 lda   ActDstX,x            ; how much is left
                 sec
                 sbc   ActX,x
                 sta   WalkDX
                 lda   ActDstY,x
                 sec
                 sbc   ActY,x
                 sta   WalkDY
                 ora   WalkDX
                 bne   :cammina
                 brl   ArrivatoQui

:cammina         ldx   ActIdx
                 lda   ActX,x
                 sta   BoxNx                ; before the step, for a revert
                 lda   ActY,x
                 sta   BoxNy
                 lda   WalkDX               ; the sign and the absolute value
                 bpl   :xpos
                 lda   #$FFFF
                 sta   WalkSX
                 lda   #0
                 sec
                 sbc   WalkDX
                 sta   WalkAX
                 bra   :fattox
:xpos            lda   #1
                 sta   WalkSX
                 lda   WalkDX
                 sta   WalkAX
:fattox          lda   WalkDY
                 bpl   :ypos
                 lda   #$FFFF
                 sta   WalkSY
                 lda   #0
                 sec
                 sbc   WalkDY
                 sta   WalkAY
                 bra   :fattoy
:ypos            lda   #1
                 sta   WalkSY
                 lda   WalkDY
                 sta   WalkAY

:fattoy          lda   WalkAX               ; which axis drives the step
                 cmp   WalkAY
                 bcc   :ycomanda

* the horizontal axis is the longer one
                 ldx   ActIdx
                 lda   ActX,x
                 clc
                 adc   WalkSX
                 sta   ActX,x
                 lda   ActErr,x
                 clc
                 adc   WalkAY
                 sta   ActErr,x
                 cmp   WalkAX
                 bcc   :versox
                 sec
                 sbc   WalkAX
                 sta   ActErr,x
                 lda   ActY,x
                 clc
                 adc   WalkSY
                 sta   ActY,x
:versox          bra   :fatto

* the vertical axis is the longer one
:ycomanda        ldx   ActIdx
                 lda   ActY,x
                 clc
                 adc   WalkSY
                 sta   ActY,x
                 lda   ActErr,x
                 clc
                 adc   WalkAX
                 sta   ActErr,x
                 cmp   WalkAY
                 bcc   :versoy
                 sec
                 sbc   WalkAY
                 sta   ActErr,x
                 lda   ActX,x
                 clc
                 adc   WalkSX
                 sta   ActX,x
:versoy          anop

* If this step landed in a walk box, that box is where he is now.
* Zak: a Bresenham step through the air (window to the door, across
* the facade) is not a walk. Try one axis, then the other; if both
* leave the boxes, stay put and ask for another gate.
* Do not zero BoxLockOk: the baker is put on window box 9 ($A0) and
* walks (18,22)->(23,22) inside it. A step with lock=0 cannot see that
* box, RimettiInBox snaps him onto the sidewalk, and the costume is
* drawn down the facade.
:fatto           lda   IsZak
                 bne   :zakfatto
                 jmp   SegnaAttore          ; MM: no box rewrite mid-step
:zakfatto        jsr   LockSeInvis
                 ldx   ActIdx
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :inbox
* Floor walk (office pacing, stairs): a gap cell must not abort
* the trip. ProssimaTappa with ActUltima=1 is :finita, waitForActor
* returns at once, and object 671's 45<->74 loop only flips facing.
                 lda   BoxLockOk
                 beq   :resta
                 lda   WalkAX
                 beq   :soloy
                 ldx   ActIdx
                 lda   BoxNx
                 clc
                 adc   WalkSX
                 sta   ActX,x
                 lda   BoxNy
                 sta   ActY,x
                 sta   BoxQy
                 lda   ActX,x
                 sta   BoxQx
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :inbox
:soloy           lda   WalkAY
                 beq   :fuori
                 ldx   ActIdx
                 lda   BoxNx
                 sta   ActX,x
                 lda   BoxNy
                 clc
                 adc   WalkSY
                 sta   ActY,x
                 sta   BoxQy
                 lda   ActX,x
                 sta   BoxQx
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :inbox
:fuori           ldx   ActIdx
                 lda   BoxNx
                 sta   ActX,x
                 lda   BoxNy
                 sta   ActY,x
                 jsr   RimettiInBox
                 jsr   ProssimaTappa
                 jmp   SegnaAttore
:inbox           ldx   ActIdx
                 sta   ActBox,x
:resta           jmp   SegnaAttore

ArrivatoQui      ldx   ActIdx
                 lda   ActUltima,x          ; was it only a waypoint?
                 bne   :basta
                 jsr   ProssimaTappa
                 ldx   ActIdx
                 lda   ActMoving,x
                 beq   :basta
                 jsr   VersoCammino
                 jmp   SegnaAttore
:basta           ldx   ActIdx
                 stz   ActMoving,x
                 stz   ActErr,x
                 stz   ActUltima,x
                 jsr   FermaPose
                 rts
                 rts

*=======================================================================
* The walk boxes
*=======================================================================
* Every room carries the list of the areas you can walk on. It sits at
* the offset written in byte $15 of the room: first how many there are,
* then eight bytes for each, then the matrix saying how to get from one
* to another.
*
* The eight bytes are, in this order: top y, bottom y, top-left x,
* top-right x, bottom-left x, bottom-right x, a mask and some flags.
* The left and right sides can slope, so a box is a trapezium, not a
* rectangle.
*
* The measures are in script units: x in steps of eight pixels, y in
* steps of two.
*=======================================================================
* LeggiCaselle - take from the room where the table sits
*=======================================================================
LeggiCaselle     stz   NumBox
                 lda   RoomH
                 beq   :fine
                 ldy   #$15
                 lda   [zpRaw],y
                 and   #$00FF
                 beq   :fine
                 sta   BoxOff
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   NumBox
:fine            rts

*=======================================================================
* CasellaN - A = box number. Puts its six numbers in place.
*=======================================================================
CasellaN         asl   a                    ; eight bytes per box, plus
                 asl   a                    ; the count byte
                 asl   a
                 clc
                 adc   BoxOff
                 inc   a
                 sta   BoxPtr
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxUy
                 ldy   BoxPtr
                 iny
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxLy
                 ldy   BoxPtr
                 iny
                 iny
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxUlx
                 ldy   BoxPtr
                 iny
                 iny
                 iny
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxUrx
                 ldy   BoxPtr
                 iny
                 iny
                 iny
                 iny
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxLlx
                 ldy   BoxPtr
                 iny
                 iny
                 iny
                 iny
                 iny
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxLrx
                 rts

*=======================================================================
* LatiACasella - the box's two x edges at height BoxQy
*=======================================================================
* Interpolate between the top edge and the bottom one. The division is
* done by DividiW, the only one in the program.
LatiACasella     lda   BoxLy                ; how tall it is
                 sec
                 sbc   BoxUy
                 sta   BoxDy
                 bne   :inclinata

                 lda   BoxUlx               ; zero high: the top edges
                 sta   BoxSx
                 lda   BoxUrx
                 sta   BoxDx
                 rts

:inclinata       lda   BoxQy                ; how far down we are
                 sec
                 sbc   BoxUy
                 sta   BoxDd

                 lda   BoxLlx               ; the left edge
                 sec
                 sbc   BoxUlx
                 jsr   ScorriLato
                 clc
                 adc   BoxUlx
                 sta   BoxSx

                 lda   BoxLrx               ; and the right one
                 sec
                 sbc   BoxUrx
                 jsr   ScorriLato
                 clc
                 adc   BoxUrx
                 sta   BoxDx
                 rts

*=======================================================================
* ScorriLato - A = how far the side slopes. Returns the part covered.
*=======================================================================
* That is, A times BoxDd divided by BoxDy, keeping the sign.
ScorriLato       cmp   #0                   ; a side that does not slope (most
                 bne   :pende               ; of them): no multiply, no divide
                 rts
:pende           sta   BoxTmp
                 bpl   :positivo
                 eor   #$FFFF               ; make it positive and
                 inc   a                    ; remember the sign
                 sta   BoxTmp2
                 jsr   :conto
                 eor   #$FFFF
                 inc   a
                 rts
:positivo        sta   BoxTmp2
:conto           lda   BoxTmp2
                 sta   MulA
                 lda   BoxDd
                 sta   MulB
                 jsr   MoltiplicaW
                 lda   BoxDy
                 sta   DivB
                 jmp   DividiW

*=======================================================================
* MoltiplicaW - MulA times MulB into ProdLo/ProdHi
*=======================================================================
MoltiplicaW      stz   ProdLo
                 stz   ProdHi
                 ldy   #16
:lp              lda   MulB
                 lsr   a
                 sta   MulB
                 bcc   :salta
                 lda   ProdLo
                 clc
                 adc   MulA
                 sta   ProdLo
                 lda   ProdHi
                 adc   #0
                 sta   ProdHi
:salta           asl   MulA
                 rol   ProdHi               ; the high part of the multiplicand
                 dey
                 bne   :lp
                 rts

*=======================================================================
* DividiW - ProdLo/ProdHi divided by DivB, result in A
*=======================================================================
* Long division, thirty-two bits by sixteen. More than enough: the
* numbers here are room heights, never above a hundred or so.
DividiW          stz   DivR
                 stz   DivQ
                 ldy   #16
:lp              asl   ProdLo               ; the top bit goes into the
                 rol   DivR                 ; remainder
                 lda   DivR
                 cmp   DivB
                 bcc   :piccolo
                 sec
                 sbc   DivB
                 sta   DivR
                 sec
                 bra   :metti
:piccolo         clc
:metti           rol   DivQ
                 dey
                 bne   :lp
                 lda   DivQ
                 rts

*=======================================================================
* DentroCasella - is the point (BoxQx,BoxQy) inside box A?
*=======================================================================
* Carry clear if it is.
* A is the box number: must survive the IsZak test (pha). Without that,
* Zak always probed box 1 and Annie never sat in the locked TV box.
DentroCasella    pha
                 lda   IsZak
                 bne   :zak
                 pla
                 jsr   CasellaN
                 lda   BoxQy
                 cmp   BoxUy
                 bcc   :nomm
                 lda   BoxLy
                 cmp   BoxQy
                 bcc   :nomm
                 jsr   LatiACasella
                 lda   BoxQx
                 cmp   BoxSx
                 bcc   :nomm
                 lda   BoxDx
                 cmp   BoxQx
                 bcc   :nomm
                 clc
                 rts
:nomm            sec
                 rts
:zak             pla
                 jsr   CasellaN
                 ldy   BoxPtr               ; bit 7 = invisible (TV / window).
                 iny                        ; Locked ($40) still counts as
                 iny                        ; inside: ScummVM only blocks
                 iny                        ; walking *into* it (ProssimaTappa).
                 iny
                 iny
                 iny
                 iny
                 lda   [zpRaw],y
                 sta   BoxFlag
                 and   #$0080
                 beq   :sbloccata
                 jsr   SoloPerIlCapo
                 bcc   :aperto
                 lda   BoxLockOk            ; 0: skip locked (walk)
                 beq   :no
                 bra   :aperto              ; 1 or 2: locked matches
:sbloccata       lda   BoxLockOk
                 cmp   #2                   ; 2: only locked (Annie)
                 beq   :no
:aperto          anop
* A locked box ($40) gets no slack: the point must really lie in it. With
* the slack, Seattle's walk point for the tree branch (14,52) fell into
* locked box 4 (one row below) instead of box 6, and Zak could not walk
* into it ("I can't reach it").
                 lda   #1
                 sta   BoxSlack
                 lda   BoxFlag
                 and   #$00C0
                 cmp   #$0040
                 bne   :conslack
                 stz   BoxSlack
:conslack        lda   BoxQy                ; one cell of slack above and on
                 clc
                 adc   BoxSlack             ; the sides: the door, the card
                 cmp   BoxUy                ; and the rug sit on the edge.
                 bcc   :no                  ; No slack below: room 3 stairs
                 lda   BoxLy                ; box0 (mask 3) must not keep the
                 cmp   BoxQy                ; feet at y=Ly+1, or the doorway
                 bcc   :no                  ; trails while walking down.
                 jsr   LatiACasella
                 lda   BoxQx
                 clc
                 adc   BoxSlack
                 cmp   BoxSx
                 bcc   :no
                 lda   BoxDx
                 clc
                 adc   BoxSlack
                 cmp   BoxQx
                 bcc   :no
                 clc
                 rts
:no              sec
                 rts

* If he is standing in a hole between boxes (Zak's desk), put him
* back on the nearest walkable point so getDist is not forever > 2.
RimettiInBox     ldx   ActIdx
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 beq   :fuori
                 rts
:fuori           jsr   AvvicinaPunto
                 lda   BoxScelta
                 cmp   #$FFFF
                 bne   :ok
                 rts
:ok              ldx   ActIdx
                 lda   BoxQx
                 sta   ActX,x
                 lda   BoxQy
                 sta   ActY,x
                 lda   BoxScelta
                 sta   ActBox,x
                 rts

*=======================================================================
* PuntoNellaCasella - A = box. Its point nearest to BoxQx/BoxQy
*=======================================================================
* Comes out in BoxCx/BoxCy. It is enough to keep y between the two
* horizontal edges and then x between the two sides at that height.
PuntoNellaCasella
                 jsr   CasellaN
                 lda   BoxQy
                 cmp   BoxUy
                 bcs   :nonsopra
                 lda   BoxUy
:nonsopra        cmp   BoxLy
                 bcc   :yok
                 lda   BoxLy
:yok             sta   BoxCy

                 lda   BoxQy                ; the sides at that height
                 pha
                 lda   BoxCy
                 sta   BoxQy
                 jsr   LatiACasella
                 pla
                 sta   BoxQy

                 lda   BoxQx
                 cmp   BoxSx
                 bcs   :nonsx
                 lda   BoxSx
:nonsx           cmp   BoxDx
                 bcc   :xok
                 lda   BoxDx
:xok             sta   BoxCx
                 rts

*=======================================================================
* DistanzaPunto - how far (BoxQx,BoxQy) is from (BoxCx,BoxCy)
*=======================================================================
* City-block: the sum of the two differences. No square root is needed
* to decide which box is the nearest.
DistanzaPunto    lda   BoxQx
                 sec
                 sbc   BoxCx
                 bpl   :dx
                 eor   #$FFFF
                 inc   a
:dx              sta   BoxDist
                 lda   BoxQy
                 sec
                 sbc   BoxCy
                 bpl   :dy
                 eor   #$FFFF
                 inc   a
:dy              clc
                 adc   BoxDist
                 rts

*=======================================================================
* SoloPerIlCapo - carry clear if this hidden box is open to this actor
*=======================================================================
* $80 is "invisible", $20 is "the player's own", and the reference reads
* the two together: a box carrying both is hidden from whoever the player
* is driving and open to everybody else. Lou's selling and buying booths
* in room 7 are $A0, and with $80 alone taken as "nobody comes in here"
* he stopped on the near edge of the counter - the destination the script
* gives him, (22,47), is inside that box, and snapping it out of there
* left him two steps short, outside the booth.
* The box in BoxFlag, the actor in ActIdx.
SoloPerIlCapo    lda   BoxFlag
                 and   #$0020
                 beq   :no
                 lda   ActIdx               ; callers must have ActIdx right:
                 lsr   a                    ; a stale one lets the player into
                 cmp   Vars+VO_EGO          ; a box that is not his
                 beq   :no
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* AvvicinaPunto - bring (BoxQx,BoxQy) inside the nearest box
*=======================================================================
* Leaves the chosen box number in BoxScelta, or $FFFF if the room has
* none.
AvvicinaPunto    lda   #$FFFF
                 sta   BoxScelta
                 lda   NumBox
                 bne   :cisono
                 rts

:cisono          stz   BoxI
:dentro          lda   BoxI                 ; is it already walkable?
                 jsr   DentroCasella
                 bcs   :ancora
                 lda   BoxI
                 sta   BoxScelta
                 rts
:ancora          inc   BoxI
                 lda   BoxI
                 cmp   NumBox
                 bcc   :dentro

                 lda   #$7FFF
                 sta   BoxBest
                 stz   BoxI
:cerca           lda   IsZak
                 beq   :misura              ; MM: every box, as before
                 lda   BoxI
                 jsr   CasellaN
                 ldy   BoxPtr               ; bit 7: invisible (room 3 window,
                 iny                        ; TV). Walking must not snap onto
                 iny                        ; it: the matrix then flies down
                 iny                        ; the facade instead of the stairs.
                 iny                        ; Locked ($40) is fine to snap to;
                 iny                        ; ProssimaTappa refuses to enter.
                 iny
                 iny
                 lda   [zpRaw],y
                 sta   BoxFlag
                 and   #$0080
                 beq   :sbloccata
                 jsr   SoloPerIlCapo
                 bcc   :misura
                 lda   BoxLockOk
                 beq   :prossima
                 bra   :misura
:sbloccata       lda   BoxLockOk
                 cmp   #2
                 beq   :prossima
:misura          lda   BoxI
                 jsr   PuntoNellaCasella
                 jsr   DistanzaPunto
                 cmp   BoxBest
                 bcs   :prossima
                 sta   BoxBest
                 lda   BoxCx
                 sta   BoxNx
                 lda   BoxCy
                 sta   BoxNy
                 lda   BoxI
                 sta   BoxScelta

:prossima        inc   BoxI
                 lda   BoxI
                 cmp   NumBox
                 bcs   :scelta
                 brl   :cerca

:scelta          lda   BoxScelta
                 cmp   #$FFFF
                 beq   :fine
                 lda   BoxNx
                 sta   BoxQx
                 lda   BoxNy
                 sta   BoxQy
:fine            rts

*=======================================================================
* CasellaDelPunto - which box is (BoxQx,BoxQy) in? $FFFF if none.
*=======================================================================
CasellaDelPunto  stz   BoxI
:lp              lda   BoxI
                 jsr   DentroCasella
                 bcc   :trovata
                 inc   BoxI
                 lda   BoxI
                 cmp   NumBox
                 bcc   :lp
                 lda   #$FFFF
                 rts
:trovata         lda   BoxI
                 rts

* The box the actor occupies. Walk never assigns locked boxes.
* In Zak a putActor onto a locked box (Annie / Melissa in the TV) must
* keep that box, or they are drawn in front of the set. Maniac
* only looks at walkable boxes.
* Zak putActor can land one cell past a flat box (phone clerk at
* (22,52) vs box 3 at y=50): ScummVM's adjustActorPos snaps onto the
* nearest box so the mask keeps him behind the counter. Without that
* ActBox stays $FFFF and he is drawn in front.
AssegnaCasella   ldx   ActIdx
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :niente
                 lda   NumBox
                 beq   :niente
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 lda   IsZak
                 beq   :walk
                 lda   #2
                 sta   BoxLockOk
                 jsr   CasellaDelPunto
                 stz   BoxLockOk
                 cmp   #$FFFF
                 bne   :ok
:walk            jsr   CasellaDelPunto
:ok              ldx   ActIdx
                 sta   ActBox,x
                 cmp   #$FFFF
                 bne   :niente
                 lda   IsZak
                 beq   :niente
                 jsr   RimettiInBox
:niente          rts

* Maniac: a putActor one step off a flat box (the mummy in the bathtub
* stands at y 48, the box is the line y 46) must still take that box's
* mask or the curtain does not hide him. Only the box is kept, the
* actor does not move, and only when it is really close.
MmBoxVicina      ldx   ActIdx
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :no
                 lda   NumBox
                 beq   :no
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :no
                 jsr   AvvicinaPunto
                 lda   BoxScelta
                 cmp   #$FFFF
                 beq   :no
                 lda   BoxBest
                 cmp   #4
                 bcs   :no
                 ldx   ActIdx
                 lda   BoxScelta
                 sta   ActBox,x
:no              rts

*=======================================================================
* ProssimaCasella - from BoxDa to BoxA, which box to cross next
*=======================================================================
* The matrix sits right after the list of boxes: first one index per row,
* then the rows. The value is the box to cross, or $FF if there is no
* way through.
ProssimaCasella  lda   BoxDa
                 cmp   BoxA
                 bne   :cerca
                 rts                        ; already there
:cerca           lda   BoxOff               ; where the matrix starts
                 inc   a
                 sta   BoxMat
                 lda   NumBox
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   BoxMat
                 sta   BoxMat

                 lda   BoxMat               ; the row index
                 clc
                 adc   BoxDa
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 clc
                 adc   BoxMat
                 adc   NumBox
                 clc
                 adc   BoxA
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 cmp   #$00FF
                 beq   :niente
                 rts
:niente          lda   #$FFFF
                 rts

*=======================================================================
* VersoCammino - which way a walking character looks
*=======================================================================
* Decided once, when the walk starts, and kept for the whole trip.
* Deciding it at every step turns the character to face front whenever a
* step touches the vertical, and it shows badly.
VersoCammino     ldx   ActIdx
                 lda   ActDstX,x
                 sec
                 sbc   ActX,x
                 sta   WalkDX
                 lda   ActDstY,x
                 sec
                 sbc   ActY,x
                 sta   WalkDY
                 lda   WalkDX
                 bpl   :dx1
                 eor   #$FFFF
                 inc   a
:dx1             sta   WalkAX
                 lda   WalkDY
                 bpl   :dy1
                 eor   #$FFFF
                 inc   a
:dy1             sta   WalkAY
                 lda   WalkAX
                 cmp   WalkAY
                 bcc   :vert
                 lda   WalkDX               ; the horizontal drives
                 bmi   :sx
                 lda   #1
                 bra   :messo
:sx              lda   #0
                 bra   :messo
:vert            lda   WalkDY
                 bmi   :su
                 lda   #2
                 bra   :messo
:su              lda   #3
:messo           jmp   SetFacing

*=======================================================================
* hWalkTo ($1E) - walkActorTo
*=======================================================================
hWalkTo          jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   ActArg
                 jsr   VOB3
                 sta   ActArg2
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :niente
                 stx   ActIdx
                 jsr   AvviaCamminoQui
:niente          stz   Esito
                 rts

*=======================================================================
* AvviaCammino - ActNo towards (ActArg,ActArg2)
*=======================================================================
AvviaCammino     lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 stx   ActIdx
                 jmp   AvviaCamminoQui
:fine            rts

*=======================================================================
* AvviaCamminoQui - as above, but ActIdx is already set
*=======================================================================
* The destination has to be brought inside the walkable area, and we note
* which box it landed in: the trip is made box by box.
* If he already stands on a locked/invisible box (putActor: baker in
* the window, Annie in the TV), walking must keep that box. Snapping
* it to the sidewalk sent the baker out of his box and made the room-3
* matrix fly down the facade. Other walks still skip bit-7 boxes.
LockSeInvis      stz   BoxLockOk
                 ldx   ActIdx
                 lda   ActBox,x
                 cmp   #$FFFF
                 beq   :no
                 cmp   NumBox
                 bcs   :no
                 jsr   CasellaN
                 lda   BoxPtr
                 clc
                 adc   #7
                 tay
                 lda   [zpRaw],y
                 and   #$0080               ; invisible only (baker / TV)
                 beq   :no
                 lda   #1
                 sta   BoxLockOk
:no              rts

* Room 0 is no room: there is no walk-box table to search, and a script that
* is still walking somebody while the game is between rooms (F5 skipping
* the intro: the boss scene goes on a moment after loadRoom(0)) would spin
* in the box search for ever. Nothing to walk on, so nobody walks.
AvviaCamminoQui  lda   CurRoom
                 bne   :stanza
                 ldx   ActIdx
                 stz   ActMoving,x
                 rts
:stanza          lda   IsZak
                 bne   :zak
                 lda   ActArg
                 sta   BoxQx
                 lda   ActArg2
                 sta   BoxQy
                 jsr   AvvicinaPunto
                 ldx   ActIdx
                 lda   BoxQx
                 sta   ActFinX,x
                 lda   BoxQy
                 sta   ActFinY,x
                 lda   BoxScelta
                 sta   ActBoxFin,x
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :mmbox
                 jsr   AvvicinaPunto
                 lda   BoxScelta
:mmbox           ldx   ActIdx
                 sta   ActBox,x
                 stz   ActUltima,x
                 stz   ActErr,x
                 lda   #1
                 sta   ActMoving,x
                 jsr   ProssimaTappa
                 ldx   ActIdx
                 lda   ActMoving,x
                 bne   :mmsicam
                 jmp   FermaPose            ; see the note in the Zak branch
:mmsicam         lda   ActDstX,x
                 cmp   ActX,x
                 bne   :mmcam
                 lda   ActDstY,x
                 cmp   ActY,x
                 bne   :mmcam
                 jmp   ArrivatoQui
:mmcam           jsr   VersoCammino
                 lda   #0
                 jsr   StartAnim
:mmfine          rts
:zak             jsr   LockSeInvis
                 lda   ActArg
                 sta   BoxQx
                 lda   ActArg2
                 sta   BoxQy
                 jsr   AvvicinaPunto
                 ldx   ActIdx
                 lda   ActArg
                 sec
                 sbc   BoxQx
                 bpl   :dax
                 eor   #$FFFF
                 inc   a
:dax             sta   WalkAX
                 lda   ActArg2
                 sec
                 sbc   BoxQy
                 bpl   :day
                 eor   #$FFFF
                 inc   a
:day             cmp   WalkAX
                 bcs   :dmag
                 lda   WalkAX
:dmag            cmp   #2
                 bcs   :usasnapp
                 lda   ActArg
                 sta   BoxQx
                 lda   ActArg2
                 sta   BoxQy
:usasnapp        ldx   ActIdx
                 lda   BoxQx
                 sta   ActFinX,x
                 lda   BoxQy
                 sta   ActFinY,x
                 lda   BoxScelta
                 sta   ActBoxFin,x

                 lda   ActX,x               ; and where we start from
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 jsr   CasellaDelPunto
                 cmp   #$FFFF
                 bne   :hocasella
                 jsr   AvvicinaPunto        ; outside them all: the nearest
                 ldx   ActIdx               ; and stand on it, or every walk
                 lda   BoxQx                ; from a gap (the desk in room 1)
                 sta   ActX,x               ; starts and ends on the same
                 lda   BoxQy                ; snapped point and never moves.
                 sta   ActY,x
                 lda   BoxScelta
:hocasella       ldx   ActIdx
                 sta   ActBox,x
                 stz   ActUltima,x
                 stz   ActErr,x
                 stz   ActStuck,x
                 lda   #1
                 sta   ActMoving,x
                 jsr   ProssimaTappa
* The trip was over before it began - he is already standing on the
* point he was sent to. We had set ActMoving to 1 a moment ago and
* ProssimaTappa has just cleared it, so nobody is left to put him back
* on his feet: the legs keep the chore of the walk he had just finished
* and go on moving on the spot. In front of the television, where the
* script sends him twice to the same place, that is where Zak kept
* walking after he had arrived.
                 ldx   ActIdx
                 lda   ActMoving,x
                 bne   :sicam
                 jmp   FermaPose
:sicam           lda   ActDstX,x            ; already there: do not start
                 cmp   ActX,x               ; the walk cycle on the spot
                 bne   :cammina
                 lda   ActDstY,x
                 cmp   ActY,x
                 bne   :cammina
                 jmp   ArrivatoQui
:cammina         jsr   VersoCammino
                 lda   #0                   ; the walking frame
                 jsr   StartAnim
:fine            rts

*=======================================================================
* ProssimaTappa - where to go now, within the trip
*=======================================================================
* If we are already in the destination box, head straight for the goal.
* Otherwise ask the matrix which box to cross, find that box's point
* nearest to where we are, and then bring it back onto the edge of the
* box we are in: that edge point is the one to reach.
ProssimaTappa    lda   IsZak
                 beq   :mm
                 brl   :zak
:mm              stz   TappaGiri
                 ldx   ActIdx
                 lda   ActUltima,x
                 beq   :mmav
                 brl   :finita
:mmav            lda   ActBoxFin,x
                 cmp   #$FFFF
                 bne   :mmfinok
                 brl   :dritto
:mmfinok         cmp   ActBox,x
                 bne   :mmpath
                 brl   :dritto
:mmpath          sta   BoxA
                 lda   ActBox,x
                 sta   BoxDa
                 jsr   ProssimaCasella
                 cmp   #$FFFF
                 bne   :mmprox
                 brl   :dritto
:mmprox          sta   BoxProx
                 ldx   ActIdx
                 cmp   ActBox,x
                 bne   :mmcross
* The matrix says "next box: the one you are in" for a box that has no way
* in (the bathtub, row of its own): do not walk straight into it. Go to
* the point of this box nearest to the goal and stop there.
                 lda   ActFinX,x
                 sta   BoxQx
                 lda   ActFinY,x
                 sta   BoxQy
                 lda   ActBox,x
                 jsr   PuntoNellaCasella
                 ldx   ActIdx
                 lda   BoxCx
                 sta   ActDstX,x
                 lda   BoxCy
                 sta   ActDstY,x
                 lda   #1
                 sta   ActUltima,x
                 stz   ActErr,x
                 brl   :controlla
* Two legs, as the reference's p2/p3: to the edge of this box facing the
* next one, then one step into the next. Heading from the edge straight
* for the gate after that cut the corner between two boxes that do not
* touch (a row of air under the stairs); and a kid already standing on
* that edge got dest = here, which fell through to walking straight at
* the goal, across everything.
:mmcross         ldx   ActIdx
                 lda   ActX,x
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 lda   BoxProx              ; the next box's point nearest us
                 jsr   PuntoNellaCasella
                 lda   BoxCx
                 sta   TappaPx
                 sta   BoxQx
                 lda   BoxCy
                 sta   TappaPy
                 sta   BoxQy
                 ldx   ActIdx
                 lda   ActBox,x             ; and this box's point nearest that
                 jsr   PuntoNellaCasella
                 ldx   ActIdx
                 stz   ActErr,x
                 lda   BoxCx
                 cmp   ActX,x
                 bne   :mmbordo
                 lda   BoxCy
                 cmp   ActY,x
                 bne   :mmbordo
                 lda   TappaPx              ; on the edge already: step in
                 sta   ActDstX,x
                 lda   TappaPy
                 sta   ActDstY,x
                 lda   BoxProx
                 sta   ActBox,x
                 lda   TappaPx
                 cmp   ActX,x
                 bne   :mmctrl
                 lda   TappaPy
                 cmp   ActY,x
                 bne   :mmctrl
                 inc   TappaGiri            ; in both boxes at once: on to
                 lda   TappaGiri            ; the one after, a box at most
                 cmp   NumBox               ; each time round
                 bcs   :mmctrl
                 brl   :mmav
:mmbordo         lda   BoxCx
                 sta   ActDstX,x
                 lda   BoxCy
                 sta   ActDstY,x
:mmctrl          ldx   ActIdx
                 lda   ActDstX,x
                 cmp   ActX,x
                 beq   :mmy
                 brl   :muovi
:mmy             lda   ActDstY,x
                 cmp   ActY,x
                 beq   :mmult
                 brl   :muovi
:mmult           lda   ActUltima,x
                 beq   :mmagain
                 brl   :finita
:mmagain         brl   :dritto
:zak             ldx   ActIdx
                 lda   ActBox,x
                 cmp   #$FFFF
                 bne   :c_box
                 jsr   RimettiInBox
:c_box           ldx   ActIdx
                 lda   ActUltima,x
                 beq   :avanti
                 brl   :finita
:avanti          lda   ActBoxFin,x
                 cmp   #$FFFF
                 bne   :finok
                 brl   :dritto
:finok           cmp   ActBox,x
                 bne   :path
                 brl   :dritto
:path            sta   BoxA
                 lda   ActBox,x
                 sta   BoxDa
                 jsr   ProssimaCasella
                 cmp   #$FFFF
                 bne   :c_prox
                 brl   :dritto              ; no matrix: walk straight
:c_prox          sta   BoxProx
* ScummVM Actor_v2: cannot walk into a kBoxLocked ($40) box
* (phone-company counter door = room 4 box 2). Stop here.
                 jsr   CasellaN
                 lda   BoxPtr
                 clc
                 adc   #7
                 tay
                 lda   [zpRaw],y
                 and   #$0040
                 beq   :okprox
                 ldx   ActIdx               ; stop at the gate, do not enter
                 stz   ActMoving,x
                 stz   ActUltima,x
                 stz   ActErr,x
                 jsr   FermaPose
                 rts
:okprox          ldx   ActIdx
                 lda   BoxProx
                 cmp   ActBox,x             ; "stay in this box": go to
                 bne   :gate                ; the goal, do not spin here
                 brl   :dritto
:gate            ldx   ActIdx               ; the point of the next
                 lda   ActX,x               ; box nearest to us
                 sta   BoxQx
                 lda   ActY,x
                 sta   BoxQy
                 lda   BoxProx
                 jsr   PuntoNellaCasella
                 lda   BoxCx                ; and from there back to the edge
                 sta   BoxQx                ; of the current box
                 lda   BoxCy
                 sta   BoxQy
                 ldx   ActIdx
                 lda   ActBox,x
                 jsr   PuntoNellaCasella
                 ldx   ActIdx
                 lda   BoxCx
                 sta   ActDstX,x
                 lda   BoxCy
                 sta   ActDstY,x
                 lda   BoxProx              ; already in the next box, as MM
                 sta   ActBox,x
                 stz   ActErr,x
                 bra   :controlla

:dritto          ldx   ActIdx
                 lda   ActFinX,x
                 sta   ActDstX,x
                 lda   ActFinY,x
                 sta   ActDstY,x
                 lda   #1
                 sta   ActUltima,x
                 stz   ActErr,x

:controlla       ldx   ActIdx               ; if already there, no step
                 lda   ActDstX,x
                 cmp   ActX,x
                 bne   :muovi
                 lda   ActDstY,x
                 cmp   ActY,x
                 bne   :muovi
                 lda   ActUltima,x
                 bne   :finita
* Standing on the gate already: from here straight at the goal, unless a
* locked box lies on the way there. Zak went through the bars of the cell
* in Kathmandu and could not come out.
                 jsr   StradaChiusa
                 bcc   :vadritto
                 ldx   ActIdx
                 stz   ActUltima,x
                 stz   ActErr,x
                 stz   ActMoving,x
                 jmp   FermaPose
:vadritto        brl   :dritto
:finita          ldx   ActIdx
                 stz   ActMoving,x
                 rts
:muovi           lda   #1
                 sta   ActMoving,x
                 rts

* StradaChiusa - carry set if the way from ActBox to ActBoxFin goes into a
* locked box ($40). Zak only.
StradaChiusa     lda   IsZak
                 beq   :no
                 stz   TappaGiri
                 ldx   ActIdx
                 lda   ActBoxFin,x
                 cmp   #$FFFF
                 beq   :no
                 sta   BoxA
                 lda   ActBox,x
                 cmp   #$FFFF
                 beq   :no
:giro            sta   BoxDa
                 cmp   BoxA
                 beq   :no
                 jsr   ProssimaCasella
                 cmp   #$FFFF
                 beq   :no
                 cmp   BoxDa
                 beq   :no
                 sta   BoxProx
                 jsr   CasellaN
                 lda   BoxPtr
                 clc
                 adc   #7
                 tay
                 lda   [zpRaw],y
                 and   #$0040
                 bne   :si
                 inc   TappaGiri
                 lda   TappaGiri
                 cmp   NumBox
                 bcs   :no
                 lda   BoxProx
                 bra   :giro
:si              sec
                 rts
:no              clc
                 rts

*=======================================================================
* hWaitActor ($3B) - wait until he has finished walking
*=======================================================================
* ActDst is the current gate, not the walk point. Script 2 calls this
* every frame, and MainLoop runs scripts BEFORE MoveActors. The frame
* he steps onto a gate, dest==pos but ProssimaTappa has not run yet:
* treating that as "arrived" stopped him in the bedroom one box short
* of the door (30,55 instead of 35,56). Wait on ActMoving only.
hWaitActor       jsr   VOB1
                 jsr   ActIndex
                 bcs   :libero
                 lda   ActMoving,x
                 beq   :libero
                 lda   IsZak
                 beq   :aspetta
                 lda   ActRoom,x            ; Zak: left the room, he is done
                 cmp   CurRoom
                 beq   :aspetta
                 stz   ActMoving,x
                 bra   :libero
:aspetta         dec   PC                   ; put the opcode back and
                 dec   PC                   ; yield again
                 lda   #CEDI
                 sta   Esito
                 rts
:libero          stz   Esito
                 rts

*=======================================================================
* hGetActX ($43) / hGetActY ($23)
*=======================================================================
hGetActX         jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :zero
                 lda   ActX,x
                 bra   :metti
:zero            lda   #0
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hGetActY         jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :zero
                 lda   ActY,x
                 bra   :metti
:zero            lda   #0
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* RiscriviCred - the sound credit line, rewritten for the IIGS
*=======================================================================
* In the credits the game says "IBM sounds by": on this machine that
* makes no sense. If that line is recognised, ours goes in its place,
* keeping the names of whoever wrote it.
RiscriviCred     ldx   #0
:cerca           lda   MsgText,x            ; last letter of a word has $80
                 and   #$007F
                 cmp   #'I'
                 bne   :avanti
                 lda   MsgText+1,x
                 and   #$007F
                 cmp   #'B'
                 bne   :avanti
                 lda   MsgText+2,x
                 and   #$007F
                 cmp   #'M'
                 beq   :ibm
:avanti          inx
                 cpx   #MSGMAX-3
                 bcc   :cerca
                 ldx   #0
:cerca2          lda   MsgText,x            ; only the music names
                 and   #$007F               ; ("... Hayes, & Dave Warhol")
                 cmp   #'H'                 ; "Kane" also sits on the
                 bne   :av2                 ; design and program lines
                 lda   MsgText+1,x
                 and   #$007F
                 cmp   #'a'
                 bne   :av2
                 lda   MsgText+2,x
                 and   #$007F
                 cmp   #'y'
                 beq   :nomi
:av2             inx
                 cpx   #MSGMAX-3
                 bcc   :cerca2
                 rts

:ibm             lda   #MsgIIGS
                 sta   zpStr
                 lda   #^MsgIIGS
                 sta   zpStr+2
                 jmp   CopiaMsg

:nomi            lda   #MsgPuntini          ; Maniac keeps its dots
                 sta   zpStr
                 lda   #^MsgPuntini
                 sta   zpStr+2
                 jmp   CopiaMsg

*=======================================================================
* CopiaMsg - bring the string zpStr points at into MsgText
*=======================================================================
CopiaMsg         ldy   #0
:lp              lda   [zpStr],y
                 and   #$00FF
                 sep   #$20
                 mx    %10
                 sta   MsgText,y
                 rep   #$20
                 mx    %00
                 beq   :fatta
                 iny
                 cpy   #MSGMAX-1
                 bcc   :lp
:fatta           sty   MsgLen
                 rts

*=======================================================================
* RidisegnaAttori - put whoever moves back in place
*=======================================================================
* The room buffer holds background, objects and characters already
* assembled. When a character moves he has to be erased from where he
* was (that is, the background and any lit objects there put back) and
* redrawn where he is now. We take a rectangle wide enough to hold him:
* forty-eight by seventy around the feet.
ATTW             =     80
ATTH             =     96

RidisegnaAttori  rep   #$30
                 mx    %00
                 lda   RoomH
                 bne   :c_e
                 rts
:c_e             lda   ActDirty
                 bne   :lavoro
                 rts

* Two passes. In the first, dirty characters (and anyone whose box
* touches theirs) are erased from where they were. Then only those are
* redrawn. Idle people on the other side of the room stay in the buffer.
:lavoro          lda   ActTutti
                 beq   :pochi
                 jsr   MarcaTuttiAttori
                 bra   :via
:pochi           jsr   EspandiAttori
:via             stz   ActDirty
                 stz   ActTutti
                 stz   ActIdx
:pulisci         jsr   AttoreInScena
                 bcs   :pross1
                 ldx   ActIdx
                 lda   ActSporco,x
                 beq   :pross1
                 jsr   ScatolaVecchia
                 bcs   :pross1
                 jsr   CancRett
                 lda   DstX
                 sta   AggX
                 lda   DstY
                 sta   AggY
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   AggR
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   AggB
                 jsr   RidisSeServe

* RidisegnaRett has just put back the objects that touched the piece,
* and for each one it left its own box in DstX/BlkW: marking that would
* send the object to the screen instead of the place the character left,
* and the old silhouette would stay there (the trail).
                 lda   AggX
                 sta   DstX
                 lda   AggY
                 sta   DstY
                 lda   AggR
                 sec
                 sbc   AggX
                 sta   BlkW
                 lda   AggB
                 sec
                 sbc   AggY
                 sta   BlkH
                 jsr   ScuroFuori           ; outside the beam it is dark
                 jsr   SegnaRett
:pross1          lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :pulisci

                 jsr   DrawAttoriSporchi

                 stz   ActIdx
:segna           jsr   AttoreInScena
                 bcs   :pross2
                 ldx   ActIdx
                 lda   ActSporco,x
                 beq   :pulito
                 jsr   ScatolaVecchia
                 bcs   :pulito
                 jsr   SegnaRett
:pulito          ldx   ActIdx
                 stz   ActSporco,x
:pross2          lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :segna
                 rts

*=======================================================================
* SegnaAttore - this actor's picture changed
*=======================================================================
SegnaAttore      ldx   ActIdx
                 lda   #1
                 sta   ActSporco,x
                 sta   ActDirty
                 rts

MarcaTuttiAttori lda   ActIdx
                 pha
                 stz   ActIdx
:lp              jsr   AttoreInScena
                 bcs   :avanti
                 ldx   ActIdx
                 lda   #1
                 sta   ActSporco,x
:avanti          lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :lp
                 pla
                 sta   ActIdx
                 rts

* Two passes: a dirty walker must also refresh whoever he walks onto
* (new feet) and whoever he leaves (old box).
EspandiAttori    lda   #2
                 sta   EspandiN
:pass            lda   ActIdx
                 pha
                 stz   ActIdx
:lp              jsr   AttoreInScena
                 bcs   :avanti
                 ldx   ActIdx
                 lda   ActSporco,x
                 beq   :avanti
                 jsr   ScatolaVecchia
                 bcs   :piedi
                 jsr   CopiaDstAgg
                 jsr   MarcaToccatiDaAgg
:piedi           jsr   ScatolaPiedi
                 bcs   :avanti
                 jsr   CopiaDstAgg
                 jsr   MarcaToccatiDaAgg
:avanti          lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :lp
                 pla
                 sta   ActIdx
                 dec   EspandiN
                 bne   :pass
                 rts

CopiaDstAgg      lda   DstX
                 sta   AggX
                 lda   DstY
                 sta   AggY
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   AggR
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   AggB
                 rts

* Both boxes, for the same reason as MarcaToccatiTutti: the box he was
* last drawn in and the one he stands in now. Asking only the old one
* misses whoever has moved since, and the piece of him that the walker's
* cleanup just rubbed out is never put back.
MarcaToccatiDaAgg lda  ActIdx
                 sta   TmpAct
                 stz   ActScan
:lp              lda   ActScan
                 cmp   TmpAct
                 beq   :avanti
                 sta   ActIdx
                 jsr   AttoreInScena
                 bcs   :avanti
                 jsr   ScatolaVecchia
                 bcs   :piedi
                 jsr   IntersecaAgg
                 bcc   :segna
:piedi           jsr   ScatolaPiedi
                 bcs   :avanti
                 jsr   IntersecaAgg
                 bcs   :avanti
:segna           ldx   ActScan
                 lda   #1
                 sta   ActSporco,x
:avanti          lda   ActScan
                 clc
                 adc   #2
                 sta   ActScan
                 cmp   #NACT*2
                 bcc   :lp
                 lda   TmpAct
                 sta   ActIdx
                 rts

* Like MarcaToccatiDaAgg but with nobody left out: for a piece of room
* that changed on its own (an object lighting up), not for a character
* who moved.
* Both boxes have to be asked about: the one he was last drawn in and the
* one he stands in now. A character who has moved since the last frame
* has a stale old box, and if only that is tested the piece of him the
* object's square just rubbed out is never put back - a shoulder, the
* neck under a head. Whoever walks is exactly the one who needs it.
MarcaToccatiTutti lda  ActIdx
                 pha
                 stz   ActScan
:lp              lda   ActScan
                 sta   ActIdx
                 jsr   AttoreInScena
                 bcs   :avanti
                 jsr   ScatolaVecchia
                 bcs   :piedi
                 jsr   IntersecaAgg
                 bcc   :segna
:piedi           jsr   ScatolaPiedi
                 bcs   :avanti
                 jsr   IntersecaAgg
                 bcs   :avanti
:segna           ldx   ActScan
                 lda   #1
                 sta   ActSporco,x
:avanti          lda   ActScan
                 clc
                 adc   #2
                 sta   ActScan
                 cmp   #NACT*2
                 bcc   :lp
                 pla
                 sta   ActIdx
                 rts

* Carry set if Dst rectangle misses Agg.
IntersecaAgg     lda   DstX
                 cmp   AggR
                 bcs   :no
                 lda   DstX
                 clc
                 adc   BlkW
                 cmp   AggX
                 beq   :no
                 bcc   :no
                 lda   DstY
                 cmp   AggB
                 bcs   :no
                 lda   DstY
                 clc
                 adc   BlkH
                 cmp   AggY
                 beq   :no
                 bcc   :no
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* CancellaAttore - rub character ActIdx off the room he is in
*=======================================================================
* The same two steps the redrawing pass uses for somebody who has moved:
* the background and the objects go back over the box he last occupied,
* and that box is marked so it reaches the screen. Then the box is
* emptied, so nothing tries to clean it a second time.
CancellaAttore   lda   ActVis,x
                 bne   :c_e
                 rts
:c_e             jsr   ScatolaVecchia
                 bcc   :c_ebox
                 rts
:c_ebox          jsr   CancRett
                 lda   DstX
                 sta   AggX
                 lda   DstY
                 sta   AggY
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   AggR
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   AggB
                 jsr   RidisSeServe
* Whoever else stands in that box has just been rubbed out along with
* him, so he has to be put back: the same marking the object path does
* after it cleans a square. Without it the character left behind keeps
* the hole - the top of Zak's head where the baker's box covered it -
* until the whole room is composed again. MarcaToccatiTutti leaves
* DstX/BlkW behind it, so the rectangle for SegnaRett is taken from
* Agg* afterwards, which is where it was read from anyway.
                 jsr   MarcaToccatiTutti
                 lda   #1                   ; marking alone is not enough:
                 sta   ActDirty             ; the pass starts from this
                 ldx   ActIdx               ; not the one who is leaving
                 stz   ActSporco,x
                 lda   AggX
                 sta   DstX
                 lda   AggY
                 sta   DstY
                 lda   AggR
                 sec
                 sbc   AggX
                 sta   BlkW
                 lda   AggB
                 sec
                 sbc   AggY
                 sta   BlkH
                 jsr   SegnaRett
                 ldx   ActIdx               ; nothing left to clean here
                 lda   #0
                 sta   ActBX1,x
                 sta   ActBX2,x
                 sta   ActBY1,x
                 sta   ActBY2,x
                 rts

*=======================================================================
* AttoreInScena - carry clear if actor ActIdx should be drawn
*=======================================================================
AttoreInScena    ldx   ActIdx
                 lda   ActCost,x
                 beq   :no
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :no
                 lda   ActVis,x
                 beq   :no
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* ScatolaVecchia - puts the actor's box into DstX/DstY/BlkW/BlkH
*=======================================================================
* Carry set if it is empty (he has not drawn anything yet).
* The box to clean is the one measured the last time the actor was
* drawn: exact by construction. If it is empty nothing was drawn, so
* there is nothing to erase.
SPRW             =     88             ; the whole body, not just the feet
SPRH             =     120            ; a 176-wide box redrew the room
*                                     ; and the pointer blinked

ScatolaVecchia   ldx   ActIdx
                 lda   ActBX2,x
                 sec
                 sbc   ActBX1,x
                 beq   :grande
                 bmi   :grande
                 sta   BlkW
                 cmp   #200                 ; a bad limb must not dirty
                 bcs   :grande              ; the whole room
                 lda   ActBY2,x
                 sec
                 sbc   ActBY1,x
                 beq   :grande
                 bmi   :grande
                 sta   BlkH
                 cmp   #200
                 bcs   :grande
                 lda   ActBX1,x
                 sta   DstX
                 lda   ActBY1,x
                 sta   DstY
                 jmp   GonfiaScatola

:grande          jmp   ScatolaPiedi
:vuota           sec
                 rts

ScatolaPiedi     ldx   ActIdx
                 lda   ActX,x
                 asl   a
                 asl   a
                 asl   a
                 sec
                 sbc   #40
                 bpl   :sx
                 lda   #0
:sx              and   #$FFFC
                 sta   DstX
                 clc
                 adc   #SPRW
                 cmp   RoomW
                 bcc   :dx
                 lda   RoomW
:dx              sec
                 sbc   DstX
                 sta   BlkW
                 beq   :vuota
                 bmi   :vuota
                 ldx   ActIdx
                 lda   ActY,x
                 asl   a
                 pha
                 lda   IsZak
                 beq   :noelev
                 pla
                 sec
                 sbc   ActElev,x            ; he may be in the air
                 pha
:noelev          pla
                 sec
                 sbc   #104
                 bpl   :su
                 lda   #0
:su              sta   DstY
                 clc
                 adc   #SPRH
                 cmp   RoomH
                 bcc   :giu
                 lda   RoomH
:giu             cmp   #ROOMROWS
                 bcc   :giu2
                 lda   #ROOMROWS
:giu2            sec
                 sbc   DstY
                 sta   BlkH
                 beq   :vuota
                 bmi   :vuota
                 clc
                 rts
:vuota           sec
                 rts

* A walk step is eight pixels, and the next frame's arm sticks out
* past the box we measured. Grow it or the old picture stays behind.
GonfiaScatola    lda   DstX
                 sec
                 sbc   #8
                 bpl   :sx
                 lda   #0
:sx              and   #$FFFC
                 sta   DstX
                 lda   BlkW
                 clc
                 adc   #16
                 sta   BlkW
                 lda   DstX
                 clc
                 adc   BlkW
                 cmp   RoomW
                 bcc   :dxok
                 lda   RoomW
                 sec
                 sbc   DstX
                 sta   BlkW
:dxok            lda   DstY
                 sec
                 sbc   #8
                 bpl   :su
                 lda   #0
:su              sta   DstY
                 lda   BlkH
                 clc
                 adc   #16
                 sta   BlkH
                 lda   DstY
                 clc
                 adc   BlkH
                 cmp   #ROOMROWS
                 bcc   :ok
                 lda   #ROOMROWS
                 sec
                 sbc   DstY
                 sta   BlkH
:ok              lda   BlkW
                 beq   :vuota
                 bmi   :vuota
                 lda   BlkH
                 beq   :vuota
                 bmi   :vuota
                 clc
                 rts
:vuota           sec
                 rts

*=======================================================================
* hCutscene ($40) / hEndCut ($C0)
*=======================================================================
* A scene to watch: the cursor state is put aside, the pending sentence
* is cleared and everything is frozen. At the end it is all put back and
* the camera attaches to the player character again.
* A scene takes over the screen: how the game was - the room, the camera,
* the cursor - is put aside so that endCutscene can restore it. Without
* the room, the disk screen never came back: it sat there with room 50
* still on it.
hCutscene        lda   IsZak
                 beq   :mm
                 inc   CutLiv
                 lda   UserIface
                 sta   CutIface
:mm              lda   Vars+VO_CURSOR
                 sta   CutCursor
                 lda   CurRoom
                 sta   CutRoom
                 lda   CamMode
                 sta   CutCam
                 stz   Vars+VO_CURSOR
                 stz   SentN                ; the waiting sentence is void
                 lda   #SCR_SENT
                 jsr   FermaScript
                 jsr   ResetSentence
                 jsr   Congela
                 stz   Esito
                 rts

hEndCut          jsr   Scongela
                 lda   IsZak
                 beq   :gia
                 lda   CutLiv
                 beq   :gia
                 dec   CutLiv
:gia             stz   OvrPC
                 lda   CutCam
                 sta   CamMode
                 cmp   #CAM_SEGUI
                 bne   :stanza
                 lda   Vars+VO_EGO          ; following the player character means
                 jsr   FollowCamera         ; mean going where he is
                 bra   :cursore
:stanza          lda   CutRoom
                 beq   :ego                 ; it began with no room at all
                 cmp   CurRoom
                 beq   :cursore
                 jsr   ChangeRoom
                 bra   :cursore
* Room 0 is no room: a scene that was opened before any room was loaded
* (the F5 that skips Zak's intro: the game-start script puts the disk screen
* on top of it) must not take us back to a black screen. Go where the
* player character is, as when the camera follows him.
:ego             lda   #CAM_SEGUI
                 sta   CamMode
                 lda   Vars+VO_EGO
                 jsr   FollowCamera
:cursore         lda   CutCursor
                 cmp   #3
                 bcc   :ok
                 lda   #3
:ok              sta   Vars+VO_CURSOR
                 lda   IsZak
                 beq   :nienteui
                 lda   CutIface
                 bne   :iface
                 lda   #$00E0
:iface           sta   UserIface
:nienteui        lda   #1
                 sta   Redraw
                 sta   PanDirty
                 sta   VerbsDirty
* On entering the disk screen the game deletes the verb panel to make
* room for the list of saved games, and on the way out it does not
* rebuild it: in the original interpreter the "user state" handling took
* care of that, and I have none. ScrVerbi is 164 (Maniac) or 19 (Zak).
* Zak room 50's exit also starts 19; starting it here covers Cancel paths
* where the camera was already following and FollowCamera left via ego.
                 lda   DiscoAperto
                 beq   :niente
                 stz   DiscoAperto
                 lda   ScrVerbi
                 jsr   StartScript
:niente          stz   Esito
                 rts

*=======================================================================
* hOverride ($58) - the way out of a scene.
*=======================================================================
* It is there for whoever presses ESC: it records where to jump back to.
* But the important part is that the jump that follows must NOT be
* executed: it is the shortcut for skipping the scene, not the normal
* flow. So it is stepped over (one opcode byte plus the displacement
* word). Without this the whole live part of the script is skipped - the
* choice of the kids, for instance.
hOverride        stz   Vars+VO_OVERRIDE     ; not skipped, until ESC
                 lda   PC
                 sta   OvrPC
                 lda   CurSlot
                 sta   OvrSlot
                 jsr   FetchB
                 jsr   FetchW
                 stz   Esito
                 rts

*=======================================================================
* hWaitMsg - wait until the message on screen has finished
*=======================================================================
* We step back one byte and yield: next time round the script reads this
* same opcode again. That is what the original engine does.
hWaitMsg         lda   Vars+VO_HAVEMSG
                 beq   :libero
                 dec   PC
                 lda   #CEDI
                 sta   Esito
                 rts
:libero          stz   Esito
                 rts

hStop            lda   #FINE
                 sta   Esito
                 rts

* breakHere: the script waits for the next game frame. The main loop runs
* the scripts on every pass, and a pass is much shorter than a frame, so a
* script that counts frames this way went as fast as the drawing. Zak uses
* the crystal and turns ten times on himself (script 123) while he walks to
* where he will lie: he was down before he got there, too far for the bird
* to hand him the scroll. SlotPausa holds the script until a frame is due.
* Zak only: Maniac was played through without it.
hBreak           lda   IsZak
                 beq   :cedi
                 ldx   CurSlot
                 lda   #1
                 sta   SlotPausa,x
:cedi            lda   #CEDI
                 sta   Esito
                 rts

hGoto            jsr   Salta
                 stz   Esito
                 rts

hMove            jsr   FetchB
                 sta   DestVar
                 jsr   VOW1
                 ldx   DestVar
                 stx   TmpW
                 pha
                 lda   TmpW
                 jsr   ResolveVar
                 pla
                 sta   Vars,x
                 stz   Esito
                 rts

hMoveInd         jsr   FetchB               ; Var[Var[i]]
                 asl   a
                 tax
                 lda   Vars,x
                 and   #$00FF
                 asl   a
                 sta   DestVar
                 jsr   VOW1
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hAdd             jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 ldx   DestVar
                 clc
                 adc   Vars,x
                 sta   Vars,x
                 stz   Esito
                 rts

hAddInd          jsr   FetchB
                 asl   a
                 tax
                 lda   Vars,x
                 and   #$00FF
                 asl   a
                 sta   DestVar
                 jsr   VOW1
                 ldx   DestVar
                 clc
                 adc   Vars,x
                 sta   Vars,x
                 stz   Esito
                 rts

hSub             jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 sta   TmpW
                 ldx   DestVar
                 lda   Vars,x
                 sec
                 sbc   TmpW
                 sta   Vars,x
                 stz   Esito
                 rts

hSubInd          jsr   FetchB
                 asl   a
                 tax
                 lda   Vars,x
                 and   #$00FF
                 asl   a
                 sta   DestVar
                 jsr   VOW1
                 sta   TmpW
                 ldx   DestVar
                 lda   Vars,x
                 sec
                 sbc   TmpW
                 sta   Vars,x
                 stz   Esito
                 rts

hAssignB         jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   FetchB
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hInc             jsr   FetchB
                 jsr   ResolveVar
                 lda   Op
                 and   #$0080
                 bne   :giu
                 lda   Vars,x
                 inc   a
                 bra   :scrivi
:giu             lda   Vars,x
                 dec   a
:scrivi          sta   Vars,x
                 stz   Esito
                 rts

hVarRange        jsr   FetchB
                 asl   a
                 sta   DestVar
                 jsr   FetchB
                 sta   RangeN
:lp              lda   Op
                 and   #$0080
                 beq   :byte
                 jsr   FetchW
                 bra   :metti
:byte            jsr   FetchB
:metti           ldx   DestVar
                 sta   Vars,x
                 inx
                 inx
                 stx   DestVar
                 dec   RangeN
                 bne   :lp
                 stz   Esito
                 rts

*----- comparisons -----------------------------------------------------
* They all end with a displacement: jump if the condition is false.
* The order matters: in the original engine the first operand read is the
* variable (call it A) and the second the value (B), but the condition is
* written as "B compare A". The jump happens when it is FALSE.
hUnless          lda   Op
                 cmp   #$0028
                 beq   :zero
                 cmp   #$00A8
                 beq   :zero

                 jsr   FetchB
                 jsr   ReadVar
                 sta   CmpA
                 jsr   VOW1
                 sta   CmpB

                 lda   CmpB
                 cmp   CmpA
                 beq   :uguali
* less or greater, signed: if the subtraction overflows, the sign bit
* has to be flipped before looking at it
                 lda   CmpB
                 sec
                 sbc   CmpA
                 bvc   :nov
                 eor   #$8000
:nov             bmi   :minore
* here B > A
                 lda   Op
                 and   #$007F
                 cmp   #$0008               ; !=
                 beq   :vero
                 cmp   #$0078               ; B > A
                 beq   :vero
                 cmp   #$0004               ; B >= A
                 beq   :vero
                 bra   :falso
:minore          lda   Op
                 and   #$007F
                 cmp   #$0008               ; !=
                 beq   :vero
                 cmp   #$0044               ; B < A
                 beq   :vero
                 cmp   #$0038               ; B <= A
                 beq   :vero
                 bra   :falso
:uguali          lda   Op
                 and   #$007F
                 cmp   #$0048               ; ==
                 beq   :vero
                 cmp   #$0004               ; B >= A
                 beq   :vero
                 cmp   #$0038               ; B <= A
                 beq   :vero
                 bra   :falso

:zero            jsr   FetchB
                 jsr   ReadVar
                 tay
                 lda   Op
                 cmp   #$0028
                 bne   :nonzero
                 tya
                 beq   :vero
                 bra   :falso
:nonzero         tya
                 bne   :vero
:falso           jsr   Salta
                 stz   Esito
                 rts
:vero            jsr   SkipW
                 stz   Esito
                 rts

* unlessState - the four state bits of an object
hUnlessState     lda   Op
                 and   #$007F
                 sta   TmpW
                 jsr   VOW1
                 sta   ObjNo
                 jsr   GetObjState

                 ldx   TmpW
                 cpx   #$003F
                 beq   :b1n
                 cpx   #$005F
                 beq   :b2n
                 cpx   #$002F
                 beq   :b4n
                 cpx   #$000F
                 beq   :b8n
                 cpx   #$007F
                 beq   :b1
                 cpx   #$001F
                 beq   :b2
                 cpx   #$006F
                 beq   :b4
* $4F is left: state bit 8 set
:b8              and   #8
                 bra   :acceso
:b4              and   #4
                 bra   :acceso
:b2              and   #2
                 bra   :acceso
:b1              and   #1
                 bra   :acceso
:b8n             and   #8
                 bra   :spento
:b4n             and   #4
                 bra   :spento
:b2n             and   #2
                 bra   :spento
:b1n             and   #1
:spento          bne   :falso
                 bra   :vero
:acceso          bne   :vero
:falso           jsr   Salta
                 stz   Esito
                 rts
:vero            jsr   SkipW
                 stz   Esito
                 rts

*=======================================================================
* hClassOf ($1D) - jump if the object is NOT of those classes
*=======================================================================
* The object description carries a class byte at obcd+6: the game passes
* a mask and goes on only if all of them are there. An object that does
* not exist in this room counts as "does not have them".
* The class byte is byte 6 of the object's own description, and the
* description of something the player is carrying lives in the inventory
* arena, not in the room. Asking only the room, an object in hand had no
* class at all: the CashCard reader on the bus starts with
* "unless the thing in my hand is of class 128", so paying the fare
* always fell through to script 3 - "that doesn't work".
hClassOf         jsr   VOW1
                 sta   ObjFound
                 sta   NomeChi
                 jsr   VOB2
                 sta   ClasseChiesta        ; the classes asked for
                 jsr   CercaObcd            ; in hand as well as in the room
                 bcs   :falso
                 ldy   #6
                 lda   [zpNome],y
                 and   #$00FF
                 and   ClasseChiesta
                 cmp   ClasseChiesta
                 bne   :falso
                 jsr   SkipW
                 stz   Esito
                 rts
:falso           jsr   Salta
                 stz   Esito
                 rts

*----- scripts ---------------------------------------------------------
*=======================================================================
* hStartScript ($42) - startScript: and it runs at once
*=======================================================================
* Not on the next frame: runScript ends with runScriptNested, so the
* script that has just been started runs here and now, until it stops or
* asks to wait, and only then does the one that started it carry on.
* Waiting for the next frame put everything half a beat out of step.
* Script 37 is where it showed: it sets Var[109], starts script 146 to
* turn it into a place in the cell, and two instructions later puts the
* captured kid at that place - which was still the previous one, so he
* landed in the far corner instead of next to Edna.
* Zak's copy protection (script 15, the travel key at the airport
* terminal, room 45) is skipped, as ScummVM does without copyProtection:
* the trip goes on as if the code had been right.
hStartScript     jsr   VOB1
                 cmp   #15
                 bne   :parti
                 ldx   IsZak
                 beq   :parti
                 ldx   CurRoom
                 cpx   #45
                 beq   :fine
:parti           jsr   StartScript
                 bcs   :fine
                 lda   SlotIdx
                 sta   NestSlot
                 jsr   GiraSubito
:fine            stz   Esito
                 rts

hStopScript      jsr   VOB1
                 ora   #0
                 bne   :altro
                 lda   #FINE                ; zero means "freeze me"
                 sta   Esito
                 rts
:altro           sta   TmpW
                 ldx   #0
:lp              lda   SlotNum,x
                 cmp   TmpW
                 bne   :avanti
                 lda   SlotWhere,x
                 bne   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 stz   Esito
                 rts

hChainScript     jsr   VOB1
                 jsr   StartScript
                 lda   #FINE
                 sta   Esito
                 rts

hIsRunning       jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 sta   TmpW
                 ldy   #0
                 ldx   #0
:lp              lda   SlotStat,x
                 beq   :avanti
                 lda   SlotNum,x
                 cmp   TmpW
                 bne   :avanti
                 ldy   #1
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 tya
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hDelay           jsr   FetchB
                 sta   DelLo
                 jsr   FetchB
                 xba
                 and   #$FF00
                 ora   DelLo
                 sta   DelLo
                 jsr   FetchB
                 sta   DelHi
* the number is written the other way round: the real delay is $FFFFFF
* minus the one given
                 lda   #$FFFF
                 sec
                 sbc   DelLo
                 sta   DelLo
                 lda   #$00FF
                 sbc   DelHi
                 sta   DelHi
* If a credits line has just been split into two prints, the pause that
* follows is lengthened: otherwise my two would share the time of one
* and stay on screen for half as long as the others.
                 lda   MsgDopo
                 beq   :normale
                 lda   DelLo
                 clc
                 adc   #240
                 sta   DelLo
                 lda   DelHi
                 adc   #0
                 sta   DelHi
:normale         ldx   CurSlot
                 lda   DelLo
                 sta   SlotDelLo,x
                 lda   DelHi
                 sta   SlotDelHi,x
                 lda   #CEDI
                 sta   Esito
                 rts

* hDelayVar ($2B) - delayVariable: wait as many ticks as the variable
* says, then go on (ScummVM o2_delayVariable). It was a byte skipped, so
* a script that loops on it never gave way: the guard's object in
* Kathmandu (room 17) waits a random time between two frames, and run
* straight from the room's entry it held the game on "Loading..." for ever.
hDelayVar        jsr   FetchB
                 asl   a
                 tax
                 lda   Vars,x
                 ldx   CurSlot
                 sta   SlotDelLo,x
                 stz   SlotDelHi,x
                 lda   #CEDI
                 sta   Esito
                 rts

*----- room ------------------------------------------------------------
* It does not yield: in the original the script goes straight on, and the
* next two instructions are nearly always the ones that set the camera.
* If we yield, a redraw with the old framing slips in between.
* The exception is the script living inside the room file just replaced:
* that one is simply dead.
hLoadRoom        jsr   VOB1
                 jsr   ChangeRoom
                 jmp   DopoStanza

hRoomEgoFine     anop
DopoStanza       lda   SlotUcciso           ; the room change took away
                 beq   :guarda              ; the file I was reading from
                 stz   SlotUcciso
                 lda   #FINE
                 sta   Esito
                 rts
:guarda          ldx   CurSlot
                 lda   SlotWhere,x
                 beq   :vivo
                 lda   #FINE
                 sta   Esito
                 rts
:vivo            stz   Esito
                 rts

*=======================================================================
* hRoomEgo ($24) - loadRoomWithEgo
*=======================================================================
* Changing room is not enough: the player character also has to be put on
* the door he comes in through, turned, have the camera pointed at him
* and the entry script started. Without the camera you come in looking at
hRoomEgo         jsr   VOW1
                 sta   EgoObj
                 jsr   VOB2
                 sta   EgoStanza
                 jsr   FetchB               ; where to walk next, signed
                 sta   EgoAndX
                 jsr   FetchB
                 sta   EgoAndY
* The player character has to be assigned to the new room BEFORE it is
* loaded: the camera follows him, and if it still finds him in the old
* one it does the room change backwards and everything stays black.
                 lda   Vars+VO_EGO
                 jsr   ActIndex
                 bcs   :senzaego
                 lda   EgoStanza
                 sta   ActRoom,x
                 stz   ActVis,x
                 stz   ActMoving,x
:senzaego        lda   EgoStanza
                 jsr   ChangeRoom

                 lda   EgoObj               ; the door, in this room
                 sta   ObjFound
                 jsr   TrovaOggetto
                 bcs   :senzaporta

                 lda   ObjCd                ; where you go and stand
                 clc
                 adc   #11
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   BoxQx
                 lda   ObjCd
                 clc
                 adc   #12
                 tay
                 lda   [zpRaw],y
                 and   #$001F
                 asl   a                    ; the byte counts in eights
                 asl   a                    ; pixels, actor y in twos
                 sta   BoxQy
* Who is being placed has to be known BEFORE the point is snapped: the
* hidden boxes marked "the player's own" are open to everybody except
* him, and that is read off ActIdx. Left over from whoever walked last,
* the player came in through the baker's window box in room 3 and stood
* on the brick wall instead of the steps.
                 lda   Vars+VO_EGO
                 jsr   ActIndex
                 bcs   :senzaporta
                 stx   ActIdx
                 jsr   AvvicinaPunto

                 ldx   ActIdx
                 lda   BoxQx
                 sta   ActX,x
                 lda   BoxQy
                 sta   ActY,x
                 stz   ActMoving,x
                 stz   ActVis,x
                 jsr   MostraAttori

:senzaporta      lda   Vars+VO_EGO          ; the camera onto him
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActX,x
                 asl   a
                 asl   a
                 asl   a
                 pha
                 lda   #4
                 jsr   NotaCam
                 pla
                 jsr   SetCameraAt
                 lda   #5
                 jsr   NotaCam
                 lda   Vars+VO_EGO
                 jsr   FollowCamera

                 lda   EgoAndX              ; and, if the opcode asks,
                 and   #$0080               ; two steps inside
                 bne   :fine
                 lda   EgoAndY
                 and   #$0080
                 bne   :fine
                 lda   Vars+VO_EGO
                 sta   ActNo
                 lda   EgoAndX
                 and   #$00FF
                 sta   ActArg
                 lda   EgoAndY
                 and   #$00FF
                 sta   ActArg2
                 jsr   AvviaCammino

:fine            lda   #SCR_ENTRA           ; the entry script
                 jsr   StartScript
                 jmp   DopoStanza

hRoomOps         jsr   VOB1
                 sta   RoomA
                 jsr   VOB2
                 sta   RoomB
                 jsr   FetchB
                 and   #$001F
                 cmp   #1
                 bne   :fine
                 lda   RoomA                ; the pan limits,
                 asl   a                    ; written in cells of eight
                 asl   a
                 asl   a
                 jsr   LimiteCamera
                 sta   Vars+VO_CAMMIN
                 lda   RoomB
                 asl   a
                 asl   a
                 asl   a
                 jsr   LimiteCamera
                 sta   Vars+VO_CAMMAX
:fine            stz   Esito
                 rts

*=======================================================================
* LimiteCamera - clamp a limit to what the room allows
*=======================================================================
* The real engine does this too (o2_roomOps, SO_ROOM_SCROLL): without it,
* a script asking for a band narrower than the room drives the camera
* into one end and leaves it there.
LimiteCamera     cmp   #SCRW2/2
                 bcs   :nontroppopoco
                 lda   #SCRW2/2
:nontroppopoco   sta   TmpW
                 lda   RoomW
                 sec
                 sbc   #SCRW2/2
                 bpl   :largaabbastanza
                 lda   #SCRW2/2
:largaabbastanza cmp   TmpW
                 bcs   :vabene
                 rts
:vabene          lda   TmpW
                 rts

*----- actors (for now we only take note) ------------------------------
hActorOps        jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   ActArg
                 jsr   FetchB
                 sta   ActSub
                 cmp   #2
                 bne   :noncolore
                 jsr   FetchB               ; Color(index, colour)
                 sta   ActArg2
                 lda   ActNo
                 jsr   ActIndex
                 bcc   :colok
                 brl   :fine
:colok           stx   ActIdx
                 lda   ActArg2              ; Color(index, colour): index
                 and   #$000F               ; is the extra byte, colour is
                 sta   TmpW                 ; PARAM_2 (same as ScummVM)
                 txa
                 asl   a
                 asl   a
                 asl   a                    ; actor*16
                 clc
                 adc   TmpW
                 tax
                 sep   #$20
                 mx    %10
                 lda   ActArg
                 sta   ActPal,x
                 rep   #$20
                 mx    %00
                 jsr   SegnaAttore
                 brl   :fine
:noncolore       cmp   #3
                 bne   :costume
                 lda   ActNo                ; Name: needed by the sentence
                 jsr   ActIndex             ; sentence ("Give key to Bernard")
                 bcs   :saltanome
                 txa
                 asl   a
                 asl   a
                 asl   a                    ; index times sixteen
                 sta   NameBase2
                 stz   NameLen
:nlp             jsr   FetchB
                 beq   :nfatto
                 cmp   #$00FE
                 bcc   :nnormale
                 jsr   FetchB
                 bra   :nlp
:nnormale        cmp   #'@'
                 beq   :nlp
                 ldx   NameLen
                 cpx   #15
                 bcs   :nlp
                 sta   CopiaByte
                 txa
                 clc
                 adc   NameBase2
                 tax
                 sep   #$20
                 mx    %10
                 lda   CopiaByte
                 sta   ActName,x
                 rep   #$20
                 mx    %00
                 inc   NameLen
                 bra   :nlp
:nfatto          lda   NameLen
                 clc
                 adc   NameBase2
                 tax
                 sep   #$20
                 mx    %10
                 lda   #0
                 sta   ActName,x
                 rep   #$20
                 mx    %00
                 brl   :fine
:saltanome       jsr   SkipStrZero
                 brl   :fine
:costume         cmp   #4
                 beq   :costc_e
                 brl   :voce
:costc_e         lda   ActNo                ; it is the costume: note it
                 jsr   ActIndex
                 bcc   :costidx
                 brl   :fine
:costidx         lda   ActArg
                 sta   ActCost,x
                 stx   ActIdx
                 jsr   ResetLimbs           ; old chore must not keep its
                 ldx   ActIdx               ; limbs: costume 31 leftovers
                 phx                        ; on 17 painted a strip in the door
                 jsr   ResetPalUno          ; V2: a new costume resets 0..15
                 lda   IsZak
                 beq   :costx
                 jsr   ApplicaPalCost
:costx           plx
                 stz   ActVis,x             ; has to be reassembled
                 jsr   MostraUno
                 bra   :fine
* The colour he speaks in. With actor zero it is the fallback one, which
* the game sets at startup for everybody without one of their own.
:voce            cmp   #1
                 bne   :v5
                 lda   ActNo                ; SO_SOUND: the actor's own sound
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActArg
                 sta   ActSnd,x
                 bra   :fine
:v5              cmp   #5
                 bne   :fine
                 lda   ActNo
                 bne   :suo
                 lda   ActArg
                 sta   DefTalk
                 bra   :fine
:suo             jsr   ActIndex
                 bcs   :fine
                 lda   ActArg
                 sta   ActTalk,x
:fine            stz   Esito
                 rts

*=======================================================================
* ActIndex - A = actor number, returns X = index*2
*=======================================================================
* The dark - rooms with the lights off
*=======================================================================
* Variable 12 says how the room is lit: bit 1 is the room light, bit 2
* the flashlight. Without the first the room must be blacked out; with
* the second a rectangle around the player character stays visible, as
* big as lights() said, with rounded corners.
* The black is not laid over the room once it is drawn - that would
* flicker - but inside the blit: every row is either copied or blacked,
* in a single pass.
PreparaBuio      stz   BuioOn               ; the dark is in zpPix now (ScuroFuori)
                 rts

* TorciaModo - TorOn: the room light is off, the flashlight is on and has
* a size. Then the room in zpPix is black outside the beam and the
* characters are drawn over it, as ScummVM's front buffer: Zak with the
* lighter is seen in his colours anywhere, the beam shows the cave.
TorciaModo       stz   TorOn
                 lda   RoomH
                 beq   :no
                 lda   Vars+VO_LIGHTS
                 and   #6
                 cmp   #4
                 bne   :no
                 lda   TorciaW
                 beq   :no
                 lda   #1
                 sta   TorOn
:no              rts

* TorciaCalc - the beam where the pointer is, as drawFlashlight does for
* Zak and Maniac: x on 8 pixels, y on 2, centred, kept on the screen.
* TorX1/X2 and TorY1/Y2 in screen pixels and rows (RigaBuia's terms).
TorciaCalc       PushPtr PuntoMou
                 _GetMouse
                 lda   PuntoMou+2
                 and   #$FFF8
                 sec
                 sbc   TorMezzaW
                 bpl   :x0
                 lda   #0
:x0              sta   TorT
                 clc
                 adc   TorciaW
                 cmp   #SCRPIX+1
                 bcc   :xok
                 lda   #SCRPIX
                 sec
                 sbc   TorciaW
                 sta   TorT
:xok             lda   TorT
                 sta   TorX1
                 clc
                 adc   TorciaW
                 sta   TorX2
                 lda   RoomH                ; the beam stays inside the room
                 cmp   #ROOMROWS
                 bcc   :h
                 lda   #ROOMROWS
:h               sta   TorH
                 lda   PuntoMou
                 sec
                 sbc   #ROOMTOP
                 bpl   :y0
                 lda   #0
:y0              and   #$FFFE
                 sec
                 sbc   TorMezzaH
                 bpl   :y1
                 lda   #0
:y1              sta   TorT
                 clc
                 adc   TorciaH
                 cmp   TorH
                 bcc   :yok
                 beq   :yok
                 lda   TorH
                 sec
                 sbc   TorciaH
                 bpl   :ypos
                 lda   #0
:ypos            sta   TorT
:yok             lda   TorT
                 clc
                 adc   #ROOMTOP
                 sta   TorY1
                 clc
                 adc   TorciaH
                 sta   TorY2
                 rts

* ScuroFuori - black in zpPix the part of DstX/DstY/BlkW/BlkH (room
* pixels and rows) that the beam does not light, rounded corners and
* all (RigaBuia). Before the characters are drawn there.
ScuroFuori       lda   TorOn
                 bne   :c_e
                 rts
:c_e             lda   DstY
                 sta   SfR
                 clc
                 adc   BlkH
                 cmp   RoomH
                 bcc   :b
                 lda   RoomH
:b               sta   SfFine
                 lda   DstX
                 lsr   a
                 sta   SfX1
                 lda   DstX
                 clc
                 adc   BlkW
                 inc   a
                 lsr   a
                 cmp   Pitch
                 bcc   :x2
                 lda   Pitch
:x2              sta   SfX2
:riga            lda   SfR
                 cmp   SfFine
                 bcc   :ancora
                 rts
:ancora          clc
                 adc   #ROOMTOP
                 jsr   RigaBuia             ; the lit stretch, screen pixels
                 lda   BuioL
                 clc
                 adc   ScrollX
                 lsr   a
                 sta   SfL
                 lda   BuioR
                 clc
                 adc   ScrollX
                 lsr   a
                 sta   SfRr
                 lda   SfR
                 asl   a
                 tax
                 lda   RowOff,x
                 sta   SfBase
                 lda   SfL                  ; left of the light
                 cmp   SfX2
                 bcc   :m1
                 lda   SfX2
:m1              sta   SfE
                 lda   SfX1
                 jsr   SfNero
                 lda   SfX2                 ; and right of it
                 sta   SfE
                 lda   SfRr
                 cmp   SfX1
                 bcs   :m2
                 lda   SfX1
:m2              jsr   SfNero
                 inc   SfR
                 bra   :riga

* SfNero - bytes A to SfE (excluded) of the row at SfBase, black
SfNero           cmp   SfE
                 bcs   :no
                 clc
                 adc   SfBase
                 tay
                 lda   SfE
                 clc
                 adc   SfBase
                 sta   SfE2
                 sep   #$20
                 mx    %10
                 lda   #0
:l               sta   [zpPix],y
                 iny
                 cpy   SfE2
                 bcc   :l
                 rep   #$20
                 mx    %00
:no              rts

* TorciaMuovi - once a pass: if the pointer took the beam elsewhere, the
* old square and the new one go back (room, objects, the dark outside the
* new beam) and whoever stands there is drawn again.
TorciaMuovi      jsr   TorciaModo
                 lda   TorOn
                 bne   :c_e
                 stz   TorAOk
                 rts
:c_e             lda   Vars+VO_LIGHTS       ; lights just changed: the
                 and   #6                   ; compose below will see to it
                 cmp   BuioStato
                 beq   :stato
                 rts
:stato           lda   TorAOk
                 bne   :calc
                 lda   #1                   ; no beam laid yet: compose
                 sta   DaComporre
                 rts
:calc            jsr   TorciaCalc
                 lda   TorX1
                 clc
                 adc   ScrollX
                 sta   TorNX
                 lda   TorY1
                 sec
                 sbc   #ROOMTOP
                 sta   TorNY
                 lda   TorNX
                 cmp   TorAX
                 bne   :cambia
                 lda   TorNY
                 cmp   TorAY
                 bne   :cambia
                 rts
:cambia          lda   TorAX                ; where it was
                 sta   DstX
                 lda   TorAY
                 sta   DstY
                 jsr   TorciaRett
                 lda   TorNX                ; where it is
                 sta   DstX
                 sta   TorAX
                 lda   TorNY
                 sta   DstY
                 sta   TorAY
                 jmp   TorciaRett

TorciaRett       lda   TorciaW
                 sta   BlkW
                 lda   TorciaH
                 sta   BlkH
                 jsr   CopiaDstAgg
                 jsr   CancRett
                 jsr   RidisSeServe
                 jsr   AggADst
                 jsr   ScuroFuori
                 jsr   SegnaRett
                 lda   ActIdx
                 pha
                 lda   #$FFFE               ; nobody is excluded
                 sta   ActIdx
                 jsr   MarcaToccatiDaAgg
                 pla
                 sta   ActIdx
                 lda   #1
                 sta   ActDirty
                 rts

* AggADst - the square in AggX..AggB back into DstX/DstY/BlkW/BlkH
AggADst          lda   AggX
                 sta   DstX
                 lda   AggY
                 sta   DstY
                 lda   AggR
                 sec
                 sbc   AggX
                 sta   BlkW
                 lda   AggB
                 sec
                 sbc   AggY
                 sta   BlkH
                 rts

*=======================================================================
* RigaBuia - for screen row A, from which pixel to which it is lit
*=======================================================================
RigaBuia         sta   BuioY
                 stz   BuioL
                 stz   BuioR
                 lda   TorOn
                 beq   :fine
                 lda   BuioY
                 cmp   TorY1
                 bcc   :fine
                 cmp   TorY2
                 bcs   :fine
                 jsr   Smusso               ; the corners come in
                 sta   BuioSm
                 lda   TorX1
                 clc
                 adc   BuioSm
                 jsr   DentroSchermo
                 sta   BuioL
                 lda   TorX2
                 sec
                 sbc   BuioSm
                 jsr   DentroSchermo
                 cmp   BuioL
                 bcs   :ok
                 lda   BuioL
:ok              sta   BuioR
:fine            rts

* DentroSchermo - A clamped to zero..SCRPIX, in steps of two
DentroSchermo    bpl   :nonsotto
                 lda   #0
:nonsotto        cmp   #SCRPIX
                 bcc   :ok
                 lda   #SCRPIX
:ok              and   #$FFFE
                 rts

* Smusso - how far the cut comes in at this height. The eight values are
* the original's.
Smusso           lda   BuioY
                 sec
                 sbc   TorY1
                 cmp   #8
                 bcc   :alto
                 lda   TorY2
                 sec
                 sbc   BuioY
                 dec   a
                 cmp   #8
                 bcc   :alto
                 lda   #0
                 rts
:alto            asl   a
                 tax
                 lda   Angoli,x
                 rts

Angoli           dw    8,6,4,3,2,2,1,1

*=======================================================================
* PadreOk - is ObjCd inside another object? Carry if it is not drawn
*=======================================================================
* In V2 an object can have a "parent" and require it to be in a given
* state: that is how the things in the refrigerator stay hidden while the
* door is shut. The parent is the index within the room, counted from
* one, and the required state is in the high bit of the y.
* Without this check, objects already picked up came back into view as
* soon as somebody re-entered the room and the screen was fully redrawn.
PadreOk          lda   ObjCd
                 sta   PadreCd
:giro            lda   PadreCd
                 clc
                 adc   #8
                 tay
                 lda   [zpRaw],y
                 and   #$0080
                 beq   :zero
                 lda   #8
* Not a mask: the state the parent has to be in for this one to show.
* Bit 7 of the child's y byte says "my container must be ON"; clear, it
* says "my container must be OFF". Testing it as a mask made the second
* case always true - the fish went on swimming over the bare dresser
* after the bowl had been picked up, and the sushi stayed behind.
:zero            sta   PadreMask
                 lda   PadreCd
                 clc
                 adc   #10
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 beq   :si                  ; no parent: it is drawn
                 dec   a                    ; the table counts from one
                 asl   a
                 clc
                 adc   #28
                 adc   PadreLen
                 tay
                 lda   [zpRaw],y
                 beq   :si
                 sta   PadreCd
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 sta   PadreNo
                 jsr   StatoDiPadre
                 and   #8
                 cmp   PadreMask
                 bne   :no
                 bra   :giro
:si              clc
                 rts
:no              sec
                 rts

StatoDiPadre     lda   PadreNo
                 cmp   #MAXOBJ
                 bcs   :fuori
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 rts
:fuori           lda   #0
                 rts

*=======================================================================
ActIndex         cmp   #NACT
                 bcs   :fuori
                 asl   a
                 tax
                 clc
                 rts
:fuori           sec
                 rts

hPutActor        jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   ActArg               ; x
                 jsr   VOB3
                 sta   ActArg2              ; y
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 stx   ActIdx
                 lda   ActArg
                 sta   ActX,x
                 lda   ActArg2
                 sta   ActY,x
                 lda   IsZak
                 bne   :zakput
                 jsr   MmBoxVicina
                 bra   :mostra
:zakput          ldx   ActIdx
                 lda   ActMoving,x          ; putActor stops a walk: the
                 beq   :giafermo            ; cycle has to stand too, or
                 stz   ActMoving,x          ; he keeps marching in place
                 jsr   FermaPose
                 bra   :messo
:giafermo        stz   ActMoving,x
:messo           stz   ActElev,x
                 jsr   AssegnaCasella
:mostra          jsr   MostraUno
                 lda   ActNo                ; if it is here, redraw it
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fine
                 lda   #1
                 sta   Redraw
:fine            stz   Esito
                 rts

*=======================================================================
* hPutInRoom ($2D) - putActorInRoom: a character changes room
*=======================================================================
* Taking somebody out of the room he is standing in means rubbing him
* off the picture first. The erasing pass only looks at characters whose
* room is this one, so once the room number has changed nobody ever
* cleans up after him and what was drawn stays there for good: at the end
* of Edna's cutscene the doctor left his feet on the floor of the cell.
hPutInRoom       jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   ActArg
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 stx   ActIdx
                 lda   ActRoom,x            ; where he is leaving from
                 cmp   CurRoom
                 bne   :nonquesta
                 lda   ActArg
                 cmp   CurRoom
                 beq   :nonquesta           ; he is not really leaving
                 jsr   CancellaAttore
* And the whole window goes to the screen, exactly as it does below when
* somebody arrives. Rubbing him out of the buffer works - that much is
* measured, the buffer is clean on the next frame - but leaving it to the
* piece-by-piece path left the baker on screen beside his window after
* going back in. Somebody leaving the room is a rare event and the same
* kind of event as somebody arriving; the comment below says why that one
* is not trusted to a rectangle either.
                 lda   #1
                 sta   Redraw
:nonquesta       ldx   ActIdx
                 lda   ActArg
                 sta   ActRoom,x
                 stz   ActVis,x
                 jsr   MostraUno
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fine
* One, not an increment: if a "redraw everything" was already pending
* (value 1), incrementing it turned it into "redraw only the rectangle"
* (value 2), and the screen stayed behind at the old scroll position.
                 lda   #1
                 sta   Redraw
:fine            stz   Esito
                 rts

*=======================================================================
* hActorRoom ($03) - getActorRoom: which room a character is in
*=======================================================================
* This used to answer zero for everybody, and that one lie was enough to
* send you to the dungeon the moment Edna saw you: her script 36 asks
* where she is, compares it with the room you are in, and if the two
* differ it takes that to mean she has chased you out of sight and
* catches you there and then, without a word. Out of range the original
* answers zero as well, so an actor who does not exist is nowhere.
hActorRoom       jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :nessuno
                 lda   ActRoom,x
                 bra   :dillo
:nessuno         lda   #0
:dillo           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*----- objects ---------------------------------------------------------
hSetState        lda   Op
                 and   #$007F
                 jsr   BitDiStato
                 sta   StBit
                 jsr   VOW1
                 sta   ObjNo
                 jsr   GetObjState
                 ora   StBit
                 jsr   PutObjState
                 lda   StBit
                 cmp   #8
                 bne   :basta
                 jsr   AggiornaOggetto
:basta           stz   Esito
                 rts

hClearState      lda   Op
                 and   #$007F
                 jsr   BitDiStato
                 eor   #$FFFF
                 sta   StBit
                 jsr   VOW1
                 sta   ObjNo
                 jsr   GetObjState
                 and   StBit
                 jsr   PutObjState
                 lda   StBit
                 cmp   #$FFF7               ; it was bit 8, inverted
                 bne   :basta
                 lda   Scia                 ; the dream girl's copies go now
                 beq   :niente
                 sta   DaComporre
                 stz   Scia
:niente          jsr   AggiornaOggetto
:basta           stz   Esito
                 rts

* BitDiStato - from an opcode to the bit it touches
BitDiStato       cmp   #$0007
                 beq   :otto
                 cmp   #$0047
                 beq   :otto
                 cmp   #$0027
                 beq   :quattro
                 cmp   #$0067
                 beq   :quattro
                 cmp   #$0057
                 beq   :due
                 cmp   #$0017
                 beq   :due
                 lda   #1
                 rts
:due             lda   #2
                 rts
:quattro         lda   #4
                 rts
:otto            lda   #8
                 rts

* GetObjState - ObjNo -> A = the four high bits (the state)
GetObjState      lda   ObjNo
                 cmp   #MAXOBJ
                 bcs   :fuori
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 rts
:fuori           lda   #0
                 rts

* PutObjState - A = new state (four bits) for ObjNo
PutObjState      and   #$000F
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 lda   ObjNo
                 cmp   #MAXOBJ
                 bcs   :fuori
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 and   #$0F                 ; the owner stays as it is
                 ora   TmpW
                 sta   ObjFlag,x
                 rep   #$20
                 mx    %00
:fuori           rts

*----- bit variables ---------------------------------------------------
hSetBit          jsr   FetchW
                 sta   BitBase
                 jsr   VOB1
                 clc
                 adc   BitBase
                 sta   BitNo
                 jsr   VOB2
                 sta   BitVal
                 jsr   BitAddr
                 lda   BitVal
                 beq   :spegni
                 sep   #$20
                 mx    %10
                 lda   BitVars,x
                 ora   BitMask
                 sta   BitVars,x
                 rep   #$20
                 mx    %00
                 stz   Esito
                 rts
:spegni          sep   #$20
                 mx    %10
                 lda   BitMask
                 eor   #$FF
                 and   BitVars,x
                 sta   BitVars,x
                 rep   #$20
                 mx    %00
                 stz   Esito
                 rts

hGetBit          jsr   FetchB
                 sta   TmpW
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   FetchW
                 sta   BitBase
                 jsr   VOB1
                 clc
                 adc   BitBase
                 sta   BitNo
                 jsr   BitAddr
                 sep   #$20
                 mx    %10
                 lda   BitVars,x
                 and   BitMask
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 beq   :zero
                 lda   #1
:zero            ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

* BitAddr - from BitNo to X = byte, BitMask = mask
*=======================================================================
* The game's bits are four thousand and ninety-six, not two thousand:
* the sentence script reads 2952 plus the player character's number.
* With the small table that bit landed on top of 904, which somebody
* else had meanwhile set, and every "walk to" on an object was skipped
* in silence.
BitAddr          lda   BitNo
                 and   #$0FFF
                 sta   TmpW
                 lsr   a
                 lsr   a
                 lsr   a
                 tax
                 lda   TmpW
                 and   #$0007
                 tay
                 lda   #1
:lp              cpy   #0
                 beq   :fatto
                 asl   a
                 dey
                 bra   :lp
:fatto           sta   BitMask
                 rts

*----- opcodes that for now only consume their arguments ---------------
* The low byte goes into variable 21: that is the cursor state, and the
* game looks at it to know which mode it is in (3 = opening screen).
* The high byte turns parts of the interface on and off: left alone for now.
*=======================================================================
* hCursor ($60) - cursorCommand: the pointer, and what the panel shows
*=======================================================================
* One word with two halves. The low byte is the cursor mode the game
* keeps in variable 21 and looks at to know where it is (3 = the opening
* screen). The high byte is setUserState, and it was being thrown away:
*
*   $01 act on the freeze  $08 and freeze if set
*   $02 act on the cursor  $10 and show it if set
*   $04 act on the panel   $20 sentence  $40 inventory  $80 verbs
*
* The three panel bits are the whole state, not a change: what is not
* named is turned off. That is how the save screen hides the inventory
* and the sentence line and leaves only its own ten verbs - it asks for
* $9F, and the inventory bit is not in it. Freezing is left alone: the
* cutscene opcodes already take care of that here.
hCursor          jsr   VOW1
                 sta   TmpW
                 and   #$00FF
                 beq   :nientecur
                 sta   Vars+VO_CURSOR
:nientecur       lda   TmpW
                 xba                        ; the high half
                 and   #$00FF
                 sta   UserSt
                 and   #$0004               ; is it speaking about the panel?
                 beq   :fine
                 lda   UserSt
                 and   #$00E0
                 cmp   UserIface
                 beq   :fine                ; nothing changed
                 sta   UserIface
                 jsr   PuliscoPan           ; away with what was there, then
                 lda   #1                   ; whatever is on comes back
                 sta   PanDirty
                 sta   VerbsDirty
                 sta   InvDirty
:fine            stz   Esito
                 rts

*=======================================================================
* PuliscoPan - blank the whole panel
*=======================================================================
PuliscoPan       _HideCursor
                 lda   #SENTTOP*SCRW
                 sta   FillStart
                 lda   #DBGTOP*SCRW
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 _ShowCursor
                 rts

*=======================================================================
* hPrint ($14) / hPrintEgo ($D8) - somebody says something
*=======================================================================
* Whoever was talking stops first. actorTalk does the same (stopTalk
* before runActorTalkScript) and it is not a detail: a line that arrives
* while the one before is still on screen replaces it without the timer
* ever running out, so nobody would close the first speaker's mouth.
* Bernard is where it showed: he says "Ok, I'm outta here!", Razor cuts
* in over him, and from then on Bernard chewed his way through the rest
* of the scene. The standing animation does not touch the mouth - in the
* costume it is a limb of its own, and only the two talk animations
* touch it - so once it is left looping nothing takes it back.
hPrint           jsr   SmettiParlare
                 jsr   VOB1
                 jsr   ColoreVoce
                 jsr   CatchStr
                 jsr   AttaccaParlare
                 stz   Esito
                 rts

hPrintEgo        jsr   SmettiParlare
                 lda   Vars+VO_EGO
                 jsr   ColoreVoce
                 jsr   CatchStr
                 jsr   AttaccaParlare
                 stz   Esito
                 rts

*=======================================================================
* AttaccaParlare / SmettiParlare - the mouth opening and closing
*=======================================================================
* In V2 there is nothing special about it: talking means starting a
* costume animation (frame 5) and stopping means starting another one
* (frame 4). The limbs then walk on by themselves every frame, and that
* is how the mouth moves.
ATTACCAPARLA     =     5
SMETTIPARLA      =     4

AttaccaParlare   lda   ChiParla
                 cmp   #255
                 beq   :niente
                 jsr   ActIndex
                 bcs   :niente
                 lda   ActRoom,x            ; not here means not visible
                 cmp   CurRoom
                 bne   :niente
                 lda   ActVis,x
                 beq   :niente
                 stx   ActIdx
                 lda   ChiParla
                 sta   ParlaOra
                 lda   #ATTACCAPARLA
                 jmp   StartAnim
:niente          stz   ParlaOra
                 rts

SmettiParlare    lda   ParlaOra
                 beq   :niente
                 cmp   #255
                 beq   :niente
                 jsr   ActIndex
                 bcs   :niente
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :niente
                 lda   ActVis,x
                 beq   :niente
                 stx   ActIdx
                 lda   #SMETTIPARLA
                 jsr   StartAnim
:niente          stz   ParlaOra
                 rts

*=======================================================================
* ColoreVoce - A = who is talking. Sets the message colour.
*=======================================================================
* Actor 255 is nobody: it is the room's voice, and goes in white.
ColoreVoce       sta   ChiParla
                 cmp   #255
                 beq   :bianco
                 jsr   ActIndex
                 bcs   :bianco
                 lda   ActTalk,x
                 bne   :suo
                 lda   DefTalk
                 bne   :suo
:bianco          lda   #15
:suo             sta   MsgColor
                 rts

*=======================================================================
* CatchStr - take the game's string and keep it for the panel,
*            instead of throwing it away
*=======================================================================
* Bit 7 of a byte ends a word (a space follows), values below eight are
* control codes, and from four up the code carries another byte with it.
* Code 1 is the line break. '^' is not a terminator: V2's EGA font draws
* an ellipsis in that slot, one character wide (Dave's opening "....").
* Code 2 keeps the text: the next print carries on after it, as Zak's
* "Later that night, Zak's in bed... alone... again." is built.
CatchStr         stz   MsgLen
                 stz   MsgDa
                 lda   MsgKeep
                 beq   :lp
                 stz   MsgKeep
                 ldx   #0
:coda            lda   MsgText,x
                 and   #$00FF
                 beq   :incoda
                 inx
                 cpx   #MSGMAX
                 bcc   :coda
:incoda          stx   MsgLen
                 stx   MsgDa
:lp              jsr   FetchB
                 bne   :c_e
                 brl   :fine
:c_e             sta   ChTmp
                 and   #$007F
                 cmp   #8
                 bcs   :stampabile

                 cmp   #1
                 bne   :noncapo
                 lda   #$000A               ; 1: line break
                 jsr   PushMsg
                 bra   :noacapo
:noncapo         cmp   #2
                 bne   :noncont
                 lda   #1                   ; 2: the next print goes on from here
                 sta   MsgKeep
                 bra   :noacapo
:noncont         cmp   #3
                 bne   :noacapo
                 lda   #$0001               ; 3: the sentence pauses here and
                 jsr   PushMsg              ; wait; the rest is another
:noacapo         lda   ChTmp                ; screen
                 and   #$007F
                 cmp   #4
                 bcc   :spazio
* Codes four to seven carry a variable with them and stand for what it
* holds: a number, a verb's name, the name of an object or a character.
* The byte was being eaten and nothing put in its place, which is why
* the phone company's "You owe $" came out with no figure after it.
                 sta   CodMsg
                 jsr   FetchB
                 jsr   ReadVar
                 ldx   CodMsg
                 cpx   #4
                 bne   :nonnum
                 jsr   MsgNumero
                 bra   :spazio
:nonnum          cpx   #5
                 bne   :nonverbo
                 jsr   MsgNomeVerbo
                 bra   :spazio
:nonverbo        cpx   #6
                 bne   :spazio
                 jsr   MsgNomeDi
                 bra   :spazio

:stampabile      jsr   PushMsg
:spazio          lda   ChTmp
                 and   #$0080
                 beq   :torna
                 ldy   PC                   ; bit 7 is "space follows", but
                 lda   [zpCode],y           ; not before the end of the
                 and   #$007F               ; string or a line break: that
                 cmp   #4                   ; extra space made Annie's
                 bcc   :torna               ; TV lines 41 characters and
                 lda   #' '                 ; they ran off the screen.
                 jsr   PushMsg
:torna           brl   :lp

:fine            lda   #0
                 jsr   PushMsg
                 jsr   RiscriviCred

* If the game reprints the same line (and in the waiting loop it does so
* constantly) the screen is left alone: it would only flicker.
                 ldx   #0
:uguale          lda   MsgText,x
                 cmp   MsgPrev,x
                 bne   :nuovo
                 inx
                 inx
                 cpx   #MSGMAX
                 bcc   :uguale
                 rts
:nuovo           ldx   #0
:copia           lda   MsgText,x
                 sta   MsgPrev,x
                 inx
                 inx
                 cpx   #MSGMAX
                 bcc   :copia
                 inc   MsgNew

* How long it stays on screen, as in the game: it depends on the length.
* Without this delay the next message wipes it instantly, which is why a
* kid's description could only be read by holding the button down.
                 lda   MsgDa                ; carrying on: same page
                 bne   :stessapag
                 stz   MsgPag               ; start from the first page
:stessapag       lda   MsgDopo              ; if another follows, this one
                 beq   :normale             ; has to make room for them
                 lda   #235
                 bra   :messo
:normale         jsr   TempoPagina
:messo           sta   MsgTimer
                 lda   #1
                 sta   Vars+VO_HAVEMSG

* The counter of letters printed. It is never cleared: scripts use it to
* wait until a sentence has reached a given point. Without it, the
* opening dialogue script waits for ever - which is why choosing Bernard
* left the verb panel empty.
                 lda   MsgLen
                 sec
                 sbc   MsgDa
                 clc
                 adc   Vars+VO_CHARCNT
                 sta   Vars+VO_CHARCNT
                 rts

*=======================================================================
* LunghPagina - how many characters the page starting at MsgPag has
*=======================================================================
* A page ends at code 1 (which in the game's text was code 3, "wait") or
* at the end of the sentence.
LunghPagina      ldx   MsgPag
                 lda   #0
                 sta   PagLen
:lp              cpx   #MSGMAX
                 bcs   :fine
                 sep   #$20
                 mx    %10
                 lda   MsgText,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 beq   :fine
                 cmp   #1
                 beq   :fine
                 inc   PagLen
                 inx
                 bra   :lp
:fine            lda   PagLen
                 rts

*=======================================================================
* TempoPagina - how long the current page stays on screen
*=======================================================================
TempoPagina      jsr   LunghPagina
                 asl   a
                 asl   a
                 clc
                 adc   #60
                 rts

*=======================================================================
* ProssimaPagina - move to the next page. Carry set if it was the last.
*=======================================================================
ProssimaPagina   ldx   MsgPag
:lp              cpx   #MSGMAX
                 bcs   :basta
                 sep   #$20
                 mx    %10
                 lda   MsgText,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 beq   :basta
                 inx
                 cmp   #1
                 bne   :lp
                 stx   MsgPag               ; the character after the sign
                 clc
                 rts
:basta           sec
                 rts

*=======================================================================
* What the string's codes four to six stand for, into the message
*=======================================================================
* MsgNumero - A is the number, written out in decimal with no leading
* zeroes. Up to five figures: a variable is a word, and the fares and
* bills the game quotes go past three.
MsgNumero        sta   DecVal
                 stz   DecFatto
                 ldx   #0
:pot             lda   Dieci,x
                 beq   :ultima
                 sta   DecPot
                 phx
                 jsr   MsgCifra
                 plx
                 inx
                 inx
                 bra   :pot
:ultima          lda   DecVal               ; the units always go out
                 clc
                 adc   #'0'
                 jmp   PushMsg

* One figure: how many times DecPot goes into what is left.
MsgCifra         ldy   #0
:lp              lda   DecVal
                 cmp   DecPot
                 bcc   :fatta
                 sec
                 sbc   DecPot
                 sta   DecVal
                 iny
                 bra   :lp
:fatta           tya
                 bne   :scrivo
                 lda   DecFatto             ; leading zeroes are not written
                 beq   :niente
                 tya
:scrivo          clc
                 adc   #'0'
                 jsr   PushMsg
                 lda   #1
                 sta   DecFatto
:niente          rts

Dieci            dw    10000,1000,100,10,0

* MsgNomeVerbo - A is the verb, written out by name.
MsgNomeVerbo     sta   VerbWanted
                 jsr   TrovaVerbo
                 bcs   :fine
                 txa
                 jsr   NomeOffVerbo
                 clc
                 adc   #VerbName
                 sta   zpStr
                 lda   #^VerbName
                 sta   zpStr+2
                 jmp   MsgDaStr
:fine            rts

* MsgNomeDi - A is an object or a character, written out by name.
MsgNomeDi        jsr   TrovaNomeDi
                 bcs   :fine
                 jmp   MsgDaStr
:fine            rts

* MsgDaStr - the string at zpStr into the message. The at signs that pad
* an object's name out to a fixed length are not part of it.
MsgDaStr         ldy   #0
:lp              phy
                 lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
                 cmp   #'@'
                 beq   :salta
                 jsr   PushMsg
:salta           ply
                 iny
                 bra   :lp
:fine            ply
                 rts

PushMsg          ldx   MsgLen
                 cpx   #MSGMAX
                 bcs   :pieno
                 sep   #$20
                 mx    %10
                 sta   MsgText,x
                 rep   #$20
                 mx    %00
                 inc   MsgLen
:pieno           rts

hSentence        jsr   VOB1
                 sta   TmpW
                 cmp   #$00FC               ; stop the sentences
                 bne   :nonferma
                 stz   SentN
                 lda   #SCR_SENT
                 jsr   FermaScript
                 stz   Esito
                 rts
:nonferma        cmp   #$00FB               ; clear the sentence
                 bne   :piena
                 jsr   ResetSentence
                 stz   Esito
                 rts

:piena           jsr   VOW2
                 sta   TmpW2
                 jsr   VOW3
                 sta   SentBT
                 jsr   FetchB
                 sta   SentSub

                 lda   SentSub
                 cmp   #1
                 beq   :subito
                 cmp   #2
                 beq   :scrivi
* zero: queued, the sentence script will deal with it
                 lda   SentN
                 cmp   #NSENT
                 bcs   :fine
                 asl   a
                 tax
                 lda   TmpW
                 sta   SentVerb,x
                 lda   TmpW2
                 sta   SentObjA,x
                 lda   SentBT
                 sta   SentObjB,x
                 inc   SentN
:fine            stz   Esito
                 rts

* Run it now. Verbs 253 and 250 are special: they exist to run an
* object's script without touching the sentence variables, and that is
* how the disk screen lights up its buttons. Writing them anyway made the
* game believe the player had just clicked "Continue playing", so it
* closed by itself.
:subito          lda   TmpW
                 cmp   #$00FE               ; 254: stop the object's script
                 bne   :nonferma2
                 lda   TmpW2
                 jsr   FermaOggetto
                 stz   Esito
                 rts
:nonferma2       cmp   #$00FD
                 beq   :speciale
                 cmp   #$00FA
                 beq   :speciale
                 sta   Vars+VO_ACTVERB
                 lda   TmpW2
                 sta   Vars+VO_ACTOBJ1
                 lda   SentBT
                 sta   Vars+VO_ACTOBJ2
                 bra   :esegui
:speciale        lda   #$00FD
                 sta   TmpW
                 lda   #1
                 sta   SpecialeOra
:esegui          lda   TmpW2
                 sta   ObjFound
                 lda   TmpW
                 sta   VerbWanted
                 jsr   RunObjScript
                 bcs   :finito
                 lda   SpecialeOra
                 beq   :finito
                 jsr   GiraSubito
:finito          stz   SpecialeOra
                 stz   Esito
                 rts

:scrivi          lda   TmpW                 ; the sentence is only displayed
                 sta   Vars+VO_SENTVERB
                 lda   TmpW2
                 sta   Vars+VO_SENTOBJ1
                 lda   SentBT
                 sta   Vars+VO_SENTOBJ2
                 stz   Esito
                 rts

*=======================================================================
* ResetSentence - the sentence starts over
*=======================================================================
* The verb does not go to zero but to the "backup verb", which in this
* game is 13, that is "walk to". That is why clicking an object without
* having picked a verb counts as "go there".
ResetSentence    lda   Vars+VO_BACKVERB
                 sta   Vars+VO_SENTVERB
                 lda   #0
                 sta   Vars+VO_SENTOBJ1
                 sta   Vars+VO_SENTOBJ2
                 sta   Vars+VO_SENTPREP
                 rts

*=======================================================================
* FermaScript - A = number, kills the slots running it
*=======================================================================
FermaScript      sta   TmpW
                 ldx   #0
:lp              lda   SlotStat,x
                 beq   :avanti
                 lda   SlotNum,x
                 cmp   TmpW
                 bne   :avanti
                 lda   SlotWhere,x
                 bne   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
                 cpx   CurSlot              ; did I just kill myself?
                 bne   :avanti
                 lda   #1
                 sta   SlotFuori
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts

*=======================================================================
* FermaOggetto - A = object number, kills its scripts
*=======================================================================
* The twin of FermaScript for scripts living inside an object
* (stopObjectScript): same sums, but the other way round on "where".
FermaOggetto     sta   TmpW
                 ldx   #0
:lp              lda   SlotStat,x
                 beq   :avanti
                 lda   SlotWhere,x
                 beq   :avanti
                 lda   SlotNum,x
                 cmp   TmpW
                 bne   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
                 cpx   CurSlot
                 bne   :avanti
                 lda   #1
                 sta   SlotFuori
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts

*=======================================================================
* GiraScript - A = number, returns 1 in A if it is running
*=======================================================================
* Only real scripts: isScriptRunning does not look at object ones, and an
* object can perfectly well have the same number as a script.
GiraScript       sta   TmpW
                 ldx   #0
:lp              lda   SlotStat,x
                 beq   :avanti
                 lda   SlotWhere,x
                 bne   :avanti
                 lda   SlotNum,x
                 cmp   TmpW
                 beq   :si
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 lda   #0
                 rts
:si              lda   #1
                 rts

*=======================================================================
* CheckSentence - once per frame: if a sentence is waiting, hand it to
*                 the script the game uses to carry them out
*=======================================================================
CheckSentence    lda   #SCR_SENT
                 jsr   GiraScript
                 bne   :fine
                 lda   SentN
                 beq   :fine
                 dec   SentN
                 lda   SentN
                 asl   a
                 tax
                 lda   SentVerb,x
                 sta   Vars+VO_ACTVERB
                 sta   VerbWanted
                 lda   SentObjA,x
                 sta   Vars+VO_ACTOBJ1
                 sta   ObjFound
                 lda   SentObjB,x
                 sta   Vars+VO_ACTOBJ2

                 lda   ObjFound             ; is the verb allowed?
                 sta   NomeChi
                 jsr   CercaObcd
                 bcs   :nopuoi
                 jsr   EntrataVerbo
                 bcs   :nopuoi
                 lda   #1
                 bra   :segna
:nopuoi          lda   #0
:segna           sta   Vars+VO_VERBOK
                 lda   #SCR_SENT
                 jsr   StartScript
                 bcs   :fine
                 stz   SlotFuori
* and it runs at once, as ScummVM's checkAndRunSentenceScript does: a
* script that waits for the verb (the yak's Chew in Kathmandu) clears it
* when it sees it, and run on the next pass the sentence script found it
* gone, took the verb for nothing and walked Zak off ("I can't reach it").
                 lda   SlotIdx
                 jsr   ExecSlot
:fine            rts

*=======================================================================
* TrovaOggetto - ObjFound -> ObjCd, carry if it is not in this room
*=======================================================================
TrovaOggetto     lda   RoomH
                 beq   :no
                 lda   GeoFull              ; the room's objects are in the table:
                 beq   :lento               ; a short scan instead of a header walk
                 lda   GeoN
                 sta   NumRoomObj
                 asl   a
                 sta   ObjTabLen
                 ldx   #0
:fs              lda   GeoId,x
                 cmp   ObjFound
                 beq   :ftrovato
                 inx
                 inx
                 cpx   ObjTabLen
                 bcc   :fs
                 stx   ObjIdx
                 sec
                 rts
:ftrovato        stx   ObjIdx
                 txa
                 clc
                 adc   ObjTabLen
                 adc   #28
                 tay
                 lda   [zpRaw],y
                 sta   ObjCd
                 clc
                 rts
:lento           ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   NumRoomObj
                 beq   :no
                 asl   a
                 sta   ObjTabLen
                 stz   ObjIdx
:lp              lda   #28
                 clc
                 adc   ObjTabLen
                 adc   ObjIdx
                 tay
                 lda   [zpRaw],y
                 sta   ObjCd
                 beq   :prossimo
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 cmp   ObjFound
                 beq   :trovato
                 bra   :prossimo
:prossimo        lda   ObjIdx
                 clc
                 adc   #2
                 sta   ObjIdx
                 cmp   ObjTabLen
                 bcc   :lp
:no              sec
                 rts
:trovato         clc
                 rts

*=======================================================================
* EntrataVerbo - look for VerbWanted in ObjCd. VerbOff = where its
*                script starts, carry if that verb is not there
*=======================================================================
* The table sits at obcd+15: pairs (verb, offset), ended by a zero.
* Verb $FF covers everything not listed.
EntrataVerbo     lda   #15
                 sta   TmpW
:lp              ldy   TmpW
                 lda   [zpNome],y
                 and   #$00FF
                 beq   :no
                 cmp   VerbWanted
                 beq   :preso
                 cmp   #$00FF
                 beq   :preso
                 lda   TmpW
                 clc
                 adc   #2
                 sta   TmpW
                 bra   :lp
:preso           ldy   TmpW
                 iny
                 lda   [zpNome],y
                 and   #$00FF
                 beq   :no
                 sta   VerbOff              ; offset inside the obcd
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* RunObjScript - start the script for verb VerbWanted on object
*                ObjFound, if it has one
*=======================================================================
RunObjScript     lda   ObjFound
                 sta   NomeChi
                 jsr   CercaObcd
                 bcs   :no
                 jsr   EntrataVerbo
                 bcs   :no
                 lda   SpecialeOra          ; special verbs may run
                 bne   :senzafermare        ; in several copies: that is how the
                 lda   ObjFound             ; disk screen calls the same script
                 jsr   FermaOggetto         ; ten times in a row
:senzafermare    jsr   FreeSlot
                 bcs   :no
                 sta   NestSlot
                 asl   a
                 tax
                 lda   #VIVO
                 sta   SlotStat,x
                 stz   SlotFrz,x
                 lda   ObjDove              ; in the room or already in hand
                 beq   :dallastanza
                 lda   #DA_MANO
                 bra   :doveok
:dallastanza     lda   #DA_STANZA
:doveok          sta   SlotWhere,x
                 lda   ObjFound
                 sta   SlotNum,x
                 lda   ObjBaseT
                 sta   SlotBaseT,x
                 lda   #0
                 sta   SlotDelLo,x
                 sta   SlotDelHi,x
                 lda   VerbOff
                 sta   SlotPC,x
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* GiraSubito - run slot NestSlot here and now
*=======================================================================
* An object script started by doSentence "run now" does not begin on the
* next frame: it runs straight away, inside whoever asked for it, the way
* runScriptNested does. It really is needed: the disk screen builds the
* list of saved games by calling the same script ten times in a row,
* changing one variable each time. If they all started afterwards they
* would all read the last value and a single name would be left.
GiraSubito       lda   NestLiv              ; a script that keeps starting
                 cmp   #8                   ; scripts must not eat the stack
                 bcc   :c_eposto
                 rts
:c_eposto        inc   NestLiv

                 lda   CurSlot              ; put aside the one running
                 pha
                 lda   PC
                 pha
                 lda   zpCode
                 pha
                 lda   zpCode+2
                 pha
                 lda   Op
                 pha
                 lda   Esito
                 pha
                 lda   SlotFuori
                 pha
                 ldx   CurSlot              ; and who he was, to tell later
                 lda   SlotNum,x            ; whether he is still there
                 pha
                 lda   SlotWhere,x
                 pha
* His place in the code goes back into the slot, as updateScriptPtr - if
* the slot is still his. A door's script changes the room: the room kills
* it, the entry script may put another one in its slot, and then script 5
* came through here and wrote the door's place over it. The policeman of
* Kathmandu went on from there, through the next object's header, and
* VAR_EGO became $CD01: nobody to command.
                 lda   SlotFuori
                 bne   :nonsuo
                 lda   PC
                 sta   SlotPC,x
:nonsuo          anop

                 stz   SlotFuori
                 lda   NestSlot
                 jsr   ExecSlot

                 pla
                 sta   NestWhere
                 pla
                 sta   NestNum
                 pla
                 sta   SlotFuori
                 pla
                 sta   Esito
                 pla
                 sta   Op
                 pla
                 sta   zpCode+2
                 pla
                 sta   zpCode
                 pla
                 sta   PC
                 pla
                 sta   CurSlot
                 dec   NestLiv

* runScriptNested picks the caller up again only if his slot still holds
* the same script and it is still alive: the script we just ran may have
* stopped him, or taken his slot for something else. Carrying on in his
* place would then run whatever landed there.
                 ldx   CurSlot
                 lda   SlotStat,x
                 beq   :sparito
                 lda   SlotNum,x
                 cmp   NestNum
                 bne   :sparito
                 lda   SlotWhere,x
                 cmp   NestWhere
                 bne   :sparito
                 rts
:sparito         lda   #1
                 sta   SlotFuori
                 rts

*=======================================================================
* LeggiObj - from ObjCd/ObjIdx get position, size and picture
*=======================================================================
LeggiObj         lda   #28                  ; the first table holds the
                 clc                        ; pictures
                 adc   ObjIdx
                 tay
                 lda   [zpRaw],y
                 sta   ObjImgOff
                 bne   :hasimg
                 brl   :esci
:hasimg          anop

* A hundred and seventy-one objects in the game have no picture of their
* own: the easel and the crate in the studio, the stairs, the things
* that are simply painted into the background. Their entry in the
* picture table is not zero, as one would hope - it points at where the
* descriptions begin, just past the last real picture. Decoding from
* there reads the descriptions as if they were pixels, and since an
* object lays its own mask down as well, it sprays the mask plane with
* nonsense: whoever walks past comes out full of holes. So: a picture
* that does not begin before the descriptions is not a picture.
                 lda   ObjImgOff            ; ObjConfine: set by DecodeRoom
                 cmp   ObjConfine
                 bcc   :inconfine
                 brl   :esci
:inconfine       anop

                 lda   ObjCd
                 clc
                 adc   #7
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 asl   a
                 asl   a
                 sta   DstX
                 lda   ObjCd
                 clc
                 adc   #8
                 tay
                 lda   [zpRaw],y
                 and   #$007F
                 asl   a
                 asl   a
                 asl   a
                 sta   DstY
                 lda   ObjCd
                 clc
                 adc   #9
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 asl   a
                 asl   a
                 sta   BlkW
                 bne   :hasw
                 brl   :esci
:hasw            lda   ObjCd
                 clc
                 adc   #13
                 tay
                 lda   [zpRaw],y
                 and   #$00F8
                 sta   BlkH
                 bne   :hash
                 brl   :esci
:hash            anop

* Room 3 stairs (#134) shares door #135's OBIM but claims 56x80; decoding
* that many strips runs off the real 48x64 phone-office image and paints
* garbage (looks like an "exploded" Zak) into the apartment doorway. The
* stairs are already in the room background — #134 is hotspot-only.
* Belt: the id test, and the size and place it lands at.
                 lda   IsZak
                 beq   :gemcheck
                 lda   CurRoom
                 cmp   #3
                 bne   :gemcheck
                 lda   ObjCd
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y            ; object id (byte)
                 and   #$00FF
                 cmp   #134
                 beq   :skip134
* Oversized twin of the phone-office door OBIM in the doorway strip:
* even if the id byte were wrong, BlkH 80 at x≈304 is the spray.
                 lda   BlkH
                 cmp   #72
                 bcc   :gemcheck
                 lda   DstX
                 cmp   #300
                 bcc   :gemcheck
                 cmp   #370
                 bcs   :gemcheck
:skip134         brl   :esci
:gemcheck        anop

* There used to be a general rule here: if another object shares this
* OBIM and is smaller, this one is the oversized fake, skip it. It was
* written for #134 above and then asked of every object in every room -
* and sharing an OBIM is ordinary in V2. It threw away 177 objects in Zak
* and 162 in Maniac: the television, the refrigerator, the bus, the
* Golden Gate Bridge, the front door, the nuclear reactor. Mostly
* invisible, because those objects are usually off; but when a script
* lights one, nothing is drawn. The power outlet is such a twin of the
* infrared sensor, which is why using the cord on it set the state and
* drew nothing. In room 3 it would have taken the bus and the bridge too.
* The two explicit tests above name the one object that is really wrong.
:gemok           anop

                 lda   DstX                 ; has to fit inside
                 clc
                 adc   BlkW
                 cmp   RoomW
                 beq   :altezza
                 bcc   :altezza
                 brl   :esci
:altezza         lda   DstY
                 clc
                 adc   BlkH
                 cmp   RoomH
                 beq   :ok
                 bcc   :ok
                 brl   :esci
:ok              clc
                 rts
:esci            sec
                 rts

*=======================================================================
* PuliscoRett - put the clean background back where the object is
*=======================================================================
* In the dark zpBg still holds the lit room (so the light switch can
* restore it). Copying it here is what left a trail of doorway and floor
* behind the kid in the library.
PuliscoRett      lda   Vars+VO_LIGHTS
                 and   #6
                 bne   :luce
                 jmp   NeroRett
:luce            lda   zpBg
                 sta   zpSrcR
                 lda   zpBg+2
                 sta   zpSrcR+2
                 lda   zpPix
                 sta   zpDstR
                 lda   zpPix+2
                 sta   zpDstR+2
* RettCopia - the rectangle DstX/DstY/BlkW/BlkH from [zpSrcR] to [zpDstR],
* two buffers laid out like the room
RettCopia        lda   BlkW
                 lsr   a
                 sta   TmpW2                ; bytes to copy per row
                 beq   RettFine
                 dec   a
                 sta   MvnC
                 lda   zpSrcR
                 sta   MvnPtrS
                 lda   zpDstR
                 sta   MvnPtrD
                 lda   zpSrcR+2
                 sta   MvnSrcB
                 lda   zpDstR+2
                 sta   MvnDstB
                 lda   DstX
                 lsr   a
                 sta   ColByte              ; the column, in bytes
                 lda   DstY
                 sta   Riga
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   ColByte
                 sta   MvnS
                 lda   zpSrcR               ; both whole banks, as zpPix, zpBg
                 ora   zpDstR               ; and zpObj are: one block move a
                 ora   NoFast               ; row and nothing else checked
                 bne   RettRiga
                 brl   RettBanchi
RettRiga         jsr   MvnZp
                 bcs   RettLento
RettOk           inc   Riga
                 lda   Riga
                 sec
                 sbc   DstY
                 cmp   BlkH
                 bcs   RettFine
                 lda   MvnS
                 clc
                 adc   Pitch
                 sta   MvnS
                 bra   RettRiga
RettFine         rts

RettLento        ldy   MvnS
                 ldx   #0
:pix             lda   [zpSrcR],y
                 sta   [zpDstR],y
                 iny
                 iny
                 inx
                 inx
                 cpx   TmpW2
                 bcc   :pix
                 bra   RettOk

* RettBanchi - RettCopia between two buffers that each start a bank. The
* room is at most 61440 bytes, so no row can leave its bank, and source
* and destination offsets are the same. The move leaves DBR on the
* destination, so what the loop needs is on the stack.
RettBanchi       sep   #$20
                 mx    %10
                 lda   zpDstR+2
                 sta   :op+1
                 lda   zpSrcR+2
                 sta   :op+2
                 rep   #$30
                 mx    %00
                 lda   BlkH
                 beq   :fine
                 pha                        ; 5,s: rows
                 lda   Pitch
                 sec
                 sbc   TmpW2
                 pha                        ; 3,s: row to row
                 lda   MvnC
                 pha                        ; 1,s: bytes, less one
                 ldx   MvnS
                 txy
:r               lda   1,s
:op              mvn   $00,$00
                 lda   5,s
                 dec   a
                 beq   :via
                 sta   5,s
                 txa
                 clc
                 adc   3,s
                 tax
                 tay
                 bra   :r
:via             pla
                 pla
                 pla
                 phk
                 plb
:fine            rts

* NeroRett - the same rectangle, black, for a dark room
NeroRett         lda   BlkW
                 lsr   a
                 sta   TmpW2
                 beq   :fine
                 lda   DstX
                 lsr   a
                 sta   ColByte
                 lda   DstY
                 sta   Riga
:riga            lda   Riga
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   ColByte
                 tay
                 ldx   #0
                 lda   #0
:pix             sta   [zpPix],y
                 iny
                 iny
                 inx
                 inx
                 cpx   TmpW2
                 bcc   :pix
                 inc   Riga
                 lda   Riga
                 sec
                 sbc   DstY
                 cmp   BlkH
                 bcc   :riga
:fine            rts

*=======================================================================
* AggiornaOggetto - redraw an object when its state changes
*=======================================================================
* On: the background goes back and the picture is decompressed over it.
* Off: the background alone is enough.
* The object is the one in ObjNo: it is copied into ObjFound too, which
* is where TrovaOggetto reads. Without this, callers coming from
* setState/clearState ended up redrawing the last object that passed by.
* The object's own square is redrawn here. When that cannot be done -
* the object is not in this room, or has no picture of its own - the
* whole room is composed again instead.
*
* That fallback matters. Before, every state change ended in a full
* compose, so an object that this routine could not draw was picked up
* by the next one anywhere in the room. Without it, such an object would
* simply never appear again, which is a worse bug than a slow frame.
AggiornaOggetto  lda   RoomH
                 bne   :stanza
                 rts
:stanza          lda   ObjNo
                 sta   ObjFound
                 jsr   TrovaOggetto
                 bcc   :qui
* Not in this room: nothing on screen can change. Composing the room again
* draws this room's objects only, so it showed exactly what was there -
* and in Maniac's front yard a global script flips objects 547-553 of
* another room about twice a second, which cost a whole compose, every
* costume and a full blit each time (a third of the frames while walking).
                 lda   NoFast
                 bne   :tutta
                 rts
:qui             jsr   LeggiObj
                 bcc   :posso
:tutta           lda   #1
                 sta   DaComporre
                 lda   #1
                 sta   ActDirty
                 sta   ActTutti
                 rts
:posso           jsr   PuliscoRett

                 lda   DstX                 ; the piece of room that was
                 sta   AggX                 ; just put back as it was
                 lda   DstY
                 sta   AggY
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   AggR
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   AggB

* The masks in that square are stale too: put the room's own plane back
* there and let RidisegnaRett stamp the lit objects' masks over it. This
* used to be a DaComporre, that is a whole-room compose - copying the
* 51200 bytes of the picture and decoding the whole mask again for one
* button lighting up. In the aliens' room that was 79% of the time.
                 lda   #1
                 sta   MascRett
                 jsr   BaseMascRett
                 jsr   RidisegnaRett
                 stz   MascRett
* There may be a character under that object: putting the background
* back has just erased his legs. Only the ones the square actually
* touches, though. ActTutti repainted every costume in the room on every
* object state change, so in the kitchen three characters were redrawn
* for each frame of what the television was showing.
                 jsr   MarcaToccatiTutti
                 lda   #1
                 sta   ActDirty

                 lda   AggX                 ; what goes to the screen is that
                 sta   DstX                 ; piece, not the last object
                 lda   AggY                 ; that was redrawn
                 sta   DstY
                 lda   AggR
                 sec
                 sbc   AggX
                 sta   BlkW
                 lda   AggB
                 sec
                 sbc   AggY
                 sta   BlkH
                 jsr   SalvaRettObj         ; the object changed: zpObj follows
                 jsr   ScuroFuori           ; and, in the beam's dark, zpPix not
                 jsr   SegnaRett
:fine            rts

*=======================================================================
* RidisegnaRett - put back every lit object that touches that piece
*=======================================================================
* Redrawing the object that changed is not enough: there can be another
* lit one in the same place. On the kid-selection screen the white frame
* around the chosen kid and the kid blinking sit exactly on top of each
* other, and whichever went off last took the other with it.
* In the dark the room is black and the objects are not drawn, so putting
* one back after a state change would light it up on its own: the door of
* the library kept showing the lit room behind it, and only a trip through
* the light switch washed it away.
RidisegnaRett    lda   Vars+VO_LIGHTS
                 and   #6
                 bne   :c_eluce
                 rts
:c_eluce         ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   AggNum
                 bne   :cisono
                 rts
:cisono          asl   a
                 sta   AggLen
                 lda   AggNum
                 dec   a
                 asl   a
                 sta   AggIdx

:lp              lda   GeoOn
                 beq   :nogeo
                 ldx   AggIdx
                 cpx   #GEOMAX*2
                 bcs   :nogeo
                 lda   GeoW,x
                 bne   :hasgeo
                 brl   :prossimo            ; no picture
:hasgeo          lda   GeoX,x
                 cmp   AggR
                 bcc   :gx1
                 brl   :prossimo
:gx1             lda   GeoX,x
                 clc
                 adc   GeoW,x
                 cmp   AggX
                 beq   :gfar
                 bcs   :gx2
:gfar            brl   :prossimo
:gx2             lda   GeoY,x
                 cmp   AggB
                 bcc   :gy1
                 brl   :prossimo
:gy1             lda   GeoY,x
                 clc
                 adc   GeoH,x
                 cmp   AggY
                 beq   :gfar2
                 bcs   :nogeo
:gfar2           brl   :prossimo
:nogeo           lda   AggIdx               ; LeggiObj takes the picture from
                 sta   ObjIdx               ; ObjIdx: without this it redraws
                 lda   #28                  ; another object's picture
                 clc
                 adc   AggLen
                 adc   AggIdx
                 tay
                 lda   [zpRaw],y
                 sta   ObjCd
                 bne   :c_eobj
                 brl   :prossimo
:c_eobj          clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 sta   ObjNo
                 jsr   GetObjState
                 and   #8
                 bne   :acceso
                 brl   :prossimo
:acceso          lda   AggLen
                 sta   PadreLen
                 jsr   PadreOk
                 bcc   :padreok
                 brl   :prossimo
:padreok         jsr   LeggiObj
                 bcc   :letto
                 brl   :prossimo
:letto           anop

                 lda   DstX                 ; do they touch?
                 cmp   AggR
                 bcc   :xok1
                 brl   :prossimo
:xok1            lda   DstX
                 clc
                 adc   BlkW
                 cmp   AggX
                 beq   :prossl
                 bcc   :prossl
                 lda   DstY
                 cmp   AggB
                 bcs   :prossl
                 lda   DstY
                 clc
                 adc   BlkH
                 cmp   AggY
                 beq   :prossl
                 bcc   :prossl
                 bra   :tocca
:prossl          brl   :prossimo
:tocca           lda   ObjImgOff
                 sta   SrcOff
                 lda   DstX
                 cmp   AggX
                 bcc   :clip
                 lda   DstY
                 cmp   AggY
                 bcc   :clip
                 lda   DstX
                 clc
                 adc   BlkW
                 cmp   AggR
                 beq   :dentro
                 bcs   :clip
:dentro          lda   DstY
                 clc
                 adc   BlkH
                 cmp   AggB
                 beq   :noclip
                 bcs   :clip
:noclip          stz   ClipOn
                 bra   :decod
:clip            lda   AggX
                 sta   ClipX1
                 lda   AggR
                 sta   ClipX2
                 lda   AggY
                 sta   ClipY1
                 lda   AggB
                 sta   ClipY2
                 lda   #1
                 sta   ClipOn
:decod           jsr   PrepSkipCloud8
                 jsr   ObjDecode            ; DecodeRLE, or the picture kept
                 stz   SkipCloud8
* DecodeRLE always runs the whole stream (clipping only drops the stores),
* so SrcIdx is where this object's own mask begins. Clipping does not
* apply to the plane: stamping the object's whole mask is what the full
* compose did anyway, and it is the same bytes every time.
                 lda   MascRett
                 beq   :nomasc
                 jsr   DecodeMaschera
:nomasc          stz   ClipOn

:prossimo        lda   AggIdx
                 sec
                 sbc   #2
                 sta   AggIdx
                 bmi   :fine
                 brl   :lp
:fine            rts

*=======================================================================
* ObjDecode - an object drawn whole: its picture as decoded before
*=======================================================================
* Some objects are animated by changing state every frame, and their
* pictures are a pixel a run: the fire in Zak's cave (objects 275-280)
* cost two hundred thousand cycles a frame to decode, most of the frame.
* An object drawn whole (no clip, even column, even width) writes every
* byte of its rectangle, so the bytes can be kept the first time and put
* back the next: a cache of OCSIZE bytes, emptied when the room changes or
* when it is full. SrcIdx and zpSrc are left as DecodeRLE leaves them,
* for the mask.
OCSIZE           =     8192
OCMAX            =     24                   ; entries of 16 bytes
OCBIG            =     4096                 ; larger pictures are not kept
ObjDecode        lda   ClipOn
                 ora   SkipCloud8
                 ora   NoFast
                 bne   :decodifica
                 lda   DstX
                 ora   BlkW
                 and   #1
                 beq   :pari
:decodifica      jmp   DecodeRLE
:pari            lda   OcOk
                 beq   :decodifica
                 lda   CurRoom
                 cmp   OcRoom
                 beq   :stanza
                 sta   OcRoom
                 stz   OcEnd
                 stz   OcUsed
:stanza          lda   BlkW
                 lsr   a
                 sta   OcRow
                 lda   #0
                 ldx   BlkH
                 beq   :decodifica
:mul             clc
                 adc   OcRow
                 cmp   #OCBIG+1
                 bcs   :decodifica
                 dex
                 bne   :mul
                 sta   OcSize
                 ldx   #0
:cerca           cpx   OcEnd
                 bcs   :manca
                 lda   OcTab,x
                 cmp   SrcOff
                 bne   :nx
                 lda   OcTab+2,x
                 cmp   zpRaw
                 bne   :nx
                 lda   OcTab+4,x
                 cmp   zpRaw+2
                 bne   :nx
                 lda   OcTab+6,x
                 cmp   BlkW
                 bne   :nx
                 lda   OcTab+8,x
                 cmp   BlkH
                 beq   :trovato
:nx              txa
                 clc
                 adc   #16
                 tax
                 bra   :cerca

:trovato         lda   OcTab+12,x
                 sta   SrcIdx
                 lda   zpRaw                ; where DecodeRLE leaves it
                 clc
                 adc   SrcOff
                 sta   zpSrc
                 sta   SrcBase
                 lda   zpRaw+2
                 adc   #0
                 sta   zpSrc+2
                 lda   OcTab+10,x
                 stz   OcDir                ; kept -> picture
                 jmp   OcCopia

:manca           jsr   DecodeRLE
                 lda   OcEnd
                 cmp   #OCMAX*16
                 bcs   :vuota
                 lda   OcUsed
                 clc
                 adc   OcSize
                 cmp   #OCSIZE+1
                 bcc   :posto
:vuota           stz   OcEnd                ; full: start again
                 stz   OcUsed
:posto           ldx   OcEnd
                 lda   SrcOff
                 sta   OcTab,x
                 lda   zpRaw
                 sta   OcTab+2,x
                 lda   zpRaw+2
                 sta   OcTab+4,x
                 lda   BlkW
                 sta   OcTab+6,x
                 lda   BlkH
                 sta   OcTab+8,x
                 lda   OcUsed
                 sta   OcTab+10,x
                 lda   SrcIdx
                 sta   OcTab+12,x
                 txa
                 clc
                 adc   #16
                 sta   OcEnd
                 lda   OcUsed
                 pha
                 clc
                 adc   OcSize
                 sta   OcUsed
                 pla
                 ldx   #1
                 stx   OcDir                ; picture -> kept
                 jmp   OcCopia

* OcAlloca - at start, before the cel cache takes what is left: memory
* taken while playing may be memory GS/OS and the Sound Manager need.
OcAlloca         stz   OcOk
                 PushLong #OCSIZE
                 PushWord #$C010            ; one bank: 16-bit offsets
                 jsr   GetBlock
                 bcs   :fine
                 lda   BlockLo
                 sta   OcBase
                 lda   BlockHi
                 sta   OcBase+2
                 lda   #1
                 sta   OcOk
:fine            rts

* OcCopia - A = offset in the cache; OcDir 0: cache to the picture at
* DstX/DstY, 1: the other way. OcRow bytes a row, BlkH rows.
OcCopia          clc
                 adc   OcBase
                 sta   zpSrcR
                 lda   OcBase+2
                 sta   zpSrcR+2
                 lda   DstY
                 asl   a
                 tax
                 lda   DstX
                 lsr   a
                 clc
                 adc   RowOff,x
                 clc
                 adc   zpPix
                 sta   zpDstR
                 lda   zpPix+2
                 sta   zpDstR+2
                 lda   BlkH
                 sta   OcRighe
                 lda   OcRow                ; two bytes at a time, and the
                 and   #$FFFE               ; odd one, if any, alone
                 sta   OcPari
:riga            ldy   #0
                 lda   OcDir
                 bne   :tienila
                 cpy   OcPari
                 bcs   :m1
:metti           lda   [zpSrcR],y
                 sta   [zpDstR],y
                 iny
                 iny
                 cpy   OcPari
                 bcc   :metti
:m1              cpy   OcRow
                 bcs   :avanti
                 sep   #$20
                 mx    %10
                 lda   [zpSrcR],y
                 sta   [zpDstR],y
                 rep   #$20
                 mx    %00
                 bra   :avanti
:tienila         cpy   OcPari
                 bcs   :t1
:tl              lda   [zpDstR],y
                 sta   [zpSrcR],y
                 iny
                 iny
                 cpy   OcPari
                 bcc   :tl
:t1              cpy   OcRow
                 bcs   :avanti
                 sep   #$20
                 mx    %10
                 lda   [zpDstR],y
                 sta   [zpSrcR],y
                 rep   #$20
                 mx    %00
:avanti          lda   zpSrcR
                 clc
                 adc   OcRow
                 sta   zpSrcR
                 lda   zpDstR
                 clc
                 adc   Pitch
                 sta   zpDstR
                 dec   OcRighe
                 bne   :riga
                 rts

*=======================================================================
* SegnaRett - mark that only this piece needs blitting to the screen
*=======================================================================
* Up to four rectangles. Two people talking at opposite ends of the
* room used to become one strip the width of the screen, and the pointer
* blinked on every mouth frame. Distant boxes stay apart; only those
* that touch (or nearly) are merged.
NDIRTYMAX        =     4
MARGINE          =     0              ; merge only if the boxes really touch

SegnaRett        lda   Redraw
                 cmp   #1
                 bne   :c_e
                 rts
:c_e             cmp   #2
                 beq   :gia
                 lda   DstX
                 sta   DirtyXs
                 lda   DstY
                 sta   DirtyYs
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   DirtyRs
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   DirtyBs
                 lda   #1
                 sta   DirtyN
                 lda   #2
                 sta   Redraw
                 rts

:gia             stz   DirtyI
:prova           ldx   DirtyI
                 lda   DirtyRs,x
                 clc
                 adc   #MARGINE
                 cmp   DstX
                 bcc   :no
                 lda   DstX
                 clc
                 adc   BlkW
                 clc
                 adc   #MARGINE
                 cmp   DirtyXs,x
                 bcc   :no
                 lda   DirtyBs,x
                 clc
                 adc   #MARGINE
                 cmp   DstY
                 bcc   :no
                 lda   DstY
                 clc
                 adc   BlkH
                 clc
                 adc   #MARGINE
                 cmp   DirtyYs,x
                 bcc   :no
                 brl   UniInX
:no              lda   DirtyI
                 clc
                 adc   #2
                 sta   DirtyI
                 lda   DirtyN
                 asl   a
                 cmp   DirtyI
                 bne   :prova
                 lda   DirtyN
                 cmp   #NDIRTYMAX
                 bcs   :forza
                 asl   a
                 tax
                 lda   DstX
                 sta   DirtyXs,x
                 lda   DstY
                 sta   DirtyYs,x
                 lda   DstX
                 clc
                 adc   BlkW
                 sta   DirtyRs,x
                 lda   DstY
                 clc
                 adc   BlkH
                 sta   DirtyBs,x
                 inc   DirtyN
                 rts
:forza           ldx   #0
UniInX           lda   DstX
                 cmp   DirtyXs,x
                 bcs   :nl
                 sta   DirtyXs,x
:nl              lda   DstY
                 cmp   DirtyYs,x
                 bcs   :nt
                 sta   DirtyYs,x
:nt              lda   DstX
                 clc
                 adc   BlkW
                 cmp   DirtyRs,x
                 bcc   :nr
                 sta   DirtyRs,x
:nr              lda   DstY
                 clc
                 adc   BlkH
                 cmp   DirtyBs,x
                 bcc   :nf
                 sta   DirtyBs,x
:nf              rts

*=======================================================================
* BlitRett - blit only the marked rectangle(s) to the screen
*=======================================================================
BlitRett         lda   DirtyN
                 beq   :fine
                 stz   DirtyI
:lp              ldx   DirtyI
                 lda   DirtyXs,x
                 sta   DirtyX
                 lda   DirtyYs,x
                 sta   DirtyY
                 lda   DirtyRs,x
                 sta   DirtyR
                 lda   DirtyBs,x
                 sta   DirtyB
                 jsr   BlitUno
                 lda   DirtyI
                 clc
                 adc   #2
                 sta   DirtyI
                 lda   DirtyN
                 asl   a
                 cmp   DirtyI
                 bne   :lp
:fine            rts

BlitUno          jsr   SottoIlPuntatore
                 bcs   :nascosto
                 jsr   BlitRettReal
* The pointer moves by interrupt, also while the rectangle is going out:
* if it got there meanwhile, what it kept to put back is half old. Hiding
* it puts that back, and the rectangle goes over it once more.
                 jsr   SottoIlPuntatore
                 bcs   :nascosto
                 rts
:nascosto        _HideCursor
                 jsr   BlitRettReal
                 _ShowCursor
                 rts

*=======================================================================
* SottoIlPuntatore - does the dirty rectangle pass under the pointer?
*=======================================================================
* Hiding and showing QuickDraw's pointer on every frame makes it blink.
* But that is only needed when what is about to be blitted passes under
* it: the rectangle of a character walking on the other side of the
* screen does not touch it.
* _GetMouse already gives the new place while the pointer on the screen is
* still at the old one, until the next interrupt draws it. So the test is
* on the box that holds this place and those of the last two passes
* (MouAX/MouBX, kept by GuardaVerbo), with PUNTMAR around for what
* QuickDraw keeps beside the arrow, whole words each side.
SottoIlPuntatore PushPtr PuntoMou
                 _GetMouse
                 ldx   #2                   ; the horizontal, then the vertical
:asse            lda   PuntoMou,x
                 sta   PunMin,x
                 sta   PunMax,x
                 lda   MouA,x
                 jsr   :allarga
                 lda   MouB,x
                 jsr   :allarga
                 dex
                 dex
                 bpl   :asse

                 lda   DirtyY               ; the rectangle is in room
                 clc                        ; coordinates: to the screen
                 adc   #ROOMTOP
                 sec
                 sbc   #16+PUNTMAR          ; the pointer's height
                 bmi   :y1
                 cmp   PunMax
                 beq   :y1
                 bcs   :libero
:y1              lda   DirtyB
                 clc
                 adc   #ROOMTOP+PUNTMAR
                 cmp   PunMin
                 bcc   :libero
                 lda   DirtyX
                 sec
                 sbc   ScrollX
                 sec
                 sbc   #16+PUNTMAR
                 bmi   :x1
                 cmp   PunMax+2
                 beq   :x1
                 bcs   :libero
:x1              lda   DirtyR
                 sec
                 sbc   ScrollX
                 bmi   :libero
                 clc
                 adc   #PUNTMAR
                 cmp   PunMin+2
                 bcc   :libero
                 sec
                 rts
:libero          clc
                 rts
:allarga         cmp   PunMin,x
                 bcs   :nonmin
                 sta   PunMin,x
:nonmin          cmp   PunMax,x
                 bcc   :nonmax
                 sta   PunMax,x
:nonmax          rts

BlitRettReal     lda   DirtyB               ; clip to what is visible
                 cmp   #ROOMROWS
                 bcc   :bassook
                 lda   #ROOMROWS
                 sta   DirtyB
:bassook         lda   DirtyY
                 cmp   DirtyB
                 bcc   :altezzaok
:niente          rts

* the starting column, inside the window on screen
:altezzaok       lda   DirtyX
                 cmp   ScrollX
                 bcs   :dentro
                 lda   ScrollX
:dentro          sta   ClipX
                 sec
                 sbc   ScrollX
                 lsr   a
                 sta   ColScr               ; starting byte on screen
                 lda   ClipX
                 lsr   a
                 sta   ColRoom              ; and in the room buffer

* and the ending one
                 lda   DirtyR
                 sec
                 sbc   ScrollX
                 bmi   :niente
                 cmp   #SCRPIX
                 bcc   :destraok
                 lda   #SCRPIX
:destraok        inc   a                    ; round up to the byte
                 lsr   a
                 cmp   ColScr
                 bcc   :niente
                 beq   :niente
                 sec
                 sbc   ColScr
                 sta   ByteCount            ; how many bytes, not how many times:
                                            ; the loop writes two at a time

                 lda   DirtyY
                 sta   Riga
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   ColRoom
                 sta   MvnS
                 lda   DirtyY
                 clc
                 adc   #ROOMTOP
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 clc
                 adc   ColScr
                 sta   MvnD
                 lda   ByteCount
                 dec   a
                 sta   MvnC
:riga            jsr   MvnRiga
                 inc   Riga
                 lda   Riga
                 cmp   DirtyB
                 bcs   :blitok
                 lda   MvnS
                 clc
                 adc   Pitch
                 sta   MvnS
                 lda   MvnD
                 clc
                 adc   #SCRW
                 sta   MvnD
                 bra   :riga
:blitok          rts

*=======================================================================
* DrawRoom - blit the whole window that starts at ScrollX
*=======================================================================
DrawRoom         _HideCursor
                 jsr   DrawRoomReal
                 _ShowCursor
                 rts

DrawRoomReal     lda   RoomH
                 bne   :c_e
                 lda   ScrollX
                 sta   ScrollDis
                 rts                        ; room 0: keep the last picture

:c_e             jsr   PreparaBuio
                 lda   ScrollX
                 sta   ScrollDis            ; from here on the screen shows
                 lsr   a                    ; this scroll position
                 sta   SrcRow
                 do    BENCH
                 jsr   Bench
                 fin
                 lda   SlamOn
                 beq   :mvn
                 lda   BuioOn
                 bne   :mvn
                 jsr   SlamStanza
                 brl   :sotto
:mvn             lda   #ROOMOFF
                 sta   DstRow
                 stz   Riga
                 lda   #ROOMOFF2
                 sta   FineRiga

:riga            lda   Riga
                 cmp   RoomH
                 bcc   :dentro
                 brl   :sotto
:dentro          cmp   #ROOMROWS
                 bcc   :dentro2
                 brl   :sotto
:dentro2         lda   BuioOn
                 beq   :normale

                 lda   Riga                 ; the lit piece of the row
                 clc
                 adc   #ROOMTOP
                 jsr   RigaBuia
                 lda   DstRow               ; black on the left
                 sta   FillStart
                 lda   BuioL
                 lsr   a
                 clc
                 adc   DstRow
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 lda   BuioR                ; black on the right
                 lsr   a
                 clc
                 adc   DstRow
                 sta   FillStart
                 lda   FineRiga
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 lda   BuioL                ; and in between it is copied
                 lsr   a
                 clc
                 adc   SrcRow
                 tay
                 lda   BuioR
                 lsr   a
                 clc
                 adc   DstRow
                 sta   FineCopia
                 lda   BuioL
                 lsr   a
                 clc
                 adc   DstRow
                 tax
                 bra   :prova

:normale         ldy   SrcRow
                 ldx   DstRow
                 lda   FineRiga
                 sta   FineCopia
:prova           cpx   FineCopia
                 bcs   :avanza
                 stx   MvnD
                 sty   MvnS
                 lda   FineCopia
                 sec
                 sbc   MvnD
                 dec   a                    ; the move counts from zero
                 sta   MvnC
                 jsr   MvnRiga

:avanza          lda   SrcRow
                 clc
                 adc   Pitch
                 sta   SrcRow
                 lda   DstRow
                 clc
                 adc   #SCRW
                 sta   DstRow
                 clc
                 adc   #SCRW
                 sta   FineRiga
                 inc   Riga
                 brl   :riga

* below the room it is blacked out down to the panel
:sotto           lda   Riga
                 clc
                 adc   #ROOMTOP
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 sta   FillStart
                 lda   #PANOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 rts

*=======================================================================
* MvnRiga - one row of the picture, from the room buffer to the screen
*=======================================================================
* In: MvnS = where it comes from, MvnD = where it goes, MvnC = how many
*     bytes, less one
*
* A block move does seven cycles a byte where the copy loop did
* twenty-nine every two: sixteen of those twenty-nine were iny, inx, cpx
* and bcc, that is advancing and comparing rather than moving pixels. On
* the machine it came out at 12.9 cycles a byte against 17.7, because
* writing on $E1 costs more than the instructions do.
*
* But a block move stays inside one bank, where a long pointer carries
* into the next by itself, and the Memory Manager puts the sixty-thousand
* byte room buffer wherever it likes: the last rows of a wide room fall
* on the other side. So the address is worked out in full every row, the
* bank goes into the instruction, and the one row that would run off the
* end is copied the old way.
MvnRiga          lda   MvnS
                 clc
                 adc   zpPix
                 sta   MvnX
                 lda   #0
                 adc   #0                   ; the carry into the bank
                 sta   MvnRip
                 lda   MvnX
                 clc
                 adc   MvnC
                 bcs   MvnPiedi             ; the row crosses a bank
                 sep   #$20
                 mx    %10
                 lda   zpPix+2
                 clc
                 adc   MvnRip
                 sta   MvnBanco
                 rep   #$30
                 mx    %00
                 ldx   MvnX
                 lda   MvnD
                 clc
                 adc   #$2000               ; the screen inside bank $E1
                 tay
                 lda   MvnC
                 jmp   MvnMove

MvnMove          mvn   $02,$E1              ; the source bank is written in
                 phk                        ; the move leaves its own bank
                 plb                        ; in the data bank register
                 rts
MvnBanco         =     MvnMove+2

MvnPiedi         ldy   MvnS
                 ldx   MvnD
                 lda   MvnC
                 inc   a
                 sta   MvnN
                 stz   MvnI
:pix             lda   [zpPix],y
                 stal  SHRBASE,x
                 iny
                 iny
                 inx
                 inx
                 inc   MvnI
                 inc   MvnI
                 lda   MvnI
                 cmp   MvnN
                 bcc   :pix
                 rts

*=======================================================================
* SlamStanza - the whole window onto the screen through the stack
*=======================================================================
* MVN onto $E1 pays a 1 MHz write for every byte and refetches its own
* three bytes each time. Here the stack sits in the window's rows: with
* RAMWRT on, bank $00 writes land in bank $01, and with SHR shadowing on
* bank $01 is copied onto $E1 as it is written. Each word is then
*     lda >room,x / pha
* read straight from the room buffer, so there is no second copy as a
* PEI slam would need (the room is 960 wide and lives in its own bank).
* The code is built once by SlamGen: one row of eighty words, from the
* right end back, since the stack grows down; X walks up the room by
* Pitch, S runs down the screen by itself. Interrupts are let in between
* rows, with the real stack back and RAMWRT off.
* In: SrcRow = the window's offset in the room; out: Riga = rows done.
SlamStanza       lda   RoomH
                 cmp   #ROOMROWS
                 bcc   :h
                 lda   #ROOMROWS
:h               sta   Riga
                 tax
                 lda   SrcRow               ; the bottom row first
:m               dex
                 beq   :x
                 clc
                 adc   Pitch
                 bra   :m
:x               sta   TmpW2
                 lda   Riga                 ; its last byte on the screen
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 clc
                 adc   #$2000+ROOMOFF-1
                 sta   SlamS
                 sep   #$20
                 mx    %10
                 ldal  $00C035              ; SHR shadowing on, for the slam
                 pha
                 and   #$F7
                 stal  $00C035
                 rep   #$30
                 mx    %00
                 ldx   TmpW2
                 ldy   Riga
SlamJsl          jsl   $000000              ; SlamGen writes the address
                 sep   #$20
                 mx    %10
                 pla
                 stal  $00C035
                 rep   #$30
                 mx    %00
                 rts

                 do    BENCH
* Bench - the first full-height room is drawn 32 times with MVN and 32
* times through the stack; the ticks, and NewHandle's answer for bank
* $01, are written at the top and left there ten seconds.
Bench            lda   BenchFatto
                 bne   :no
                 lda   RoomH
                 cmp   #ROOMROWS
                 bcc   :no
                 inc   BenchFatto
                 lda   SlamOn
                 pha
                 stz   SlamOn
                 jsr   :giri
                 sta   BenchM
                 pla
                 sta   SlamOn
                 jsr   :giri
                 pha
                 lda   #15
                 jsr   SetTextColor
                 stz   TxtX
                 stz   TxtY
                 lda   BenchM
                 jsr   DrawHex4
                 inc   TxtX
                 pla
                 jsr   DrawHex4
                 inc   TxtX
                 lda   SlamErr
                 jsr   DrawHex4
                 inc   TxtX
                 lda   SlamOn
                 jsr   DrawHex4
                 jsr   :t
                 sta   BenchA
:w               jsr   :t
                 sec
                 sbc   BenchA
                 cmp   #600
                 bcc   :w
:no              rts
:giri            jsr   :t
                 sta   BenchA
                 lda   #32
:g               pha
                 jsr   DrawRoomReal
                 pla
                 dec   a
                 bne   :g
                 jsr   :t
                 sec
                 sbc   BenchA
                 rts
:t               PushLong #0
                 _GetTick
                 pla
                 plx
                 rts
BenchFatto       ds    2
BenchA           ds    2
BenchM           ds    2
                 fin

* SlamGen - build SlamStanza's code, once zpPix has its block
SlamGen          lda   SlamOn
                 beq   :no
                 PushLong #464                ; SlamProL+400+SlamCodaL, with room
                 PushWord #$C010
                 jsr   GetBlock
                 bcc   :ok
                 stz   SlamOn
:no              rts
:ok              lda   BlockLo
                 sta   $F0
                 sta   SlamJsl+1
                 clc
                 adc   #SlamGiro-SlamPro
                 sta   SlamSalto+1
                 lda   BlockHi
                 sta   $F2
                 sep   #$20
                 mx    %10
                 sta   SlamJsl+3
                 ldx   #0
                 txy
:pro             lda   SlamPro,x
                 sta   [$F0],y
                 iny
                 inx
                 cpx   #SlamProL
                 bcc   :pro
                 rep   #$20
                 mx    %00
                 lda   zpPix
                 clc
                 adc   #SCRW-2
                 sta   TmpW
:corpo           sep   #$20
                 mx    %10
                 lda   #$BF                 ; lda >long,x
                 sta   [$F0],y
                 iny
                 rep   #$20
                 mx    %00
                 lda   TmpW
                 sta   [$F0],y
                 iny
                 iny
                 lda   #$4800               ; the bank, then pha
                 ora   zpPix+2
                 sta   [$F0],y
                 iny
                 iny
                 lda   TmpW
                 cmp   zpPix
                 beq   :coda
                 dec   a
                 dec   a
                 sta   TmpW
                 bra   :corpo
:coda            ldx   #0
                 sep   #$20
                 mx    %10
:tl              lda   SlamCoda,x
                 sta   [$F0],y
                 iny
                 inx
                 cpx   #SlamCodaL
                 bcc   :tl
                 rep   #$20
                 mx    %00

* An accelerator card may keep in its cache what was read from bank $E1,
* and not see the shadow change it: the slam goes through bank $01. Then
* QuickDraw saves the old picture under the pointer and puts it back later
* - black rows left on the office wall, on a real IIgs. So: read some
* words of the screen, change them through the shadow, read them again.
* One that comes back old, and the window is copied with MVN, which writes
* onto $E1 itself. The first row and a half of the window, read whole first.
CacheProva       php
                 sei
                 sep   #$20
                 mx    %10
                 ldal  $00C035
                 pha
                 and   #$F7                 ; shadowing on, as for the slam
                 stal  $00C035
                 rep   #$30
                 mx    %00
                 ldx   #CPROVA-2
:prendi          ldal  $E10000+SLAMADDR-$10000,x
                 sta   CopiaCP,x
                 dex
                 dex
                 bpl   :prendi
                 ldx   #CPROVA-2
:cambia          lda   CopiaCP,x
                 eor   #$FFFF
                 tay
                 sep   #$20
                 mx    %10
                 stal  $00C005              ; bank $00 writes go to bank $01
                 rep   #$20
                 mx    %00
                 tya
                 stal  SLAMADDR-$10000,x
                 sep   #$20
                 mx    %10
                 stal  $00C004
                 rep   #$20
                 mx    %00
                 dex
                 dex
                 bpl   :cambia
                 ldx   #CPROVA-2
:guarda          lda   CopiaCP,x
                 eor   #$FFFF
                 sta   TmpW
                 ldal  $E10000+SLAMADDR-$10000,x
                 cmp   TmpW
                 beq   :vero
                 stz   SlamOn
:vero            lda   CopiaCP,x            ; and back as it was
                 stal  $E10000+SLAMADDR-$10000,x
                 dex
                 dex
                 bpl   :guarda
                 sep   #$20
                 mx    %10
                 pla
                 stal  $00C035
                 rep   #$30
                 mx    %00
                 plp
                 rts

* Copied by SlamGen, never run here. DBR is still the program bank
* when they run, so these variables are the ones in here.
SlamPro          php
                 sei
                 tsc
                 sta   SlamSv
SlamGiro         sep   #$20
                 stal  $00C005              ; RAMWRT: bank $00 writes go to $01
                 rep   #$20
                 lda   SlamS
                 tcs
SlamProL         =     *-SlamPro
SlamCoda         tsc
                 sta   SlamS
                 lda   SlamSv
                 tcs
                 sep   #$20
                 stal  $00C004
                 rep   #$20
                 cli                        ; a pending interrupt goes now
                 txa
                 sec
                 sbc   Pitch
                 tax
                 sei
                 dey
                 beq   SlamFine
SlamSalto        jmp   $0000                ; SlamGen: back to SlamGiro
SlamFine         plp
                 rtl
SlamCodaL        =     *-SlamCoda

*=======================================================================
* MvnZp - copy MvnC+1 bytes at offset MvnS from MvnPtrS/MvnSrcB
*         to MvnPtrD/MvnDstB. Carry set if the copy would wrap a bank.
*=======================================================================
MvnZp            lda   MvnS
                 clc
                 adc   MvnPtrS
                 tax
                 lda   #0
                 adc   #0
                 bne   :fail
                 txa
                 clc
                 adc   MvnC
                 bcs   :fail
                 lda   MvnS
                 clc
                 adc   MvnPtrD
                 tay
                 lda   #0
                 adc   #0
                 bne   :fail
                 tya
                 clc
                 adc   MvnC
                 bcs   :fail
                 lda   MvnS
                 clc
                 adc   MvnPtrS
                 tax
                 lda   MvnS
                 clc
                 adc   MvnPtrD
                 tay
                 sep   #$20
                 mx    %10
                 lda   MvnDstB
                 sta   MvnZpOp+1
                 lda   MvnSrcB
                 sta   MvnZpOp+2
                 rep   #$30
                 mx    %00
                 lda   MvnC
MvnZpOp          mvn   $00,$00
                 phk
                 plb
                 clc
                 rts
:fail            sec
                 rts

*=======================================================================
* ClearScreen / SetPalette / FillArea
*=======================================================================
ClearScreen      stz   FillStart
                 lda   #PANEND
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 rts

FillArea         sta   FillCol
                 lda   FillEnd
                 sec
                 sbc   FillStart
                 cmp   #8
                 bcc   FillLento
                 ldx   FillStart
                 lda   FillCol
                 stal  SHRBASE,x
                 lda   FillStart
                 clc
                 adc   #$2000
                 tax
                 clc
                 adc   #2
                 tay
                 lda   FillEnd
                 sec
                 sbc   FillStart
                 sec
                 sbc   #3
                 bcc   FillLento
                 jmp   FillDoMvn
FillDoMvn        mvn   $E1,$E1
                 phk
                 plb
                 rts
FillLento        ldx   FillStart
                 lda   FillCol
:lp              stal  SHRBASE,x
                 inx
                 inx
                 cpx   FillEnd
                 bcc   :lp
                 rts

* V2 has sixteen colours and they are always the same: one palette,
* written into all sixteen so nobody has to remember which one a
* scanline uses.
SetPalette       ldx   #0
                 lda   #$0000
:scb             stal  SHRBASE+SCBOFF,x
                 inx
                 inx
                 cpx   #200
                 bcc   :scb

                 ldx   #0
:pal             txa
                 and   #$001F
                 tay
                 lda   EgaPal,y
                 stal  SHRBASE+PALOFF,x
                 inx
                 inx
                 cpx   #512
                 bcc   :pal
                 rts

*=======================================================================
* hDrawObject - light an object and turn off whoever was in its place
*=======================================================================
* This is how the white frame of the kid selection moves: not with the
* state, but with this opcode. The original engine turns off every object
* occupying exactly the same rectangle and lights the one asked for.
hDrawObject      jsr   VOW1
                 sta   DrawObj
                 jsr   VOB2                 ; new position: 255 means
                 sta   DrawX                ; mean "leave him where he is"
                 jsr   VOB3
                 sta   DrawY

                 lda   DrawObj
                 sta   ObjFound
                 jsr   TrovaOggetto
                 bcc   :ce
                 brl   :fine
:ce              lda   DrawX                ; 255: leave it where it is
                 cmp   #255
                 beq   :stesso
* A new position. The picture is still at the old one: rub that
* out before the coordinates change, or the dream stamps a copy
* of the girl (and of Zak, and of the hat) at every step.
* The girl walking in (697) is the exception: the original rubs nothing
* out, and there the copies are the scene - five of her in a row, until
* the next clearState08 has the room drawn again (hClearState).
* The copies live in zpObj: with NoFast, or no memory for zpObj, whoever
* is redrawn near them wipes some. The scene goes on all the same.
                 lda   IsZak
                 beq   :togli
                 lda   DrawObj
                 cmp   #697
                 bne   :togli
                 sta   Scia
                 bra   :solopos
:togli           lda   DrawObj
                 sta   ObjNo
                 jsr   GetObjState
                 sta   TmpW
                 and   #8
                 beq   :solopos
                 lda   TmpW
                 and   #$0007               ; state, without "on screen"
                 jsr   PutObjState
                 jsr   AggiornaOggetto
:solopos         lda   DrawObj
                 sta   ObjFound
                 jsr   TrovaOggetto
                 bcs   :fine
                 lda   ObjCd
                 clc
                 adc   #7
                 tay
                 sep   #$20
                 mx    %10
                 lda   DrawX
                 sta   [zpRaw],y
                 iny
                 lda   [zpRaw],y            ; keep the parent-state bit
                 and   #$80
                 ora   DrawY
                 sta   [zpRaw],y
                 rep   #$20
                 mx    %00
                 jsr   GeoSet1              ; the table must follow the object
:stesso          jsr   LeggiObj
                 bcs   :fine
                 lda   DstX
                 sta   RectX
                 lda   DstY
                 sta   RectY
                 lda   BlkW
                 sta   RectW
                 lda   BlkH
                 sta   RectH
                 jsr   SpegniStessoPosto

                 lda   DrawObj              ; and now light this one
                 sta   ObjFound
                 sta   ObjNo
                 jsr   GetObjState
                 ora   #8
                 jsr   PutObjState
                 jsr   AggiornaOggetto
:fine            stz   Esito
                 rts

*=======================================================================
* SpegniStessoPosto - turn off the objects sitting in the same
*                     rectangle as the one about to be lit
*=======================================================================
SpegniStessoPosto
                 ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 bne   :c_e
                 rts
:c_e             asl   a
                 sta   ObjTabLen
                 stz   ScanIdx
:lp              bra   :corpo
:salta           brl   :prossimo            ; trampoline for the short branches
:corpo           lda   ScanIdx
                 sta   ObjIdx
                 jsr   ObjCdDaIdx
                 sta   ObjCd
                 beq   :salta
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 cmp   DrawObj              ; not itself
                 beq   :salta
                 sta   ScanObj
                 lda   GeoOn                ; the table says at once if it is
                 beq   :nogeo               ; not the same rectangle
                 ldx   ScanIdx
                 cpx   #GEOMAX*2
                 bcs   :nogeo
                 lda   GeoX,x
                 cmp   RectX
                 bne   :salta
                 lda   GeoY,x
                 cmp   RectY
                 bne   :salta
                 lda   GeoW,x
                 cmp   RectW
                 bne   :salta
                 lda   GeoH,x
                 cmp   RectH
                 bne   :salta
:nogeo           lda   ScanObj
                 sta   ObjNo
                 jsr   GetObjState
                 and   #8
                 beq   :salta            ; already off

                 jsr   LeggiObj
                 bcs   :salta
                 lda   DstX
                 cmp   RectX
                 bne   :salta
                 lda   DstY
                 cmp   RectY
                 bne   :salta
                 lda   BlkW
                 cmp   RectW
                 bne   :salta
                 lda   BlkH
                 cmp   RectH
                 bne   :salta

                 lda   ScanObj              ; same rectangle: turn off
                 sta   ObjNo
                 sta   ObjFound
                 jsr   GetObjState
                 and   #$FFF7
                 jsr   PutObjState
                 jsr   AggiornaOggetto
                 ldy   #20                  ; AggiornaOggetto has put back
                 lda   [zpRaw],y            ; touch the loop variables
                 and   #$00FF
                 asl   a
                 sta   ObjTabLen

:prossimo        lda   ScanIdx
                 clc
                 adc   #2
                 sta   ScanIdx
                 cmp   ObjTabLen
                 bcs   :fine
                 brl   :lp
:fine            rts

*=======================================================================
* ObjectAt - the object under (FindX, FindY), or zero
*=======================================================================
* Every named room object whose rectangle contains the point is a
* candidate; the smallest area wins, so a cord or a remote beats the TV
* or the sofa they sit on. Parent is the same chain as drawing: that is
* how the cord and the remote stay hidden until the cushions are lifted,
* and how the food stays unclickable while the fridge door is shut.
* State bit 2 is V2 "untouchable"; owner 15 means it is still in the room.
ObjectAt         lda   RoomH
                 bne   :c_e
:vuoto           lda   #0
                 rts
:c_e             ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   NumRoomObj
                 beq   :vuoto
                 asl   a
                 sta   ObjTabLen
                 beq   :vuoto
                 stz   ObjIdx
                 stz   ObjWant
                 lda   #$FFFF
                 sta   BestArea
:lp              lda   ObjIdx
                 jsr   ObjCdDaIdx
                 sta   ObjCd
                 beq   :salto
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 sta   ObjNo
                 beq   :salto
                 jsr   GetObjOwner
                 cmp   #15
                 bne   :salto
                 jsr   GetObjState
                 and   #2
                 bne   :salto
* Zak: skip nameless scenery so random hotspots do not steal clicks.
* The save screen's Save/Load/Cancel (703-705) and Game A-J builders
* are nameless on purpose - allow them while the disk UI is open.
                 lda   IsZak
                 beq   :mmok
                 lda   DiscoAperto
                 bne   :mmok
                 jsr   NomeC_e
                 bcc   :mmok
                 lda   ObjCd                ; nameless, but with a verb table
                 clc                        ; (the destination screen's OK,
                 adc   #15                  ; Cancel and list rows): keep it
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 beq   :salto
:mmok            lda   ObjTabLen
                 sta   PadreLen
                 jsr   PadreOk
                 bcs   :salto
                 jsr   RettSotto
                 bcc   :cand
:salto           brl   :prossimo
:cand            jsr   AreaObj
                 cmp   BestArea
                 bcs   :prossimo
                 sta   BestArea
                 lda   ObjNo
                 sta   ObjWant
:prossimo        lda   ObjIdx
                 clc
                 adc   #2
                 sta   ObjIdx
                 cmp   ObjTabLen
                 bcs   :fine
                 brl   :lp
:fine            lda   ObjWant
                 rts

* NomeC_e - carry set if this object has no name to put on the sentence
NomeC_e          lda   ObjCd
                 clc
                 adc   #14
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 beq   :no
                 clc
                 adc   ObjCd
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 beq   :no
                 clc
                 rts
:no              sec
                 rts

* AreaObj - A = width * height of ObjCd
AreaObj          lda   ObjCd
                 clc
                 adc   #9
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 lda   ObjCd
                 clc
                 adc   #13
                 tay
                 lda   [zpRaw],y
                 and   #$00F8
                 sta   TmpW2
                 lda   #0
                 ldx   TmpW
                 beq   :zero
:mul             clc
                 adc   TmpW2
                 dex
                 bne   :mul
:zero            rts

* RettSotto - is (FindX,FindY) inside ObjCd's rectangle?
* Carry clear if it is. Same edges as ScummVM V2: left/top inclusive,
* right/bottom exclusive, height from the high bits of byte 13.
RettSotto        lda   ObjCd
                 clc
                 adc   #7
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 lda   FindX
                 cmp   TmpW
                 bcc   :no
                 lda   ObjCd
                 clc
                 adc   #9
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 cmp   FindX
                 beq   :no
                 bcc   :no
                 lda   ObjCd
                 clc
                 adc   #8
                 tay
                 lda   [zpRaw],y
                 and   #$007F
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 lda   FindY
                 cmp   TmpW
                 bcc   :no
                 lda   ObjCd
                 clc
                 adc   #13
                 tay
                 lda   [zpRaw],y
                 and   #$00F8
                 clc
                 adc   TmpW
                 cmp   FindY
                 beq   :no
                 bcc   :no
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* ObjCdDaIdx - A = index*2 in the table, returns where its description sits
*=======================================================================
ObjCdDaIdx       clc
                 adc   #28
                 adc   ObjTabLen
                 tay
                 lda   [zpRaw],y
                 rts

*=======================================================================
* BlitRect - send only the rectangle that changed to the screen
*=======================================================================
* Redrawing the whole picture for one door opening would be a waste:
* twenty thousand bytes against a few hundred.
BlitRect         lda   BlkH
                 bne   :c_e
                 rts
:c_e             lda   DstX                 ; does it all fit in the window?
                 cmp   ScrollX
                 bcs   :destra
:tutto           lda   #1                   ; overflows: might as well take it all
                 sta   Redraw
                 rts
:destra          clc
                 adc   BlkW
                 sec
                 sbc   ScrollX
                 cmp   #SCRPIX+1
                 bcs   :tutto

                 lda   DstX
                 lsr   a
                 sta   ColByte              ; column in the buffer
                 lda   DstX
                 sec
                 sbc   ScrollX
                 lsr   a
                 sta   TmpW                 ; column on screen
                 lda   BlkW
                 lsr   a
                 sta   TmpW2                ; how many bytes per row

                 lda   DstY                 ; row * 160
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   RigaScr
                 asl   a
                 asl   a
                 clc
                 adc   RigaScr
                 clc
                 adc   TmpW
                 sta   RigaScr
                 lda   DstY
                 sta   Riga

:riga            lda   Riga
                 cmp   #ROOMROWS
                 bcs   :fine
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   ColByte
                 tay
                 ldx   RigaScr
                 stz   ContaB
:pix             lda   [zpPix],y
                 stal  SHRBASE,x
                 iny
                 iny
                 inx
                 inx
                 inc   ContaB
                 inc   ContaB
                 lda   ContaB
                 cmp   TmpW2
                 bcc   :pix

                 lda   RigaScr
                 clc
                 adc   #SCRW
                 sta   RigaScr
                 inc   Riga
                 lda   Riga
                 sec
                 sbc   DstY
                 cmp   BlkH
                 bcc   :riga
:fine            rts

*=======================================================================
* DrawRoom - blit the whole window that starts at ScrollX
*=======================================================================

*=======================================================================
* The remaining opcodes: consume the arguments and take note
*=======================================================================
* lights(a, b, c): with c zero, a is how the room is lit; with c one, a
* and b are the size of the flashlight cone in strips of eight. Taking
* the first number as the light level always left a dark room lit up like
* day when you carried the flashlight.
hLights          jsr   VOB1
                 sta   LuceA
                 jsr   FetchB
                 sta   LuceB
                 jsr   FetchB
                 bne   :torcia
                 lda   LuceA
                 sta   Vars+VO_LIGHTS
                 bra   :fine
:torcia          stz   TorAOk               ; a new beam: lay it again
                 lda   LuceA
                 asl   a
                 asl   a
                 asl   a
                 sta   TorciaW
                 lsr   a
                 sta   TorMezzaW
                 lda   LuceB
                 asl   a
                 asl   a
                 asl   a
                 sta   TorciaH
                 lsr   a
                 sta   TorMezzaH
:fine            lda   #1
                 sta   Redraw
                 stz   Esito
                 rts

hRandom          jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 inc   a                    ; the game wants zero to max
                 sta   RndN                 ; inclusive
                 jsr   Casuale
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* Casuale - a number from 0 to RndN-1
*=======================================================================
* The seed is stirred with three shifts and three exclusive-ors: the
* shortest round that gives a long sequence on sixteen bits. Then the big
* number is brought into range by multiplying and keeping the high half,
* which does not have the bias a remainder would.
Casuale          lda   RndSeed
                 bne   :c_e
                 lda   #$ACE1               ; the seed cannot be zero
:c_e             sta   RndX
                 ldy   #7                   ; x = x ^ (x << 7)
:s1              asl   a
                 dey
                 bne   :s1
                 eor   RndX
                 sta   RndX
                 ldy   #9                   ; x = x ^ (x >> 9)
:s2              lsr   a
                 dey
                 bne   :s2
                 eor   RndX
                 sta   RndX
                 ldy   #8                   ; x = x ^ (x << 8)
:s3              asl   a
                 dey
                 bne   :s3
                 eor   RndX
                 sta   RndX
                 sta   RndSeed

* (RndX * RndN) divided by 65536
                 stz   AccLo
                 stz   AccHi
                 lda   RndX
                 sta   ShLo
                 stz   ShHi
                 ldy   #16
:mul             lda   RndN
                 beq   :fatto
                 lsr   a
                 sta   RndN
                 bcc   :salta
                 lda   AccLo
                 clc
                 adc   ShLo
                 sta   AccLo
                 lda   AccHi
                 adc   ShHi
                 sta   AccHi
:salta           asl   ShLo
                 rol   ShHi
                 dey
                 bne   :mul
:fatto           lda   AccHi
                 rts

hRes             jsr   VOB1
                 jsr   FetchB
                 stz   Esito
                 rts

hUnoB            jsr   VOB1
                 stz   Esito
                 rts

hDueB            jsr   VOB1
                 jsr   VOB2
                 stz   Esito
                 rts

* setActorElevation ($3D): how far above the floor the actor is drawn.
* Zak's dream parks the alien in the cloud with this, then drops him.
* $7D/$FD take it from a variable. They were read and thrown away: the
* bird at Lima flew off at 10 and never came back down to the feeder.
hSetElev         jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   ActArg
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 stx   ActIdx
                 lda   ActArg
                 and   #$00FF
                 cmp   #$0080               ; a signed byte: 252 is -4 (the
                 bcc   :pos                 ; plane seat sinks Zak into it)
                 ora   #$FF00
:pos             sta   ActElev,x
                 jsr   SegnaAttore
:fine            stz   Esito
                 rts

*=======================================================================
* hWalkActor ($0D) - walkActorToActor: stand next to him
*=======================================================================
* The third byte says how far away to stop; $FF means "the right
* distance", which in the real engine comes from the width of the two
* costumes and for V2 works out at about thirty pixels: four eight-wide
* cells.
hWalkActor       jsr   VOB1
                 sta   ActNo
                 jsr   VOB2
                 sta   TmpW2
                 jsr   FetchB
                 cmp   #$00FF
                 bne   :distok
                 lda   #4
:distok          sta   TmpW

                 lda   TmpW2                ; where the target one is
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fine
                 lda   ActX,x
                 sta   ActArg
                 lda   ActY,x
                 sta   ActArg2

                 lda   ActNo                ; and where the walker is
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fine

                 lda   ActArg               ; stop on the side we come from
                 cmp   ActX,x                ; is reached
                 bcc   :dasinistra
                 sec
                 sbc   TmpW
                 bpl   :xok
                 lda   #0
                 bra   :xok
:dasinistra      lda   ActArg
                 clc
                 adc   TmpW
:xok             sta   ActArg
                 jsr   AvviaCammino
:fine            stz   Esito
                 rts

*=======================================================================
* hVicino ($66) - getClosestObjActor: who is nearest
*=======================================================================
* Walks backwards from VAR_ACTOR_RANGE_MAX to VAR_ACTOR_RANGE_MIN and
* keeps the nearest. Beyond 255 it cannot tell anything apart, like the
* original.
hVicino          jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 sta   DistA
                 lda   #$00FF
                 sta   VicinoChi
                 sta   VicinoQ
                 lda   Vars+VO_ACTMAX
                 sta   VicinoIdx
:lp              lda   VicinoIdx
                 sta   DistB
                 jsr   DistanzaFra
                 cmp   VicinoQ
                 bcs   :avanti
                 sta   VicinoQ
                 lda   VicinoIdx
                 sta   VicinoChi
:avanti          lda   VicinoIdx
                 beq   :basta
                 dec   a
                 sta   VicinoIdx
                 cmp   Vars+VO_ACTMIN
                 bcs   :lp
:basta           lda   VicinoChi
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* hObjName ($54) - setObjectName: the game renames an object
*=======================================================================
* The new name sits in the code right after and holds from here on: it is
* copied into a separate table, which ScriviNomeDi looks at first. If
* there is no room left the new name is lost, but the game carries on.
hObjName         jsr   VOW1
                 sta   NomeNuovo
                 jsr   PostoNome
                 bcs   :senzaposto
                 stx   NomeSlot
                 txa                        ; slot times twenty-four
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 clc
                 adc   TmpW                 ; times twenty-four
                 sta   NameBase2
                 stz   NameLen
:lp              jsr   FetchB
                 beq   :fatto
                 cmp   #$00FE
                 bcc   :normale
                 jsr   FetchB
                 bra   :lp
:normale         cmp   #'@'
                 beq   :lp
                 ldx   NameLen
                 cpx   #23
                 bcs   :lp
                 sta   CopiaByte
                 txa
                 clc
                 adc   NameBase2
                 tax
                 sep   #$20
                 mx    %10
                 lda   CopiaByte
                 sta   NomiBuf,x
                 rep   #$20
                 mx    %00
                 inc   NameLen
                 bra   :lp
:fatto           lda   NameLen
                 clc
                 adc   NameBase2
                 tax
                 sep   #$20
                 mx    %10
                 lda   #0
                 sta   NomiBuf,x
                 rep   #$20
                 mx    %00
                 ldx   NomeSlot
                 txa
                 asl   a
                 tax
                 lda   NomeNuovo
                 sta   NomiObj,x
                 lda   #1
                 sta   InvDirty
                 stz   Esito
                 rts
:senzaposto      jsr   SkipStrZero
                 stz   Esito
                 rts

*=======================================================================
* PostoNome - X = slot for NomeNuovo's name, carry if they are all full
*=======================================================================
* First it checks whether that object already has a replaced name: in
* that case its slot is reused, the way setObjectName does.
PostoNome        ldx   #0
:lp              lda   NomiObj,x
                 cmp   NomeNuovo
                 beq   :preso
                 inx
                 inx
                 cpx   #NNOMI*2
                 bcc   :lp
                 ldx   #0
:vuoto           lda   NomiObj,x
                 beq   :preso
                 inx
                 inx
                 cpx   #NNOMI*2
                 bcc   :vuoto
                 sec
                 rts
:preso           txa
                 lsr   a
                 tax
                 clc
                 rts

*=======================================================================
* NomeSostituito - carry clear if NomeChi has a new name: zpStr points
*                  at it
*=======================================================================
NomeSostituito   ldx   #0
:lp              lda   NomiObj,x
                 beq   :avanti
                 cmp   NomeChi
                 beq   :trovato
:avanti          inx
                 inx
                 cpx   #NNOMI*2
                 bcc   :lp
                 sec
                 rts
:trovato         txa
                 lsr   a                    ; slot times twenty-four
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 clc
                 adc   TmpW
                 clc
                 adc   #NomiBuf
                 sta   zpStr
                 lda   #^NomiBuf
                 sta   zpStr+2
                 clc
                 rts

hObjPrep         jsr   VOW1
                 jsr   FetchB
                 stz   Esito
                 rts

hBoxFlags        jsr   VOB1
                 sta   TmpW
                 jsr   FetchB
                 sta   TmpW2
                 lda   BoxOff
                 beq   :fine
                 lda   TmpW
                 cmp   NumBox
                 bcs   :fine
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   BoxOff
                 inc   a
                 clc
                 adc   #7
                 tay
                 sep   #$20
                 mx    %10
                 lda   TmpW2
                 sta   [zpRaw],y
                 rep   #$20
                 mx    %00
:fine            stz   Esito
                 rts

hResB            jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 lda   #0
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* An object's owner sits in the low four bits of its state byte.
* Fifteen means "it is here in the room", the other numbers are the
* characters carrying it.
*=======================================================================
hGetOwner        jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 sta   ObjNo
                 jsr   GetObjOwner
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

GetObjOwner      lda   ObjNo
                 cmp   #MAXOBJ
                 bcs   :fuori
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 rep   #$20
                 mx    %00
                 and   #$000F
                 rts
:fuori           lda   #0
                 rts

*=======================================================================
* hPickup ($50) - the player character picks an object up
*=======================================================================
* The object's description is copied out of the room, because from now on
* it travels with him: the name and the verb scripts have to stay within
* reach in another room too.
hPickup          jsr   VOW1
                 sta   ObjNo
                 sta   ObjFound
                 sta   NomeChi
                 beq   :fine
                 jsr   GetObjOwner          ; has he got it already?
                 cmp   #$000F
                 bne   :fine
                 jsr   TrovaOggetto         ; is it in this room?
                 bcs   :fine
                 jsr   CopiaInMano
                 bcs   :fine

                 lda   Vars+VO_EGO          ; from now on it is his
                 and   #$000F
                 sta   TmpW
                 lda   ObjNo
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 and   #$F0
                 ora   TmpW
                 sta   ObjFlag,x
                 rep   #$20
                 mx    %00

                 jsr   GetObjState          ; lit and no longer touchable
                 ora   #$000A
                 jsr   PutObjState
                 jsr   AggiornaOggetto      ; and it leaves the room
                 lda   #1
                 sta   InvDirty
:fine            stz   Esito
                 rts

*=======================================================================
* CopiaInMano - copy object ObjCd's obcd into a free slot
*=======================================================================
* The length is in the first word of the obcd itself. Carry set if there
* is no room left or if it is too big.
CopiaInMano      stz   InvIdx
:cerca           ldx   InvIdx
                 lda   InvObj,x
                 beq   :trovato
                 lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :cerca
                 sec
                 rts

:trovato         ldy   ObjCd                ; the length is the first word
                 lda   [zpRaw],y            ; of the description itself
                 sta   CopiaQ
                 beq   :no
                 clc                        ; and it has to fit in what is
                 adc   InvTop               ; left of the arena. Clamping it
                 bcs   :no                  ; instead, as a fixed slot had
                 cmp   #INVARENA+1          ; to, cut the end off the verb
                 bcs   :no                  ; table of anything big - the
                 lda   InvTop               ; radio in Maniac is 292 bytes
                 sta   CopiaDst

                 lda   zpRaw                ; where to copy from
                 clc
                 adc   ObjCd
                 sta   zpNome
                 lda   zpRaw+2
                 adc   #0
                 sta   zpNome+2

                 lda   zpInv                ; and where to: $F0 is free
                 clc                        ; once the game runs
                 adc   CopiaDst
                 sta   $F0
                 lda   zpInv+2
                 sta   $F2
                 ldy   #0
                 sep   #$20
                 mx    %10
:giro            lda   [zpNome],y
                 sta   [$F0],y
                 iny
                 cpy   CopiaQ
                 bcc   :giro
                 rep   #$20
                 mx    %00

                 ldx   InvIdx
                 lda   ObjNo
                 sta   InvObj,x
                 lda   CopiaDst
                 sta   InvPos,x
                 lda   CopiaQ
                 sta   InvLen,x
                 clc
                 adc   InvTop
                 sta   InvTop
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* TogliDiMano - the player no longer carries object A
*=======================================================================
* setOwnerOf(obj, 0) is how a script throws an object away, and the
* reference frees its inventory slot there (clearOwnerOf). Without that
* the slots filled up for good: in Zak the tool kit's four tools were
* bought - the script does pickupObject on each of them - and then never
* appeared, because there was no slot left to copy them into and
* CopiaInMano says no in silence.
* The descriptions are packed one after another, so what sits above the
* hole comes down, and every offset that pointed up there comes down
* with it, including the one a script is running out of.
TogliDiMano      sta   ToltoNo
                 ora   #0                   ; sta leaves the flags alone
                 beq   :fine
                 stz   InvIdx
:cerca           ldx   InvIdx
                 lda   InvObj,x
                 cmp   ToltoNo
                 beq   :preso
                 lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :cerca
:fine            rts                        ; he was not carrying it
:preso           lda   ToltoNo              ; its description is about to
                 jsr   FermaOggetto         ; move: stop its scripts first
                 ldx   InvIdx
                 lda   InvPos,x
                 sta   ToltoPos
                 lda   InvLen,x
                 sta   ToltoLen
                 lda   #0
                 sta   InvObj,x
                 sta   InvPos,x
                 sta   InvLen,x

                 lda   ToltoPos             ; the bytes above come down
                 sta   ToltoDst
                 clc
                 adc   ToltoLen
                 sta   ToltoSrc
:sposta          lda   ToltoSrc
                 cmp   InvTop
                 bcs   :spostato
                 tay
                 sep   #$20
                 mx    %10
                 lda   [zpInv],y
                 ldy   ToltoDst
                 sta   [zpInv],y
                 rep   #$20
                 mx    %00
                 inc   ToltoSrc
                 inc   ToltoDst
                 bra   :sposta
:spostato        lda   InvTop
                 sec
                 sbc   ToltoLen
                 sta   InvTop

                 stz   InvIdx               ; and so do the offsets
:agg             ldx   InvIdx
                 lda   InvObj,x
                 beq   :agg2
                 lda   InvPos,x
                 cmp   ToltoPos
                 bcc   :agg2
                 sec
                 sbc   ToltoLen
                 sta   InvPos,x
:agg2            lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :agg

                 ldx   #0                   ; a script already running out
:slot            lda   SlotWhere,x          ; of a description that moved
                 cmp   #DA_MANO             ; follows it
                 bne   :slot2
                 lda   SlotBaseT,x
                 cmp   ToltoPos
                 bcc   :slot2
                 sec
                 sbc   ToltoLen
                 sta   SlotBaseT,x
:slot2           inx
                 inx
                 cpx   #SLOTS*2             ; every script slot
                 bcc   :slot
                 rts

hSetOwner        jsr   VOW1
                 sta   ObjNo
                 jsr   VOB2
                 and   #$000F
                 sta   TmpW
                 lda   ObjNo
                 cmp   #MAXOBJ
                 bcs   :fine
                 ldx   TmpW                 ; nobody owns it any more: it
                 bne   :tienlo              ; leaves the inventory, the way
                 jsr   TogliDiMano          ; clearOwnerOf does
                 stz   TmpW                 ; (FermaOggetto uses TmpW too)
:tienlo          lda   ObjNo
                 tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 and   #$F0
                 ora   TmpW
                 sta   ObjFlag,x
                 rep   #$20
                 mx    %00
                 lda   #1                   ; the inventory may have
                 sta   InvDirty             ; changed
:fine            stz   Esito
                 rts

hGetDist         jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 sta   DistA
                 jsr   VOW2
                 sta   DistB
                 jsr   DistanzaFra
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* DistanzaFra - how far apart DistA and DistB are, which can be
*               characters or objects
*=======================================================================
* This is getObjActToObjActDist, and it is worth saying exactly what it
* measures, because getting it wrong cost a long hunt.
*
* ScummVM keeps a V2 actor's position in the units the scripts use, and
* only multiplies by eight and by two when it needs pixels: getPos()
* scales, getRealPos() does not. getObjectOrActorXY reads getRealPos, and
* an object's walk point goes through the same door (walk_x >> 3,
* walk_y >> 1). So both sides arrive here in script units.
*
* The distance itself is getDist: MAX(|dx|, |dy|). Chebyshev, not
* Pythagoras - a square, not a circle.
*
* Together they explain the numbers the game uses. Script 36 has Edna
* walk to within 2 of her victim and then declares him caught at "<= 2":
* the same 2, in the same units, so the chase ends the moment she gets
* there. Measuring in pixels instead made that 2 unreachable, the chase
* never ended, and getClosestObjActor - which ignores anything farther
* than 255 - answered "nobody" and stopped Edna's script before she had
* said a word.
*
* Whatever cannot be found is as far away as possible ($FF), so the game
* says "I can't reach it" instead of pretending nothing happened. Two
* characters together in some other room count as touching (distance 0),
* as in the original.
DistanzaFra      lda   DistB
                 jsr   ActIndex
                 bcs   :nonatt
                 lda   ActRoom,x
                 sta   DistRB
                 lda   DistA
                 jsr   ActIndex
                 bcs   :nonatt
                 lda   ActRoom,x
                 beq   :nonatt              ; nowhere: measure as usual
                 cmp   DistRB
                 bne   :nonatt
                 cmp   CurRoom
                 beq   :nonatt              ; here: measure as usual
                 lda   #0                   ; elsewhere, but together
                 rts

:nonatt          lda   DistA
                 jsr   DovE
                 bcc   :aok
                 brl   :lontano
:aok             lda   PosX
                 sta   DistX1
                 lda   PosY
                 sta   DistY1
                 lda   DistB
                 jsr   DovE
                 bcc   :bok
                 brl   :lontano
:bok             anop

* V2 getObjActToObjActDist: if the first is an actor and the second an
* object, snap the object's walk point into a box. walkActorToObject
* already walked to that same point; without the snap, getDist stays
* > 2 (the sign at y=52 vs the sidewalk at 57, the stairs at 20 vs
* box 0 at 36) and script 2 prints "I can't reach it" and RESETS to
* Walk to. Invisible boxes stay out (BoxLockOk=0).
*
* Zak walk (AvviaCamminoQui) keeps the official point when the snap
* moves less than 2: room-2 cushion #119 is at (33,52), snapped to
* (33,53). Using the snap here made getDist=1 while ego stood on the
* walk point, so verb 253 cleared state 8 and the remote stayed buried.
                 lda   DistA
                 jsr   ActIndex
                 bcc   :aeattore
                 brl   :nosnap
:aeattore        lda   ActRoom,x
                 bne   :astaqui
                 brl   :nosnap
:astaqui         lda   DistB
                 jsr   ActIndex
                 bcs   :snap
                 lda   ActRoom,x
                 beq   :snap
                 brl   :nosnap
* The snap is made from DistA's point of view - Actor_v2::adjustXYToBeInBox
* is a method on him, and the hidden-box rule asks whether he is the
* player. But ActIdx belongs to whoever is being moved or drawn at the
* time, and a measurement taken from inside a script must give it back
* untouched: leaving it behind had Edna carrying off kids who were still
* in the first room, and lost the devotee's book at the airport.
:snap            stz   BoxLockOk
                 lda   ActIdx
                 sta   DistIdxVero
                 lda   DistA
                 jsr   ActIndex
                 bcs   :chinonso
                 stx   ActIdx
:chinonso        lda   PosX
                 sta   BoxQx
                 sta   WalkAX               ; official walk point
                 lda   PosY
                 sta   BoxQy
                 sta   WalkAY
                 jsr   AvvicinaPunto
                 lda   DistIdxVero          ; whoever was being moved
                 sta   ActIdx
                 lda   BoxScelta
                 cmp   #$FFFF
                 beq   :nosnap
                 lda   IsZak
                 beq   :applica
                 lda   WalkAX
                 sec
                 sbc   BoxQx
                 bpl   :sdx
                 eor   #$FFFF
                 inc   a
:sdx             sta   WalkAX
                 lda   WalkAY
                 sec
                 sbc   BoxQy
                 bpl   :sdy
                 eor   #$FFFF
                 inc   a
:sdy             cmp   WalkAX
                 bcs   :smag
                 lda   WalkAX
:smag            cmp   #2
                 bcc   :nosnap              ; match walk: keep official
:applica         lda   BoxQx
                 sta   PosX
                 lda   BoxQy
                 sta   PosY
:nosnap          anop

                 lda   DistX1               ; |x1 - x2|
                 sec
                 sbc   PosX
                 bpl   :xok
                 eor   #$FFFF
                 inc   a
:xok             sta   DistQ

                 lda   DistY1               ; |y1 - y2|
                 sec
                 sbc   PosY
                 bpl   :yok
                 eor   #$FFFF
                 inc   a
:yok             cmp   DistQ                ; keep the larger of the two
                 bcs   :tieni
                 lda   DistQ
:tieni           cmp   #$00FF               ; a byte is all the game reads
                 bcc   :piccolo
:lontano         lda   #$00FF
:piccolo         rts

*=======================================================================
* DovE - A = a character or an object. Returns PosX/PosY, carry if
*        where it is cannot be told.
*=======================================================================
* For a character what counts is where he is now; for an object, the
* point you go and stand on to use it (obcd+11 and obcd+12), in the same
* units.
DovE             sta   NomeChi
                 cmp   #NACT
                 bcs   :oggetto
                 jsr   ActIndex
                 bcs   :oggetto
* Slots 14..24 exist in the table but Zak's actors stop at 13.
* The same numbers are objects (kazoo, CashCard, power cord, remote).
* An unused slot has room 0: that number is the object, not a person.
                 lda   ActRoom,x
                 beq   :oggetto
* Somebody in another room has no place here. getObjectOrActorXY answers
* only for an actor who isInCurrentRoom, and whoever asks gets "nowhere"
* - which getObjActToObjActDist turns into the largest distance there is.
* Without the test, the kids waiting outside the mansion had coordinates
* like anybody else, and Edna, measuring from the kitchen, found them
* within her two steps and carried them off to the dungeon one by one.
                 cmp   CurRoom
                 bne   :no
                 lda   ActX,x
                 sta   PosX
                 lda   ActY,x
                 sta   PosY
                 clc
                 rts

:oggetto         jsr   CercaObcd
                 bcs   :no
                 lda   ObjDove
                 beq   :nelluogo
* Something being carried is wherever the one carrying it is, which is
* what getObjectOrActorXY answers for WIO_INVENTORY. Measuring instead to
* the spot it was picked up from is why Zak said "I can't reach it" about
* the remote control in his own pocket unless he walked back to the
* cushion he took it off.
                 lda   NomeChi
                 sta   ObjNo
                 jsr   GetObjOwner
                 jsr   ActIndex
                 bcs   :no
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :no                  ; whoever has it is not here
                 lda   ActX,x
                 sta   PosX
                 lda   ActY,x
                 sta   PosY
                 clc
                 rts
:nelluogo        ldy   #11
                 lda   [zpNome],y
                 and   #$00FF
                 sta   PosX                 ; already in units of eight
                 ldy   #12
                 lda   [zpNome],y
                 and   #$001F
                 asl   a
                 asl   a                    ; times eight pixels, divided by two
                 sta   PosY
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* hPseudo ($CC) - pseudoRoom: other names for a room that does exist
*=======================================================================
* The first byte is the real room; the ones that follow, as long as they
* carry bit 7, are names for it. The game uses them for places that are
* not rooms of their own: the bus parks whoever is riding inside room
* 145, which is really room 8. We used to read the list and throw it
* away, so 145 went to the disk as a file number, was never found, and
* the game sat on "Loading..." for ever with no way out.
hPseudo          jsr   FetchB
                 sta   PseudoVera
:lp              jsr   FetchB
                 beq   :fine
                 cmp   #128
                 bcc   :lp                  ; without bit 7 it is not a name
                 and   #$007F
                 tax
                 lda   PseudoVera
                 sep   #$20
                 mx    %10
                 sta   MappaStanze,x
                 rep   #$20
                 mx    %00
                 bra   :lp
:fine            stz   Esito
                 rts

*=======================================================================
* StanzaFile - A = room number, out: the file that holds it
*=======================================================================
* Zero means there is nothing to read: either the room is zero, or it is
* a name nobody registered.
StanzaFile       cmp   #128
                 bcc   :vera
                 and   #$007F
                 tax
                 sep   #$20
                 mx    %10
                 lda   MappaStanze,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
:vera            rts

*=======================================================================
* hWalkToObj ($36) - send the character to where the object is used
*=======================================================================
* This was the hole that kept people standing still in front of doors:
* the sentence script sends the character to the object first and only
* runs the verb once he has arrived.
hWalkToObj       jsr   VOB1
                 sta   ActNo
                 jsr   VOW2
                 jsr   DovE
                 bcs   :niente
                 lda   PosX
                 sta   ActArg
                 lda   PosY
                 sta   ActArg2
                 jsr   AvviaCammino
:niente          stz   Esito
                 rts

*=======================================================================
* hPutAtObj ($0E) - put the character there at once, without walking
*=======================================================================
hPutAtObj        jsr   VOB1
                 sta   ActNo
                 jsr   VOW2
                 jsr   DovE
                 bcs   :ripiego
                 lda   PosX
                 sta   ActArg
                 lda   PosY
                 bra   :mettilo
:ripiego         lda   #60
                 sta   ActArg2
                 lda   #30
                 sta   ActArg
                 lda   #60
:mettilo         sta   ActArg2
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 lda   ActArg
                 sta   ActX,x
                 lda   ActArg2
                 sta   ActY,x
                 stx   ActIdx
                 stz   ActMoving,x
                 jsr   FermaPose
                 jsr   MostraUno
:fine            stz   Esito
                 rts

*=======================================================================
* hFaceActor ($09) - turn the character towards something or somebody
*=======================================================================
hFaceActor       jsr   VOB1
                 sta   ActNo
                 jsr   VOW2
                 jsr   DovE
                 bcs   :fine
                 lda   ActNo
                 jsr   ActIndex
                 bcs   :fine
                 stx   ActIdx
                 lda   PosX                 ; is it to the right or the left?
                 sec
                 sbc   ActX,x
                 beq   :avanti
                 bpl   :destra
                 lda   #0
                 bra   :gira
:destra          lda   #1
                 bra   :gira
:avanti          lda   #2
:gira            jsr   SetFacing
:fine            stz   Esito
                 rts

*=======================================================================
* hActorFromPos ($15) - who is at that point
*=======================================================================
hActorFromPos    jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 sta   CercaX
                 jsr   VOB2
                 sta   CercaY
                 jsr   ChiQui
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

* Who is at (CercaX,CercaY), counted the way the scripts count. The
* first one found there wins, with the usual sprite width.
ChiQui           stz   ActIdx
:lp              ldx   ActIdx
                 lda   ActCost,x
                 beq   :prossimo
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :prossimo
                 lda   ActVis,x
                 beq   :prossimo
                 lda   CercaX               ; three cells wide
                 sec
                 sbc   ActX,x
                 clc
                 adc   #2
                 bmi   :prossimo
                 cmp   #5
                 bcs   :prossimo
                 lda   CercaY               ; and about twenty rows
                 sec
                 sbc   ActY,x
                 clc
                 adc   #24
                 bmi   :prossimo
                 cmp   #26
                 bcs   :prossimo
                 lda   ActIdx
                 lsr   a
                 rts
:prossimo        lda   ActIdx
                 clc
                 adc   #2
                 sta   ActIdx
                 cmp   #NACT*2
                 bcc   :lp
                 lda   #0
                 rts

*=======================================================================
* The questions about characters that used to go unanswered
*=======================================================================
hGetMoving       jsr   FetchB               ; $56: is he walking?
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :zero
                 lda   ActMoving,x
                 bra   :metti
:zero            lda   #0
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hGetFacing       jsr   FetchB               ; $63: which way he faces
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :zero
                 lda   ActFace,x
                 bra   :metti
:zero            lda   #0
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hGetCostume      jsr   FetchB               ; $71: which costume he wears
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :zero
                 lda   ActCost,x
                 bra   :metti
:zero            lda   #0
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

hGetBox          jsr   FetchB               ; $7B: which box he stands on
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 jsr   ActIndex
                 bcs   :fuori
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :fuori
                 lda   ActBox,x
                 bra   :metti
:fuori           lda   #$00FF
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* hObjPrepOf ($6C) - the preposition the object wants
*=======================================================================
* It sits in the three high bits of the same byte that carries the y of
* the point you stand on: in, with, on, to.
hObjPrepOf       jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOW1
                 sta   NomeChi
                 jsr   CercaObcd
                 bcs   :fuori
                 ldy   #12
                 lda   [zpNome],y
                 and   #$00FF
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 bra   :metti
:fuori           lda   #$00FF
:metti           ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* hWaitSent ($4C) - wait until the sentence under way has finished
*=======================================================================
hWaitSent        lda   SentN
                 bne   :aspetta
                 lda   #SCR_SENT
                 jsr   GiraScript
                 beq   :fatto
:aspetta         dec   PC                   ; come back to it next time
                 lda   #CEDI
                 sta   Esito
                 rts
:fatto           stz   Esito
                 rts

*=======================================================================
* hFindObject - which object is under that point
*=======================================================================
* findObject receives script units and turns them back into pixels, which
* is how object positions are written.
hFindObject      jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 asl   a
                 asl   a
                 asl   a
                 sta   FindX
                 jsr   VOB2
                 asl   a
                 sta   FindY
                 jsr   ObjectAt
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

*=======================================================================
* hVerbOps - the verb panel: the game says where each verb goes and
*            what it is called, and we draw it where it says
*=======================================================================
hVerbOps         jsr   FetchB
                 sta   VerbCmd
                 bne   :prova
                 jsr   VOB1                 ; zero: delete a verb
                 inc   a
                 jsr   VerbSlot
                 lda   #0
                 sta   VerbId,x
                 sta   VerbOn,x
                 inc   VerbsDirty
                 stz   Esito
                 rts

:prova           cmp   #$00FF
                 bne   :nuovo
                 jsr   FetchB               ; $FF: on or off
                 sta   VerbWanted
                 jsr   FetchB
                 sta   TmpW2
                 jsr   TrovaVerbo
                 bcs   :fatto
                 lda   TmpW2
                 sta   VerbOn,x
                 inc   VerbsDirty
:fatto           stz   Esito
                 rts

:nuovo           jsr   FetchB               ; a new verb
                 asl   a
                 asl   a
                 asl   a
                 sta   VerbXT
                 jsr   FetchB
                 asl   a
                 asl   a
                 asl   a
                 sta   VerbYT
                 jsr   VOB1
                 inc   a
                 jsr   VerbSlot
                 stx   VerbIdx
                 jsr   FetchB               ; preposition: not needed here

                 ldx   VerbIdx
                 lda   VerbCmd
                 sta   VerbId,x
                 lda   VerbXT
                 sta   VerbX,x
                 lda   VerbYT
                 sta   VerbY,x
                 lda   #1
                 sta   VerbOn,x
                 jsr   LeggiNome
                 ldx   VerbIdx
                 lda   NameLen
                 asl   a
                 asl   a
                 asl   a
                 sta   VerbW,x
                 inc   VerbsDirty
                 stz   Esito
                 rts

*=======================================================================
* VerbSlot - A = slot, returns X = index into the tables
*=======================================================================
VerbSlot         cmp   #NVERBS
                 bcc   :ok
                 lda   #NVERBS-1
:ok              asl   a
                 tax
                 rts

*=======================================================================
* TrovaVerbo - look for VerbWanted: X = index, carry if not there
*=======================================================================
TrovaVerbo       ldx   #0
:lp              lda   VerbId,x
                 cmp   VerbWanted
                 beq   :trovato
                 inx
                 inx
                 cpx   #NVERBS*2
                 bcc   :lp
                 sec
                 rts
:trovato         clc
                 rts

*=======================================================================
* LeggiNome - the verb name, which sits in the code right after
*=======================================================================
* The names are padded to a fixed length with at signs: those are not
* part of the name.
LeggiNome        stz   NameLen
                 lda   VerbIdx
                 jsr   NomeOffVerbo
                 sta   NameBase             ; slot * VERBNAME
:lp              jsr   FetchB
                 beq   :fine
                 cmp   #$00FE
                 bcc   :normale
                 jsr   FetchB
                 bra   :lp
:normale         cmp   #'@'
                 beq   :lp
                 ldx   NameLen
                 cpx   #VERBNAME-1
                 bcs   :lp
                 pha
                 txa
                 clc
                 adc   NameBase
                 tax
                 pla
                 sep   #$20
                 mx    %10
                 sta   VerbName,x
                 rep   #$20
                 mx    %00
                 inc   NameLen
                 bra   :lp
:fine            lda   NameLen
                 clc
                 adc   NameBase
                 tax
                 sep   #$20
                 mx    %10
                 lda   #0
                 sta   VerbName,x
                 rep   #$20
                 mx    %00
                 jsr   PatchCredVerb
                 rts

* Credits arrive as verb names (script 111), not as print(). Same two
* substitutions as RiscriviCred: IBM → IIGS port, Hayes → dots.
PatchCredVerb    lda   zpStr
                 pha
                 lda   zpStr+2
                 pha
                 lda   NameBase
                 tax
                 clc
                 adc   #VERBNAME
                 sta   TmpW2
:c1              cpx   TmpW2
                 bcs   :no
                 lda   VerbName,x
                 and   #$007F
                 cmp   #'I'
                 bne   :k
                 lda   VerbName+1,x
                 and   #$007F
                 cmp   #'B'
                 bne   :k
                 lda   VerbName+2,x
                 and   #$007F
                 cmp   #'M'
                 beq   :ibm
:k               lda   VerbName,x
                 and   #$007F
                 cmp   #'H'
                 bne   :av
                 lda   VerbName+1,x
                 and   #$007F
                 cmp   #'a'
                 bne   :av
                 lda   VerbName+2,x
                 and   #$007F
                 cmp   #'y'
                 beq   :nomi
:av              lda   VerbName,x           ; "Music and Sound Effects by":
                 and   #$007F               ; the "by" goes, nobody is
                 cmp   #'M'                 ; credited on that line now
                 bne   :av2
                 lda   VerbName+1,x
                 and   #$007F
                 cmp   #'u'
                 bne   :av2
                 lda   VerbName+2,x
                 and   #$007F
                 cmp   #'s'
                 beq   :music
:av2             inx
                 bra   :c1
:no              bra   :esci
:music           lda   #MsgMusic
                 bra   :copia
:ibm             lda   #MsgIIGS
                 bra   :copia
:nomi            lda   IsZak                ; Zak with the Amiga sounds (slot
                 beq   :dos                 ; 127, their bank) says so
                 lda   ZmOn
                 beq   :dos
                 phx
                 phy
                 lda   #127
                 jsr   ZmHas
                 ply
                 plx
                 bcs   :dos
                 lda   #MsgAmiga
                 bra   :copia
:dos             lda   #MsgMusica
:copia           sta   zpStr
                 lda   #^MsgIIGS
                 sta   zpStr+2
                 lda   NameBase
                 tax
                 stz   NameLen
:lp              lda   [zpStr]
                 and   #$00FF
                 beq   :term
                 sep   #$20
                 mx    %10
                 sta   VerbName,x
                 rep   #$20
                 mx    %00
                 inc   zpStr
                 inx
                 inc   NameLen
                 lda   NameLen
                 cmp   #VERBNAME-1
                 bcc   :lp
:term            sep   #$20
                 mx    %10
                 lda   #0
                 sta   VerbName,x
                 rep   #$20
                 mx    %00
                 lda   #40                  ; every line we wrote: centre it
                 sec
                 sbc   NameLen
                 lsr   a
                 asl   a
                 asl   a
                 asl   a
                 ldx   VerbIdx
                 sta   VerbX,x
:esci            pla
                 sta   zpStr+2
                 pla
                 sta   zpStr
                 rts

*=======================================================================
* DrawVerbs - the verb panel where the game put it
*=======================================================================
DrawVerbs        lda   UserIface
                 and   #$0080
                 bne   :mostra
                 rts
:mostra          _HideCursor
                 jsr   DrawVerbsReal
                 _ShowCursor
                 rts

DrawVerbsReal    lda   #VERBTOP*SCRW
                 sta   FillStart
                 lda   #VERBEND*SCRW
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
* from here down it only writes: for callers that have already cleared
DrawVerbiSoli    stz   VerbIdx
:lp              jsr   DrawUnoVerbo
                 lda   VerbIdx
                 clc
                 adc   #2
                 sta   VerbIdx
                 cmp   #NVERBS*2
                 bcc   :lp
                 lda   #15
                 jsr   SetTextColor
                 rts

* Zak credits (script 111): cursorCommand($8400) sets UserIface=$80
* (verbs on, sentence off). Those lines stay up after loadRoom(51/55/49);
* room 58 is only the starfield before Var[60] unblocks them. SEC = do
* not light. Maniac never takes this path.
* Zak in an animal's mind has verbs alone too (Chew, Poop), and those do
* light: there "To Zak", verb 30, is on the panel.
CredNoHover      lda   IsZak
                 beq   :no
                 lda   UserIface
                 and   #$00E0
                 cmp   #$0080
                 bne   :no
                 ldx   #NVERBS*2-2
:cerca           lda   VerbId,x
                 cmp   #30
                 beq   :no
                 dex
                 dex
                 bpl   :cerca
                 sec
                 rts
:no              clc
                 rts

*=======================================================================
* DrawUnoVerbo - one slot (VerbIdx): colour from on/off and VerbHover
*=======================================================================
DrawUnoVerbo     ldx   VerbIdx
                 lda   VerbId,x
                 beq   :fine
                 lda   VerbOn,x
                 beq   :fine
                 cmp   #1
                 beq   :vivo
                 lda   #COLVERBDIM
                 bra   :coloreok
:vivo            jsr   CredNoHover
                 bcs   :riposo
                 lda   VerbIdx
                 inc   a
                 cmp   VerbHover
                 beq   :acceso
:riposo          lda   #COLVERB
                 bra   :coloreok
:acceso          lda   #COLVERBHI
:coloreok        jsr   SetTextColor
                 ldx   VerbIdx
                 lda   VerbX,x
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   TxtX
                 lda   VerbY,x
                 sta   TxtY
                 lda   VerbIdx
                 jsr   NomeOffVerbo
                 clc
                 adc   #VerbName
                 sta   zpStr
                 lda   #^VerbName
                 sta   zpStr+2
                 jsr   DrawStr
:fine            rts

* VerbIdx (slot times two) to the offset of that name in VerbName.
NomeOffVerbo     lsr   a                    ; slot
                 sta   TmpW
                 asl   a
                 asl   a
                 asl   a                    ; times eight
                 sta   NameBase
                 asl   a
                 asl   a                    ; times thirty-two
                 clc
                 adc   NameBase             ; times forty
                 rts

*=======================================================================
* DipingiCambioVerbo - un-light the previous verb, light the new one
*=======================================================================
* DrawChar writes the whole 8x8 cell (empty bits come out black), so the
* old colour is overwritten. No need to black the whole verb band.
DipingiCambioVerbo anop
                 lda   UserIface
                 and   #$0080
                 beq   :salva
                 _HideCursor
                 lda   VerbHoverLast
                 jsr   DisegnaVerboHover
                 lda   VerbHover
                 jsr   DisegnaVerboHover
                 _ShowCursor
:salva           lda   VerbHover
                 sta   VerbHoverLast
                 rts

* A = hover index plus one (zero: nothing). VerbHover is VerbIdx+1
* and VerbIdx is already the slot times two, so do not shift again.
DisegnaVerboHover anop
                 cmp   #0
                 beq   :fine
                 dec   a
                 cmp   #NVERBS*2
                 bcs   :fine
                 sta   VerbIdx
                 jsr   DrawUnoVerbo
:fine            rts

*=======================================================================
* DrawFrase - the line of the sentence being built
*=======================================================================
* Verb, first object, preposition, second object. In the DOS version it
* is purple (EGA's 13) and sits right above the verb panel.
DrawFrase        lda   UserIface
                 and   #$0020
                 bne   :mostra
                 rts
:mostra          _HideCursor
                 lda   #SENTTOP*SCRW
                 sta   FillStart
                 lda   #VERBTOP*SCRW
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 jsr   DrawFraseReal
                 _ShowCursor
                 rts

DrawFraseReal    lda   AudTimer
                 beq   :normale
                 jmp   AudDraw
:normale         lda   SentHot
                 beq   :riposo
                 lda   #COLSENTHI
                 bra   :coloreok
:riposo          lda   #COLSENT
:coloreok        jsr   SetTextColor
                 stz   TxtX
                 lda   #40
                 sta   TxtMax
                 lda   #SENTTOP
                 sta   TxtY

                 lda   Vars+VO_SENTVERB     ; the verb's name
                 beq   :fine
                 sta   VerbWanted
                 jsr   TrovaVerbo
                 bcs   :fine
                 jsr   ScriviNomeVerbo

                 lda   Vars+VO_SENTOBJ1
                 bne   :obj1
                 lda   Vars+VO_SENTPREP     ; still picking the first noun
                 bne   :fine
                 lda   HoverNow
                 beq   :fine
:obj1            jsr   Spazio
                 lda   Vars+VO_SENTOBJ1
                 bne   :n1
                 lda   HoverNow
:n1              jsr   ScriviNomeDi

                 lda   Vars+VO_SENTPREP     ; in, with, on, to
                 beq   :senzaprep
                 cmp   #5
                 bcs   :senzaprep
                 dec   a
                 sta   TmpW
                 asl   a
                 clc
                 adc   TmpW                 ; times three
                 asl   a                    ; times six: PREPLEN
                 clc
                 adc   #Preposiz
                 sta   zpStr
                 lda   #^Preposiz
                 sta   zpStr+2
                 jsr   DrawStrFino

:senzaprep       lda   Vars+VO_SENTOBJ2
                 bne   :obj2
                 lda   Vars+VO_SENTPREP
                 beq   :fine
                 lda   HoverNow
                 beq   :fine
:obj2            jsr   Spazio
                 lda   Vars+VO_SENTOBJ2
                 bne   :n2
                 lda   HoverNow
:n2              jsr   ScriviNomeDi
:fine            lda   #15
                 jmp   SetTextColor

Spazio           inc   TxtX
                 rts

*=======================================================================
* ScriviNomeVerbo - the name of the verb in slot X
*=======================================================================
ScriviNomeVerbo  txa
                 jsr   NomeOffVerbo
                 clc
                 adc   #VerbName
                 sta   zpStr
                 lda   #^VerbName
                 sta   zpStr+2
                 jmp   DrawStrFino

*=======================================================================
* ScriviNomeDi - A = object or actor number: writes its name
*=======================================================================
* Numbers below NACT are characters only if that slot is actually in a
* room. Zak's actors stop at 13; 14..24 are objects (kazoo, CashCard,
* power cord, remote). Treating them as people wrote a blank ActName
* on the sentence: "Use " with nothing after it, which is how the cord
* and the remote looked like they were not there.
ScriviNomeDi     jsr   TrovaNomeDi
                 bcs   :senza
                 jmp   DrawStrFino
:senza           rts

*=======================================================================
* TrovaNomeDi - A = object or actor: leaves its name at zpStr
*=======================================================================
* Carry set if there is no name to be had. Split out of ScriviNomeDi so
* that a message can put the same name in its own text instead of
* straight on the panel.
TrovaNomeDi      sta   NomeChi
                 jsr   NomeSostituito       ; did the game rename it?
                 bcs   :normale
                 clc
                 rts
:normale         lda   NomeChi
                 cmp   #NACT
                 bcs   :oggetto
                 jsr   ActIndex
                 bcs   :oggetto
                 lda   ActRoom,x
                 beq   :oggetto
                 lda   NomeChi
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 asl   a                    ; times sixteen
                 clc
                 adc   #ActName
                 sta   zpStr
                 lda   #^ActName
                 sta   zpStr+2
                 clc
                 rts

:oggetto         jsr   CercaObcd            ; in hand or in the room
                 bcs   :fine
                 lda   NomeOff              ; obcd+14: where the name starts
                 beq   :fine
                 clc
                 adc   zpNome
                 sta   zpStr
                 lda   zpNome+2
                 adc   #0
                 sta   zpStr+2
                 clc
                 rts
:fine            sec
                 rts

*=======================================================================
* CercaObcd - the description of object NomeChi, in hand or in the room
*=======================================================================
* Leaves the obcd's address in zpNome/zpNome+2 and, in NomeOff, the byte
* saying where inside it the name starts.
CercaObcd        stz   ObjDove
                 stz   InvIdx
:lp              ldx   InvIdx
                 lda   InvObj,x
                 beq   :prossimo
                 cmp   NomeChi
                 bne   :prossimo
                 lda   InvPos,x             ; he is carrying it: the place
                 sta   ObjBaseT             ; is the one the arena gave it
                 clc
                 adc   zpInv                ; a block that never crosses a bank
                 sta   zpNome
                 lda   zpInv+2
                 sta   zpNome+2
                 lda   #1
                 sta   ObjDove
                 ldy   #14
                 lda   [zpNome],y
                 and   #$00FF
                 sta   NomeOff
                 clc
                 rts
:prossimo        lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :lp

                 lda   NomeChi              ; otherwise it is in the room
                 sta   ObjFound
                 jsr   TrovaOggetto
                 bcs   :no
                 lda   ObjCd
                 sta   ObjBaseT
                 clc
                 adc   zpRaw
                 sta   zpNome
                 lda   zpRaw+2
                 adc   #0
                 sta   zpNome+2
                 ldy   #14
                 lda   [zpNome],y
                 and   #$00FF
                 sta   NomeOff
                 clc
                 rts
:no              sec
                 rts

*=======================================================================
* DrawInv - the four inventory boxes, and the arrows
*=======================================================================
DrawInv          lda   UserIface
                 and   #$0040
                 bne   :mostra
                 rts
:mostra          _HideCursor
                 lda   #INVTOP*SCRW
                 sta   FillStart
                 lda   #DBGTOP*SCRW
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 jsr   DrawInvReal
                 _ShowCursor
                 rts

* Two rows by two columns, as in the DOS version: on the left from 0 to
* 17 characters, on the right from 22 to 39, and the two arrows between.
* The window may be further down than this list goes: Zak has scrolled to
* the crystal, at the bottom, and now it is the bird who carries things,
* the scroll alone. It was drawn above the window, that is never. The
* window comes back to the last pair, as far as the arrows can take it.
DrawInvReal      jsr   ContaInv
                 dec   a                    ; the last place: how many, less
                 dec   a                    ; four, up to an even number
                 dec   a
                 bpl   :pari
                 lda   #0
:pari            and   #$FFFE
                 cmp   InvOff
                 bcs   :invok
                 sta   InvOff
:invok           stz   InvVisti
                 stz   InvQuanti
                 stz   InvIdx
:lp              ldx   InvIdx
                 lda   InvObj,x
                 beq   :prossimo
                 jsr   MioOggetto           ; does the player really own it?
                 bcs   :prossimo
                 inc   InvQuanti            ; one more that he owns
                 lda   InvQuanti            ; still above the window?
                 cmp   InvOff
                 bcc   :prossimo
                 beq   :prossimo
                 lda   InvVisti
                 cmp   #4
                 bcs   :prossimo            ; the window is already full

                 lda   InvVisti             ; where it is written
                 and   #1
                 beq   :sinistra
                 lda   #40
                 sta   TxtMax
                 lda   #22
                 bra   :xok
:sinistra        lda   #18
                 sta   TxtMax
                 lda   #0
:xok             sta   TxtX
                 lda   InvVisti
                 lsr   a
                 beq   :primariga
                 lda   #INVROW2
                 bra   :yok
:primariga       lda   #INVTOP
:yok             sta   TxtY

                 lda   InvVisti             ; the one under the pointer
                 inc   a                    ; lights up
                 cmp   InvHot
                 bne   :riposo
                 lda   #COLSENTHI
                 bra   :coloreok
:riposo          lda   #COLSENT
:coloreok        jsr   SetTextColor
                 ldx   InvIdx
                 lda   InvObj,x
                 jsr   ScriviNomeDi
                 inc   InvVisti
:prossimo        lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcs   :finiti
                 brl   :lp
:finiti          anop

* the arrows, once it is known how many there really are
                 lda   InvOff
                 beq   :nosu
                 lda   #INVTOP
                 ldx   #0                   ; pointing up
                 jsr   DisegnaFreccia
:nosu            lda   InvOff
                 clc
                 adc   #4
                 cmp   InvQuanti
                 bcs   :nogiu
                 lda   #INVROW2
                 ldx   #1                   ; pointing down
                 jsr   DisegnaFreccia
:nogiu           lda   #15
                 jmp   SetTextColor

*=======================================================================
* DisegnaFreccia - A = the row it starts on, X = 0 up, 1 down
*=======================================================================
* Drawn here rather than written with the font. In the DOS version the
* two arrows are characters 1 to 4 of the game's own font, and this
* interpreter should not depend on what a particular font happens to
* have below the space. Sixteen pixels wide and seven tall, in the strip
* between the two columns of names, which is exactly where the original
* puts them.
FRECCIAX         =     152                  ; pixels from the left
FRECCIAW         =     8                    ; bytes: sixteen pixels

DisegnaFreccia   sta   FrecciaY
                 stx   FrecciaVerso
                 stz   FrecciaR
:riga            lda   FrecciaR             ; how wide this row is: the tip
                 cmp   #7                   ; is one pixel, the base sixteen
                 bcs   :fatta
                 lda   FrecciaVerso
                 beq   :versosu
                 lda   #6
                 sec
                 sbc   FrecciaR
                 bra   :largo
:versosu         lda   FrecciaR
:largo           asl   a                    ; two pixels wider each row
                 inc   a
                 sta   FrecciaN             ; pixels lit on this row
                 lda   #8
                 sec
                 sbc   FrecciaR
                 lda   FrecciaVerso
                 beq   :suok
                 lda   #6
                 sec
                 sbc   FrecciaR
                 bra   :meta
:suok            lda   FrecciaR
:meta            sta   FrecciaM             ; half the width, rounded down

                 lda   FrecciaY             ; where the row starts
                 clc
                 adc   FrecciaR
                 jsr   RigaSchermo
                 sta   FrecciaP
                 lda   #8                   ; the middle of the sixteen
                 sec
                 sbc   FrecciaM
                 clc
                 adc   #FRECCIAX
                 sta   FrecciaX0
                 stz   FrecciaI
:pix             lda   FrecciaI
                 cmp   FrecciaN
                 bcs   :finita
                 lda   FrecciaX0
                 clc
                 adc   FrecciaI
                 jsr   PuntoFreccia
                 inc   FrecciaI
                 bra   :pix
:finita          inc   FrecciaR
                 bra   :riga
:fatta           rts

* One pixel of the arrow: A = the column, FrecciaP = the row's first byte
PuntoFreccia     pha
                 lsr   a
                 clc
                 adc   FrecciaP
                 tax
                 pla
                 and   #1
                 bne   :bassa
                 sep   #$20
                 mx    %10
                 ldal  SHRBASE,x
                 and   #$0F
                 ora   #COLFRECCIA*16
                 bra   :metti
:bassa           sep   #$20
                 mx    %10
                 ldal  SHRBASE,x
                 and   #$F0
                 ora   #COLFRECCIA
:metti           stal  SHRBASE,x
                 rep   #$20
                 mx    %00
                 rts

* RigaSchermo - A = row, returns the offset of its first byte
RigaSchermo      asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 rts

*=======================================================================
* ScorriInv - a click on the arrows moves the window by two
*=======================================================================
* Two at a time, not four, so the pair that was at the bottom comes back
* at the top: that is how the original scrolls, and it keeps a long list
* readable.
ScorriInv        lda   MouseY
                 cmp   #INVROW2
                 bcs   :giu
                 lda   InvOff               ; up
                 beq   :fine
                 sec
                 sbc   #2
                 sta   InvOff
                 bra   :ridisegna
:giu             jsr   ContaInv
                 sta   InvTot
                 lda   InvOff
                 clc
                 adc   #4
                 cmp   InvTot
                 bcs   :fine                ; the last ones are already there
                 lda   InvOff
                 clc
                 adc   #2
                 sta   InvOff
:ridisegna       lda   #1
                 sta   InvDirty
:fine            rts

*=======================================================================
* ContaInv - how many objects the player is carrying
*=======================================================================
ContaInv         stz   InvTot
                 stz   InvIdx
:lp              ldx   InvIdx
                 lda   InvObj,x
                 beq   :prossimo
                 jsr   MioOggetto
                 bcs   :prossimo
                 inc   InvTot
:prossimo        lda   InvIdx
                 clc
                 adc   #2
                 sta   InvIdx
                 cmp   #INVSLOTS*2
                 bcc   :lp
                 lda   InvTot
                 rts

*=======================================================================
* MioOggetto - carry clear if the object in A belongs to the player
*=======================================================================
MioOggetto       sta   ObjNo
                 jsr   GetObjOwner
                 cmp   Vars+VO_EGO
                 beq   :si
                 sec
                 rts
:si              clc
                 rts

*=======================================================================
* VerboSotto - which verb is under the point that was clicked
*=======================================================================
VerboSotto       lda   MouseX
                 sta   PtoX
                 lda   MouseY
                 sta   PtoY
* up to here it prepares the point; from here down it searches

VerboInPunto     stz   VerbIdx
:lp              ldx   VerbIdx
                 lda   VerbId,x
                 beq   :prossimo
                 lda   VerbOn,x
                 cmp   #1                   ; only the lit ones can be
                 bne   :prossimo            ; press: the disabled one is written
                 lda   PtoY                 ; but does not answer
                 sec
                 sbc   VerbY,x
                 bmi   :prossimo
                 cmp   #8
                 bcs   :prossimo
                 lda   PtoX
                 sec
                 sbc   VerbX,x
                 bmi   :prossimo
                 cmp   VerbW,x
                 bcs   :prossimo
                 clc
                 rts
:prossimo        lda   VerbIdx
                 clc
                 adc   #2
                 sta   VerbIdx
                 cmp   #NVERBS*2
                 bcc   :lp
                 sec
                 rts

* GuardaVerbo - the verb under the pointer, so it can be lit
*=======================================================================
* Returns in A the verb's index plus one, and zero if the pointer is not
* touching any: that way the caller compares it with the previous one and
* redraws the panel only when it really changes.
GuardaVerbo      lda   MouA                 ; where it was one pass ago is two
                 sta   MouB                 ; passes ago now (SottoIlPuntatore)
                 lda   MouA+2
                 sta   MouB+2
                 PushPtr PuntoMou
                 _GetMouse
                 lda   PuntoMou
                 sta   MouA
                 lda   PuntoMou+2
                 sta   MouA+2
                 lda   PuntoMou             ; in IIGS points the vertical
                 sta   PtoY                 ; the vertical comes first
                 lda   PuntoMou+2
                 sta   PtoX
                 stz   VerbHover
                 stz   SentHot
                 stz   InvHot

                 lda   PtoY
                 cmp   #SENTTOP
                 bcc   :fatto
                 cmp   #VERBTOP
                 bcs   :nonfrase
                 inc   SentHot              ; on the sentence line
                 bra   :fatto

:nonfrase        cmp   #VERBEND
                 bcs   :noninv
                 jsr   VerboInPunto         ; on the verb panel
                 bcs   :fatto
                 jsr   CredNoHover
                 bcs   :fatto
                 lda   VerbIdx
                 inc   a
                 sta   VerbHover
                 bra   :fatto

:noninv          cmp   #DBGTOP
                 bcs   :fatto
                 lda   PtoY                 ; on the inventory boxes
                 sta   MouseSave
                 lda   MouseY
                 pha
                 lda   MouseX
                 pha
                 lda   PtoY
                 sta   MouseY
                 lda   PtoX
                 sta   MouseX
                 jsr   OggettoSotto
                 php
                 lda   InvQuale
                 sta   InvHotT
                 plp
                 pla
                 sta   MouseX
                 pla
                 sta   MouseY
                 bcs   :fatto
                 lda   InvHotT
                 inc   a
                 sta   InvHot

* A single number for all three areas: that way the main loop notices
* with one comparison when the pointer moves somewhere else.
:fatto           lda   InvHot
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   SentHot
                 asl   a
                 clc
                 adc   VerbHover
                 rts

*=======================================================================
* AggiornaMouseVirt - script 4's findObject reads these every click,
* and What Is polls them every frame. They have to follow the pointer,
* not the last mouse-down.
*=======================================================================
AggiornaMouseVirt lda  PtoX
                 clc
                 adc   ScrollX
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   Vars+VO_MOUSEX
                 lda   PtoY
                 sec
                 sbc   #ROOMTOP
                 bpl   :yok
                 lda   #0
:yok             lsr   a
                 sta   Vars+VO_MOUSEY
                 rts

*=======================================================================
* FraseSottoPuntatore - put the name of the thing under the pointer
* on the sentence line. Script 4 only runs on a click; without a hover
* "Walk to" and "Use" stay empty. SENTOBJ1 is NOT filled for Unlock /
* Give / Fix (and Use-with): those verbs set a preposition, and a
* pre-filled SENTOBJ1 makes Var[34]=1 so script 4 RESETS to Walk to
* instead of waiting for "with key".
*=======================================================================
FraseSottoPuntatore lda UserIface
                 and   #$0020
                 beq   :fine
                 lda   PtoY
                 cmp   #ROOMTOP
                 bcc   :fine
                 cmp   #PANTOP
                 bcs   :fine
                 lda   PtoX
                 cmp   #SCRPIX
                 bcs   :fine
                 clc
                 adc   ScrollX
                 sta   FindX
                 lda   PtoY
                 sec
                 sbc   #ROOMTOP
                 sta   FindY
                 jsr   ObjectAt
                 cmp   HoverNow
                 bne   :nuovo
                 rts
:nuovo           sta   HoverNow
                 lda   Vars+VO_SENTPREP
                 bne   :secondo
                 jsr   FraseNoObj1
                 bcs   :disegna
                 lda   HoverNow
                 cmp   Vars+VO_SENTOBJ1
                 beq   :fine
                 sta   Vars+VO_SENTOBJ1
                 jmp   DrawFrase
:secondo         lda   HoverNow
                 cmp   Vars+VO_SENTOBJ2
                 beq   :fine
                 sta   Vars+VO_SENTOBJ2
                 jmp   DrawFrase
:disegna         jmp   DrawFrase
:fine            rts

* Carry set: do not write SENTOBJ1 (two-object verbs / Use-with).
FraseNoObj1      lda   Vars+VO_SENTVERB
                 cmp   #3                   ; Give ... to
                 beq   :no
                 cmp   #6                   ; Fix ... with
                 beq   :no
                 cmp   #8                   ; Unlock ... with
                 beq   :no
                 cmp   #11                  ; Use: only if the object
                 bne   :si                  ; itself asks for a preposition
                 lda   HoverNow
                 beq   :si
                 sta   NomeChi
                 jsr   CercaObcd
                 bcs   :si
                 ldy   #12
                 lda   [zpNome],y
                 and   #$00FF
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 beq   :si
:no              sec
                 rts
:si              clc
                 rts

*=======================================================================
* SpegniScena - black out the play area
*=======================================================================
* Loading a room on the IIGS takes nearly a second. Without this the last
* frame of the previous one stays on screen the whole time, and it reads
* as a freeze. "Loading..." sits in the black playfield until DrawRoom
* puts the new picture on top of it.
SpegniScena      lda   CurRoom
                 beq   :room0               ; room 0 is a black gap, not a load
                 lda   IsZak
                 beq   :normale
                 lda   CurRoom
                 cmp   #46                  ; title: do not wipe, do not say
                 beq   :niente              ; "Loading..." over the logo
                 cmp   #51                  ; bed / title pan
                 beq   :niente
                 cmp   #55                  ; Lucasfilm copyright
                 beq   :niente
                 cmp   #49                  ; newspaper dream after it
                 beq   :niente
                 cmp   #58
                 beq   :niente
                 bra   :normale
:room0           bra   :nero                ; gap: black, not the last frame
:nero            jsr   MusDuck
                 _HideCursor
                 stz   FillStart
                 lda   #PANOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 _ShowCursor
                 jsr   DrawMsg
                 stz   InCarico
                 rts
:normale         lda   #1
                 sta   InCarico             ; no credit on the black "Loading..."
                 jsr   MusDuck              ; freeze DOC: loading must not loop the last notes
                 _HideCursor
                 stz   FillStart
                 lda   #PANOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 jsr   MostraCarico
                 _ShowCursor
                 jsr   DrawMsg              ; and away with the old sentence,
                 rts                        ; at once: not when loading ends
:niente          jsr   MusDuck
                 stz   InCarico
                 rts

*=======================================================================
* MostraCarico - centred in the play area, on the black just laid down
*=======================================================================
MostraCarico     lda   #15
                 jsr   SetTextColor
                 lda   #ROOMTOP+60          ; middle of the 128-row room
                 sta   TxtY
                 lda   #MsgLoad
                 sta   zpStr
                 lda   #^MsgLoad
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 rts

* snd / sfx / te (LoadOneTool+StartUp) / se (SFXI) / n (plays)
CompilaAudio     lda   SndOn
                 and   #$000F
                 ora   #'0'
                 sep   #$20
                 sta   MsgAudio+4
                 rep   #$20
                 lda   SfxOn
                 and   #$000F
                 ora   #'0'
                 sep   #$20
                 sta   MsgAudio+10
                 rep   #$20
                 lda   SndErr
                 and   #$000F
                 ora   #'0'
                 sep   #$20
                 sta   MsgAudio+15
                 rep   #$20
                 lda   SfxErr
                 and   #$000F
                 ora   #'0'
                 sep   #$20
                 sta   MsgAudio+20
                 rep   #$20
                 lda   SndPlays
                 jsr   DueCifre
                 sep   #$20
                 lda   TmpW
                 sta   MsgAudio+24
                 rep   #$20
                 txa
                 sep   #$20
                 sta   MsgAudio+25
                 rep   #$20
                 rts

DueCifre         ldx   #'0'
:lp              cmp   #10
                 bcc   :u
                 sec
                 sbc   #10
                 inx
                 bra   :lp
:u               ora   #'0'
                 stx   TmpW
                 tax
                 rts

*=======================================================================
* HoldSeLogo - keep Zak's title card (bed / Lucasfilm copyright)
*=======================================================================
* MACHINE_SPEED is 80 so the long dream runs, but that same flag skips
* the delay(180) before leaving room 55. The copyright has just been
* drawn; without a pause here SpegniScena paints "Loading..." over it.
HoldSeLogo       lda   IsZak
                 beq   :no
                 lda   CurRoom
                 cmp   #51                  ; pan onto the title
                 beq   :hold
                 cmp   #55                  ; copyright objects 756-760
                 bne   :no
:hold            PushLong #0
                 _GetTick
                 PullLong Tick
                 lda   Tick
                 sta   TmpW
:lp              PushLong #0
                 _GetTick
                 PullLong Tick
                 lda   Tick
                 sec
                 sbc   TmpW
                 cmp   #240                 ; four seconds
                 bcc   :lp
:no              rts

*=======================================================================
* ChangeRoom - A = room number
*=======================================================================
* UccidiLocali - the scripts that belong to a room die with it
UccidiLocali     ldx   #0
:pulisci         lda   SlotWhere,x
                 beq   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
                 cpx   CurSlot              ; was it the one running?
                 bne   :avanti
                 lda   #1                   ; then it must stop at once
                 sta   SlotUcciso
                 sta   SlotFuori            ; and its slot is anybody's now
                 lda   CutLiv               ; its endCutscene will never run:
                 beq   :avanti              ; without this ESC would never quit again
                 dec   CutLiv
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :pulisci
                 rts

ChangeRoom       pha                        ; new room
                 lda   CurRoom
                 beq   :noex                ; first room: nothing to leave
                 cmp   1,s
                 beq   :noex
                 jsr   HoldSeLogo           ; keep the Lucas card a moment
                 jsr   EseguiUscita         ; EXCD while the old file is still here
                 lda   PlayingId            ; foyer clock must not follow you
                 cmp   #28
                 bne   :noex
                 jsr   StopSfx
:noex            pla
                 sta   CurRoom
                 sta   Vars+VO_ROOM
                 pha
                 jsr   SpegniMsg            ; the old sentence no longer applies
                 jsr   SpegniScena          ; nothing more to do with this room
                 pla
                 ora   #0
                 bne   :c_e
                 jsr   UccidiLocali         ; room 0: no file, but the old room's
                 brl   :vuota               ; scripts must not go on without it
:c_e             anop

* the scripts that were running inside the old room's file have to go:
* that file is about to be replaced
                 ldx   #0
:pulisci         lda   SlotWhere,x
                 beq   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
                 cpx   CurSlot              ; was it the one running?
                 bne   :avanti
                 lda   #1                   ; then it must stop at once
                 sta   SlotUcciso
                 sta   SlotFuori            ; and its slot is anybody's now
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :pulisci

                 lda   CurRoom
                 jsr   StanzaFile           ; 145 is really 8
                 bne   :c_efile
                 brl   :vuota
:c_efile         sta   FileNo
                 jsr   LoadWhole
                 bcc   :caricata
                 brl   :vuota
:caricata        anop

                 jsr   DecodeRoom
                 jsr   MusUnduck            ; Loading... over: bring the score back
                 stz   ScrollX              ; a new room starts from the left

* the camera limits depend on how wide the room is
                 ldx   #0                   ; whoever comes in is reassembled
:novis           stz   ActVis,x
                 inx
                 inx
                 cpx   #NACT*2
                 bcc   :novis
                 jsr   LeggiCaselle
                 jsr   MostraAttori

                 lda   #SCRW2/2
                 sta   Vars+VO_CAMMIN
                 lda   RoomW
                 sec
                 sbc   #SCRW2/2
                 bpl   :largaok
                 lda   #SCRW2/2
:largaok         sta   Vars+VO_CAMMAX
                 lda   #6
                 jsr   NotaCam
                 lda   #CAM_FERMA
                 sta   CamMode
                 stz   CamGo

                 lda   #1
                 sta   Redraw
                 stz   Vars+VO_LIGHTS       ; previous room's lights must not
                                            ; paint this one before ENCD

* and the room's entry script, if there is one. Nested, so lights()
* from startScript(50) has already run when the main loop composes:
* otherwise the library shows one lit frame, then goes dark.
                 ldy   #$1A
                 lda   [zpRaw],y
                 beq   :cinque
                 sta   EnterOff
                 jsr   FreeSlot
                 bcs   :cinque
                 sta   NestSlot
                 asl   a
                 tax
                 lda   #VIVO
                 sta   SlotStat,x
                 lda   #DA_STANZA
                 sta   SlotWhere,x
                 lda   #$7FFF               ; a number nobody looks for
                 sta   SlotNum,x
                 lda   #0
                 sta   SlotBaseT,x
                 sta   SlotDelLo,x
                 sta   SlotDelHi,x
                 lda   EnterOff
                 sta   SlotPC,x
                 jsr   GiraSubito
* Then script 5, here and now, at every change of room and not only when
* the player walks through a door: startScene does. It puts the characters
* back in the pose the game remembers (script 150), which assembling them
* again has just lost: Zak lying in Kathmandu after the secret room.
:cinque          lda   #SCR_ENTRA
                 jsr   StartScript
                 bcs   :fine
                 lda   SlotIdx
                 sta   NestSlot
                 jsr   GiraSubito
:fine            stz   InCarico
                 rts
:vuota           jsr   MusUnduck
                 stz   RoomW
                 stz   RoomH
                 stz   DaComporre
                 lda   #1
                 sta   Redraw
                 stz   InCarico
                 rts

* V2 room header: EXCD at $18, ENCD at $1A. The exit must run now, nested,
* so stopScript(18) can kill the foyer clock before the kitchen is loaded.
EseguiUscita     ldy   #$18
                 lda   [zpRaw],y
                 beq   :no
                 sta   EnterOff
                 jsr   FreeSlot
                 bcs   :no
                 sta   NestSlot
                 asl   a
                 tax
                 lda   #VIVO
                 sta   SlotStat,x
                 lda   #DA_STANZA
                 sta   SlotWhere,x
                 lda   #$7FFE
                 sta   SlotNum,x
                 lda   #0
                 sta   SlotBaseT,x
                 sta   SlotDelLo,x
                 sta   SlotDelHi,x
                 lda   EnterOff
                 sta   SlotPC,x
                 jsr   GiraSubito
:no              rts

*=======================================================================
* DecodeRoom - the background, the clean copy, and the lit objects on top
*=======================================================================
* Where this room's pictures stop and its descriptions begin depends on
* the room and on nothing else, so it is worked out here, once. It used
* to be worked out inside LeggiObj, which RidisegnaRett calls for every
* object in the room, and ConfineImmagini scans every object in turn:
* redrawing one rectangle was quadratic in the number of objects, and in
* the aliens' room that scan was most of the frame.
DecodeRoom       lda   #1                   ; nobody drawn on it yet, and
                 sta   PixPulito            ; zpObj is the old room's
                 stz   ObjValido
                 jsr   ConfineImmagini
                 ldy   #4
                 lda   [zpRaw],y
                 sta   RoomW
                 ldy   #6
                 lda   [zpRaw],y
                 sta   RoomH
                 lda   RoomW
                 lsr   a
                 sta   Pitch

                 lda   RoomW                ; how far it will scroll
                 sec
                 sbc   #SCRPIX
                 bcs   :pos
                 lda   #0
:pos             and   #$FFF8
                 sta   MaxScroll

                 lda   RoomW                ; one bit per pixel: eight pixels
                 lsr   a                    ; in one byte
                 lsr   a
                 lsr   a
                 sta   MaskPitch

* the row -> first byte table, so the decoder never multiplies
                 ldx   #0
                 lda   #0
:righe           sta   RowOff,x
                 clc
                 adc   Pitch
                 inx
                 inx
                 cpx   #ROOMROWS*2
                 bcc   :righe

                 ldx   #0                   ; and the same for the mask
                 lda   #0
:mrighe          sta   MaskRow,x
                 clc
                 adc   MaskPitch
                 inx
                 inx
                 cpx   #ROOMROWS*2
                 bcc   :mrighe

                 ldy   #$0A
                 lda   [zpRaw],y
                 sta   SrcOff
                 stz   DstX
                 stz   DstY
                 lda   RoomW
                 sta   BlkW
                 lda   RoomH
                 sta   BlkH
                 stz   SkipCloud8           ; cloud grey must be painted
                 jsr   DecodeRLE
                 lda   SrcIdx               ; the room's mask begins here,
                 sta   MaskSrc              ; right after its pixels
                 jsr   DecodeMaschera

* a copy of the background alone: it is what makes an object disappear
* without decompressing the whole room again
                 jsr   AltezzaByte
                 sta   CopyLen
                 jsr   CopiaPixBg

                 jsr   GeoFill
                 lda   #1                   ; what goes on top of it is put
                 sta   DaComporre           ; together separately
                 lda   #$FFFF
                 sta   BuioStato            ; and the lights are not known yet
                 rts

* GeoFill - where every picture of the room lies, worked out once. A walking
* actor makes RidisegnaRett look at every object of the room for every
* rectangle of every frame; with this table the ones that are far away cost
* a compare instead of a lookup, a state read and a header decode.
* GeoW = 0: no picture, never touches anything.
* GeoSet1 - the object at ObjIdx has moved: its entry again
GeoSet1          lda   GeoOn
                 beq   :r
                 lda   ObjIdx
                 cmp   #GEOMAX*2
                 bcs   :r
                 jsr   LeggiObj
                 ldx   ObjIdx
                 bcc   GeoPut
                 stz   GeoW,x
:r               rts
GeoPut           lda   DstX
                 sta   GeoX,x
                 lda   DstY
                 sta   GeoY,x
                 lda   BlkH
                 sta   GeoH,x
                 lda   BlkW
                 sta   GeoW,x
                 rts

GeoFill          stz   GeoOn
                 stz   GeoFull
                 ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   AggNum
                 asl   a
                 sta   AggLen
                 ldx   #0
:z               stz   GeoW,x
                 inx
                 inx
                 cpx   #GEOMAX*2
                 bcc   :z
                 lda   RoomH
                 beq   :fine
                 lda   AggNum
                 beq   :fine
                 dec   a
                 asl   a
                 sta   AggIdx
:lp              lda   AggIdx
                 cmp   #GEOMAX*2
                 bcs   :next                ; beyond the table: looked up the slow way
                 sta   ObjIdx
                 clc
                 adc   AggLen
                 adc   #28
                 tay
                 lda   [zpRaw],y
                 sta   ObjCd
                 ldx   AggIdx
                 lda   #$FFFF
                 sta   GeoId,x
                 lda   ObjCd
                 beq   :next
                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 ldx   AggIdx
                 sta   GeoId,x
                 jsr   LeggiObj
                 bcs   :next
                 ldx   AggIdx
                 jsr   GeoPut
:next            lda   AggIdx
                 sec
                 sbc   #2
                 sta   AggIdx
                 bpl   :lp
                 lda   #1
                 sta   GeoOn
                 lda   AggNum
                 cmp   #GEOMAX+1
                 bcs   :nof
                 sta   GeoN
                 sta   GeoFull
:nof             rts
:fine            stz   GeoOn
                 rts

*=======================================================================
* RifaiMaschera - the room's own mask, as it came off disk
*=======================================================================
* The base every compose starts from: the objects that are lit then write
* theirs over it, so one that has gone out stops hiding anybody. Only the
* mask is read again, not the picture, so this costs a few hundred bytes
* of decoding and not a whole room.
RifaiMaschera    lda   RoomH
                 bne   :c_e
                 rts
* The plane only has to be decoded once per room: after that the clean
* copy in zpMask0 is the same bytes, and a block move is far cheaper than
* running the whole run-length stream again. In the alien room, where the
* screens animate every frame, that decode alone was a third of the time.
:c_e             lda   CurRoom
                 cmp   Masc0Room
                 bne   :decodi
                 jsr   CopiaMasc0
                 rts
:decodi          ldy   #$0A                 ; room picture, not the last object
                 lda   [zpRaw],y
                 clc
                 adc   zpRaw
                 sta   zpSrc
                 lda   zpRaw+2
                 adc   #0
                 sta   zpSrc+2
                 lda   MaskSrc
                 sta   SrcIdx
                 stz   DstX
                 stz   DstY
                 lda   RoomW
                 sta   BlkW
                 lda   RoomH
                 sta   BlkH
                 jsr   DecodeMaschera
                 jsr   SalvaMasc0
                 lda   CurRoom
                 sta   Masc0Room
                 rts

*=======================================================================
* BaseMascRett - the clean mask back inside AggX..AggR / AggY..AggB
*=======================================================================
* What an object state change really needs. The whole plane used to be
* decoded again (through DaComporre) only because one object's square
* had gone stale; this puts back that square from the clean copy, and
* RidisegnaRett then stamps the masks of the lit objects that touch it.
* Whole bytes: the two edges are rounded out to the eight-pixel column.
BaseMascRett     lda   RoomH
                 bne   :c_e
                 rts
:c_e             lda   AggX
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   MascC1
                 lda   AggR
                 clc
                 adc   #7
                 lsr   a
                 lsr   a
                 lsr   a
                 cmp   MaskPitch
                 bcc   :c2ok
                 lda   MaskPitch
:c2ok            cmp   MascC1
                 beq   :vuoto
                 bcs   :largo
:vuoto           rts
:largo           sec
                 sbc   MascC1
                 sta   MascNb               ; bytes on each row
                 lda   AggY
                 sta   MascY
:riga            lda   MascY
                 cmp   AggB
                 bcc   :nonfinito
                 rts
:nonfinito       cmp   RoomH
                 bcc   :fai
                 rts
:fai             asl   a
                 tax
                 lda   MaskRow,x
                 clc
                 adc   MascC1
                 tay
                 ldx   MascNb
                 sep   #$20
                 mx    %10
:byte            lda   [zpMask0],y
                 sta   [zpMask],y
                 iny
                 dex
                 bne   :byte
                 rep   #$20
                 mx    %00
                 inc   MascY
                 bra   :riga

*=======================================================================
* SalvaMasc0 / CopiaMasc0 - the clean plane there and back
*=======================================================================
MascLunghezza    lda   RoomH                ; bytes in the whole plane, from
                 beq   :zero                ; the row table already built
                 dec   a
                 asl   a
                 tax
                 lda   MaskRow,x
                 clc
                 adc   MaskPitch
                 rts
:zero            lda   #0
                 rts

SalvaMasc0       jsr   MascLunghezza
                 beq   :fine
                 sta   MascLen
                 lda   zpMask
                 sta   MvnPtrS
                 lda   zpMask+2
                 sta   MvnSrcB
                 lda   zpMask0
                 sta   MvnPtrD
                 lda   zpMask0+2
                 sta   MvnDstB
                 bra   MascCopia
:fine            rts

CopiaMasc0       jsr   MascLunghezza
                 beq   :fine
                 sta   MascLen
                 lda   zpMask0
                 sta   MvnPtrS
                 lda   zpMask0+2
                 sta   MvnSrcB
                 lda   zpMask
                 sta   MvnPtrD
                 lda   zpMask+2
                 sta   MvnDstB
                 bra   MascCopia
:fine            rts

* MVN cannot cross a bank: when it would, fall back to the word loop.
MascCopia        lda   MascLen
                 dec   a
                 sta   MvnC
                 stz   MvnS
                 jsr   MvnZp
                 bcc   :fine
                 lda   MvnPtrS              ; MVN would cross a bank: go the
                 sta   zpSrc                ; slow way through long pointers
                 lda   MvnSrcB
                 sta   zpSrc+2
                 lda   MvnPtrD
                 sta   zpPix2
                 lda   MvnDstB
                 sta   zpPix2+2
                 ldy   #0
:lp              lda   [zpSrc],y
                 sta   [zpPix2],y
                 iny
                 iny
                 cpy   MascLen
                 bcc   :lp
:fine            rts

*=======================================================================
* ComponiStanza - what goes on top of the decoded background
*=======================================================================
* Kept apart from the decoding because it has to happen after the room's
* entry script has run: that script is where the lights are set, and a
* dark room composed before it ran showed one frame of lit room, and its
* characters in their own colours, before turning black. So ChangeRoom
* only decodes, and the main loop composes once the scripts have had
* their say.
*
* With no light and no flashlight the game does not draw the room: it
* stays black and only the characters go on top. Blacking the room held
* in memory, rather than the screen after drawing it, is what lets the
* characters land on top by themselves and keeps the piecewise blit
* working.
ComponiStanza    stz   DaComporre
                 jsr   RifaiMaschera
                 lda   Vars+VO_LIGHTS
                 and   #6
                 sta   BuioStato
                 bne   :c_eluce
                 jsr   AltezzaByte
                 sta   CopyLen
                 jsr   ZeroRoomBuf
                 bra   :attori
* zpBg is the room with no objects and no characters. Painting the
* objects onto whatever is already in zpPix (the last composed frame)
* kept every costume stamp from the previous pass: setState08 of the
* bakery window rebuilt the masks that way and the street filled with
* leftover baker and Zak. Copy the clean room back first.
:c_eluce         lda   IsZak
                 beq   :ogg                 ; MM: objects onto the decoded room
                 jsr   AltezzaByte
                 sta   CopyLen
                 jsr   CopiaBgPix
:ogg             jsr   DrawObjects
:attori          jsr   ObjFoto
                 jsr   TorciaModo           ; with the flashlight: black outside
                 lda   TorOn                ; the beam before the characters
                 beq   :disegna
                 jsr   TorciaCalc
                 stz   DstX
                 stz   DstY
                 lda   RoomW
                 sta   BlkW
                 lda   RoomH
                 sta   BlkH
                 jsr   ScuroFuori
                 lda   TorX1
                 clc
                 adc   ScrollX
                 sta   TorAX
                 lda   TorY1
                 sec
                 sbc   #ROOMTOP
                 sta   TorAY
                 lda   #1
                 sta   TorAOk
:disegna         jsr   DrawActors
                 rts

*=======================================================================
* DecodeMaschera - the plane saying which background pixels sit in
*                  front of the characters
*=======================================================================
* In V2 it comes right after the pixels, in the same stream, and
* DecodeRLE has already left SrcIdx where it starts. It is one bit per
* pixel, one byte for every eight pixels of a row, and it is read in
* columns of bytes: the whole first strip from top to bottom, then the
* second, and so on.
*
* The format: a count byte. If bit 7 is set, the low seven say how many
* times to repeat the byte that follows; otherwise it says how many
* different bytes come next.
DecodeMaschera   lda   DstX                 ; the strip we start from
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   MskX
                 lda   BlkW
                 lsr   a
                 lsr   a
                 lsr   a
                 clc
                 adc   MskX
                 sta   MskEnd
                 stz   MskRun

:striscia        lda   DstY
                 asl   a
                 tax
                 lda   MaskRow,x
                 clc
                 adc   MskX
                 sta   MskOff
                 stz   MskY

* Repeat runs fill the rest of this strip in one go. MskData is loaded
* every store: adding MaskPitch is 16-bit and would otherwise leave A
* holding the offset, which is how the last burst painted noise.
:riga            lda   MskY
                 cmp   BlkH
                 bcc   :work
                 brl   :nexts
:work            lda   MskRun
                 bne   :have
                 jsr   MskApri
:have            lda   MskRep
                 beq   :uno
                 lda   BlkH
                 sec
                 sbc   MskY
                 bne   :c_burst
                 brl   :nexts
:c_burst         cmp   MskRun
                 bcc   :n
                 lda   MskRun
:n               sta   CelVis
                 tax
                 lda   MskRun
                 sec
                 sbc   CelVis
                 sta   MskRun
                 ldy   MskOff
:burst           sep   #$20
                 mx    %10
                 lda   MskData
                 sta   [zpMask],y
                 rep   #$20
                 mx    %00
                 tya
                 clc
                 adc   MaskPitch
                 tay
                 dex
                 bne   :burst
                 sty   MskOff
                 lda   MskY
                 clc
                 adc   CelVis
                 sta   MskY
                 brl   :riga

:uno             ldy   SrcIdx
                 lda   [zpSrc],y
                 and   #$00FF
                 inc   SrcIdx
                 sta   MskData
                 dec   MskRun
                 sep   #$20
                 mx    %10
                 ldy   MskOff
                 lda   MskData
                 sta   [zpMask],y
                 rep   #$20
                 mx    %00
                 lda   MskOff
                 clc
                 adc   MaskPitch
                 sta   MskOff
                 inc   MskY
                 brl   :riga

:nexts           inc   MskX
                 lda   MskX
                 cmp   MskEnd
                 bcs   :mskfine
                 brl   :striscia
:mskfine         rts

* Open the next mask run without storing. Repeat runs keep one data byte;
* literal runs read a fresh byte each time they are consumed.
MskApri          ldy   SrcIdx
                 lda   [zpSrc],y
                 and   #$00FF
                 inc   SrcIdx
                 sta   TmpW
                 and   #$0080
                 beq   :diversi
                 lda   TmpW
                 and   #$007F
                 jsr   MskQuanti
                 sta   MskRun
                 lda   #1
                 sta   MskRep
                 ldy   SrcIdx
                 lda   [zpSrc],y
                 and   #$00FF
                 inc   SrcIdx
                 sta   MskData
                 rts
:diversi         lda   TmpW
                 jsr   MskQuanti
                 sta   MskRun
                 stz   MskRep
                 rts

* A count of zero means two hundred and fifty-six, as in the original
* engine's do-while, where the first decrement takes it to 255.
MskQuanti        cmp   #0
                 bne   :ok
                 lda   #256
:ok              rts

* The bit belonging to each of the eight pixels of a mask byte: the
* leftmost is the high one. They are words so that one asl is enough to
* index them.
BitMasc          dw    $0080,$0040,$0020,$0010
                 dw    $0008,$0004,$0002,$0001

*=======================================================================
* MascheraCasella - A = box number, returns its mask byte in A
*                   (zero: nothing covers the character)
*=======================================================================
MascheraCasella  pha
                 lda   NumBox
                 beq   :nessuna
                 pla
                 cmp   NumBox
                 bcs   :fuori
                 asl   a
                 asl   a
                 asl   a
                 clc
                 adc   BoxOff
                 inc   a
                 clc
                 adc   #6
                 tay
                 lda   [zpRaw],y
                 and   #$00FF
                 rts
:nessuna         pla
:fuori           lda   #0
                 rts

*=======================================================================
* AltezzaByte - how many bytes the whole room takes
*=======================================================================
AltezzaByte      lda   RoomH
                 beq   :zero
                 dec   a
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   Pitch
                 rts
:zero            lda   #0
                 rts

*=======================================================================
* ZeroRoomBuf - black zpPix only. zpBg keeps the decoded room so turning
* the light on can copy it back instead of decompressing again.
*=======================================================================
ZeroRoomBuf      lda   CopyLen
                 beq   :fine
                 cmp   #4
                 bcc   :lento
                 lda   zpPix
                 tax
                 clc
                 adc   CopyLen
                 bcs   :lento
                 ldy   #0
                 lda   #0
                 sta   [zpPix],y
                 lda   CopyLen
                 sec
                 sbc   #3
                 sta   MvnC
                 lda   zpPix
                 tax
                 clc
                 adc   #2
                 tay
                 sep   #$20
                 mx    %10
                 lda   zpPix+2
                 sta   :mv1+1
                 sta   :mv1+2
                 rep   #$30
                 mx    %00
                 lda   MvnC
:mv1             mvn   $00,$00
                 phk
                 plb
                 rts
:lento           ldy   #0
                 lda   #0
:lp              sta   [zpPix],y
                 iny
                 iny
                 cpy   CopyLen
                 bcc   :lp
:fine            rts

*=======================================================================
* CopiaPixBg - snapshot zpPix onto zpBg (MVN, word loop if it wraps)
*=======================================================================
CopiaPixBg       lda   CopyLen
                 beq   :fine
                 dec   a
                 sta   MvnC
                 stz   MvnS
                 lda   zpPix
                 sta   MvnPtrS
                 lda   zpBg
                 sta   MvnPtrD
                 lda   zpPix+2
                 sta   MvnSrcB
                 lda   zpBg+2
                 sta   MvnDstB
                 jsr   MvnZp
                 bcc   :fine
                 ldy   #0
:lp              lda   [zpPix],y
                 sta   [zpBg],y
                 iny
                 iny
                 cpy   CopyLen
                 bcc   :lp
:fine            rts

* CopiaBgPix - put the clean background back into zpPix (lights on)
CopiaBgPix       lda   CopyLen
                 beq   :fine
                 dec   a
                 sta   MvnC
                 stz   MvnS
                 lda   zpBg
                 sta   MvnPtrS
                 lda   zpPix
                 sta   MvnPtrD
                 lda   zpBg+2
                 sta   MvnSrcB
                 lda   zpPix+2
                 sta   MvnDstB
                 jsr   MvnZp
                 bcc   :fine
                 ldy   #0
:lp              lda   [zpBg],y
                 sta   [zpPix],y
                 iny
                 iny
                 cpy   CopyLen
                 bcc   :lp
:fine            rts

*=======================================================================
* ConfineImmagini - where a room's pictures stop and its descriptions
*                   begin: the lowest entry of the second table
*=======================================================================
ConfineImmagini  ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 asl   a
                 sta   ConfN
                 lda   #$FFFF
                 sta   ObjConfine
                 lda   ConfN
                 beq   :fine
                 stz   ConfI
:lp              lda   #28
                 clc
                 adc   ConfN
                 adc   ConfI
                 tay
                 lda   [zpRaw],y
                 beq   :prossimo
                 cmp   ObjConfine
                 bcs   :prossimo
                 sta   ObjConfine
:prossimo        lda   ConfI
                 clc
                 adc   #2
                 sta   ConfI
                 cmp   ConfN
                 bcc   :lp
:fine            rts

*=======================================================================
* DrawObjects - the lit objects, from the last to the first
*=======================================================================
* The game draws them in this order on purpose: the first in the list
* ends up on top of all the others.
DrawObjects      ldy   #20
                 lda   [zpRaw],y
                 and   #$00FF
                 sta   NumRoomObj
                 bne   :cisono
                 rts
:cisono          asl   a
                 sta   ObjTabLen

                 lda   NumRoomObj
                 dec   a
                 asl   a
                 sta   ObjIdx               ; start from the last one
:lp              lda   #28
                 clc
                 adc   ObjTabLen
                 adc   ObjIdx
                 tay
                 lda   [zpRaw],y
                 sta   ObjCd
                 beq   :prossimo

                 clc
                 adc   #4
                 tay
                 lda   [zpRaw],y
                 sta   ObjNo
                 jsr   GetObjState
                 and   #8                   ; off: not drawn
                 beq   :prossimo
* No check on the owner: an object that has been picked up disappears
* because the game lights its own picture, which is a patch of background
* made to cover it (the key under the doormat is drawn inside the rolled
* doormat, and the picture of the "key" object is the piece of floor
* without the key). Skipping it left the key there for ever.
                 lda   ObjTabLen
                 sta   PadreLen
                 jsr   PadreOk
                 bcs   :prossimo

                 jsr   LeggiObj
                 bcs   :prossimo
                 lda   ObjImgOff
                 sta   SrcOff
                 jsr   PrepSkipCloud8
                 jsr   DecodeRLE
                 stz   SkipCloud8
* An object carries a mask of its own, right after its picture, and it
* has to go into the plane over the room's. The bowl of wax fruit is
* where it showed: the bowl is painted into the room's background and is
* in the room's mask, so the table hides the character's legs and the
* bowl hides whatever is behind it. Picking it up lights the object,
* whose picture is that piece of table without the bowl - and whose mask
* is the table without the bowl too. Skipping it left the room's mask
* untouched, so an invisible bowl went on eating a piece of anyone who
* stood there, and coming back into the room did not help: the shape is
* in the room's own data.
                 jsr   DecodeMaschera

:prossimo        lda   ObjIdx
                 sec
                 sbc   #2
                 sta   ObjIdx
                 bmi   :fine
                 brl   :lp
:fine            rts

* PrepSkipCloud8 - Zak room 49 objects only: colour 8 = transparent.
* Room background decode must leave SkipCloud8 clear (the cloud IS 8).
PrepSkipCloud8   stz   SkipCloud8
                 lda   IsZak
                 beq   :no
                 lda   CurRoom
                 cmp   #49
                 bne   :no
                 lda   #1
                 sta   SkipCloud8
:no              rts

*=======================================================================
* DecodeRLE - V2's column-wise compression
*=======================================================================
* One byte at a time, going down a column:
*   bit 7 set     run length in bits 0..6, and the colour is NOT updated
*                 in the column table (this is the dithering: those
*                 pixels take back the colour the previous column had on
*                 that same row)
*   bit 7 clear   run length in bits 4..7; if that comes out zero it is
*                 in the next byte. The colour is always in bits 0..3.
*
* Columns go in pairs: the even one writes the high nibble, the odd one
* sets the low one. To avoid shifting bits on every pixel we keep two
* tables, one with the colour as it is and one already shifted.
*
* In: SrcOff, DstX (even), DstY, BlkW, BlkH.
* SkipCloud8 (set by the object drawers, not here): Zak room 49 object
* colour 8 is cloud grey; writing it over object 700 erased the arm.
* Must NOT be set while decoding the room background itself.
DecodeRLE        lda   zpRaw
                 clc
                 adc   SrcOff
                 sta   zpSrc
                 lda   zpRaw+2
                 adc   #0
                 sta   zpSrc+2
                 lda   zpSrc
                 sta   SrcBase
                 stz   SrcIdx

                 stz   RunLen
                 stz   ColHi
                 stz   ColLo
                 stz   Dither
                 stz   ColX

* Clipped to a piece that holds the whole of it, an object draws just as
* unclipped: the fast loops. The fire in Zak's cave is redone every frame
* inside its own square, and took the pixel-by-pixel way each time.
                 lda   ClipOn
                 sta   ClipQui
                 beq   :clipok
                 lda   NoFast
                 bne   :clipok
                 lda   DstX
                 cmp   ClipX1
                 bcc   :clipok
                 clc
                 adc   BlkW
                 cmp   ClipX2
                 beq   :cx
                 bcs   :clipok
:cx              lda   DstY
                 cmp   ClipY1
                 bcc   :clipok
                 clc
                 adc   BlkH
                 cmp   ClipY2
                 beq   :cy
                 bcs   :clipok
:cy              stz   ClipQui              ; all inside: as if not clipped
:clipok

                 lda   BlkH
                 beq   :colonna
                 asl   a                    ; the tables are a word apart,
                 sta   RigaXF               ; so one index serves for them
                 ldx   #0                   ; and for RowOff
                 sep   #$20
                 mx    %10
                 lda   #0
:pulisci         sta   DitLo,x
                 sta   DitHi,x
                 inx
                 cpx   RigaXF
                 bcc   :pulisci
                 rep   #$20
                 mx    %00

:colonna         lda   ColX
                 clc
                 adc   DstX
                 lsr   a                    ; two pixels per byte
                 sta   ColByte
                 lda   DstY
                 asl   a
                 tax
                 lda   RowOff,x
                 clc
                 adc   ColByte
                 sta   PixOff
                 stz   Riga

* The fast loops below take the row's offset straight out of RowOff,
* which counts from row zero, so the column's own first byte and the
* block's top row are folded into a pointer once, here.
                 lda   zpPix
                 clc
                 adc   PixOff
                 sta   zpPix2
                 lda   zpPix+2
                 adc   #0
                 sta   zpPix2+2
                 stz   RigaX

                 lda   ColX
                 and   #1
                 sta   Dispari

* Whether a column falls outside the piece being redone depends on the
* column, not on the pixel: decided here, once, instead of twice per
* pixel down the whole object. Redrawing the background under a walking
* character clips every object it touches, and most of their columns are
* outside - that test was the larger half of the decode.
                 stz   ColFuori
                 lda   ClipOn
                 beq   :dentrox
                 lda   ColX
                 clc
                 adc   DstX
                 cmp   ClipX1
                 bcc   :fuorix
                 cmp   ClipX2
                 bcc   :dentrox
:fuorix          lda   #1
                 sta   ColFuori
:dentrox         anop

* Clipping and the Zak cloud both need a decision per pixel, and both
* happen on small pieces: they go the slow way. Everything else - the
* rooms, the costumes, every object drawn whole - takes the loops below.
                 lda   ClipQui
                 ora   SkipCloud8
                 beq   :veloce
                 brl   :pixel

* One stretch at a time: as many rows as the run has left, or as many as
* the column has left. Whether the run carries its own colour and whether
* the column is an odd one do not change inside a stretch, so they are
* decided here instead of once per pixel. Inside a loop the accumulator
* stays eight bits, the row index serves for both the dithering tables
* and RowOff, and nothing is added or tested.
:veloce          lda   RigaX
                 cmp   RigaXF
                 bcc   :ancora
                 brl   :finecol
:ancora          lda   RunLen
                 bne   :quanto
                 jsr   NextRun
                 lda   RunLen
                 beq   :ancora              ; a length of zero: read again

:quanto          asl   a                    ; rows to words
                 clc
                 adc   RigaX
                 cmp   RigaXF
                 bcc   :limite
                 lda   RigaXF
:limite          sta   FineTratto
                 sec
                 sbc   RigaX
                 lsr   a
                 sta   FatteOra
                 lda   RunLen
                 sec
                 sbc   FatteOra
                 sta   RunLen

                 ldx   RigaX
                 lda   Dither
                 bne   :ricorda

* A run that carries its own colour: it goes into the two tables, for
* the dithered runs that come after it in this column, and on the
* picture.
                 sep   #$20
                 mx    %10
                 lda   Dispari
                 bne   :nuovadis
:nuovapar        lda   ColLo
                 sta   DitLo,x
                 lda   ColHi
                 sta   DitHi,x
                 ldy   RowOff,x
                 sta   [zpPix2],y           ; even column: the high nibble
                 inx
                 inx
                 cpx   FineTratto
                 bcc   :nuovapar
                 bra   :fattotratto

:nuovadis        lda   ColLo
                 sta   DitLo,x
                 lda   ColHi
                 sta   DitHi,x
                 ldy   RowOff,x
                 lda   ColLo                ; odd: the low nibble is added
                 ora   [zpPix2],y
                 sta   [zpPix2],y
                 inx
                 inx
                 cpx   FineTratto
                 bcc   :nuovadis
                 bra   :fattotratto

* A dithered run: every row keeps the colour it was left with.
:ricorda         sep   #$20
                 mx    %10
                 lda   Dispari
                 bne   :vecchiadis
:vecchiapar      ldy   RowOff,x
                 lda   DitHi,x
                 sta   [zpPix2],y
                 inx
                 inx
                 cpx   FineTratto
                 bcc   :vecchiapar
                 bra   :fattotratto

:vecchiadis      ldy   RowOff,x
                 lda   DitLo,x
                 ora   [zpPix2],y
                 sta   [zpPix2],y
                 inx
                 inx
                 cpx   FineTratto
                 bcc   :vecchiadis

:fattotratto     rep   #$30
                 mx    %00
                 lda   FineTratto
                 sta   RigaX
                 brl   :veloce


:pixel           lda   ColX
                 and   #1
                 sta   Dispari
                 lda   ColFuori             ; a column that is not being redone:
                 beq   :pixlp               ; step over its runs, no pixel by pixel
                 lda   NoFast
                 bne   :pixlp
:sk              lda   Riga
                 cmp   BlkH
                 bcs   :skfine
                 lda   RunLen
                 bne   :sk2
                 jsr   NextRun
:sk2             lda   BlkH
                 sec
                 sbc   Riga
                 cmp   RunLen
                 bcc   :sk3
                 lda   RunLen
:sk3             sta   FatteOra
                 lda   Dither               ; the dither tables carry over from
                 bne   :sk4                 ; column to column: a run with its own
                 lda   Riga                 ; colour has to leave it in them
                 asl   a
                 tax
                 lda   Riga
                 clc
                 adc   FatteOra
                 asl   a
                 sta   FineTratto
                 sep   #$20
                 mx    %10
:skf             lda   ColLo
                 sta   DitLo,x
                 lda   ColHi
                 sta   DitHi,x
                 inx
                 inx
                 cpx   FineTratto
                 bcc   :skf
                 rep   #$20
                 mx    %00
:sk4             lda   FatteOra
                 clc
                 adc   Riga
                 sta   Riga
                 lda   RunLen
                 sec
                 sbc   FatteOra
                 sta   RunLen
                 bra   :sk
:skfine          brl   :finecol
:pixlp           lda   RunLen
                 bne   :dentro
                 jsr   NextRun
:dentro          lda   Dither
                 bne   :usatab

                 lda   Riga                 ; new colour: goes into the two
                 asl   a                    ; tables, for this row
                 tax
                 sep   #$20
                 mx    %10
                 lda   ColLo
                 sta   DitLo,x
                 lda   ColHi
                 sta   DitHi,x
                 rep   #$20
                 mx    %00

* When only a piece of the room is being redone, an object must be drawn
* only inside that piece: outside, the pixels are already right, and
* repainting them would put back what was there before. That is how the
* things taken from the refrigerator came back into view: refreshing one
* object's square redrew the whole refrigerator - with its contents -
* over the patches that were covering them.
:usatab          lda   ClipOn
                 beq   :scrivi
                 lda   ColFuori
                 bne   :niente
                 lda   Riga
                 clc
                 adc   DstY
                 cmp   ClipY1
                 bcc   :niente
                 cmp   ClipY2
                 bcc   :scrivi
:niente          bra   :scritto2

:scrivi          lda   Riga
                 asl   a
                 tax
                 ldy   PixOff
                 sep   #$20
                 mx    %10
                 lda   SkipCloud8
                 beq   :scrok
                 lda   Dispari
                 bne   :scrlo
                 lda   DitHi,x
                 cmp   #$80
                 beq   :scritto
                 bra   :scrok
:scrlo           lda   DitLo,x
                 cmp   #8
                 beq   :scritto
:scrok           lda   Dispari
                 bne   :basso
                 lda   DitHi,x              ; even column: high nibble
                 sta   [zpPix],y
                 bra   :scritto
:basso           lda   DitLo,x              ; odd: the low nibble is set
                 ora   [zpPix],y
                 sta   [zpPix],y
:scritto         rep   #$20
                 mx    %00
:scritto2        anop

                 lda   PixOff               ; down one row
                 clc
                 adc   Pitch
                 sta   PixOff
                 dec   RunLen
                 inc   Riga
                 lda   Riga
                 cmp   BlkH
                 bcs   :finecol
                 brl   :pixlp

:finecol         inc   ColX
                 lda   ColX
                 cmp   BlkW
                 bcs   :fine
                 brl   :colonna
:fine            lda   zpSrc
                 sec
                 sbc   SrcBase
                 sta   SrcIdx
                 lda   SrcBase
                 sta   zpSrc
                 rts

*=======================================================================
* NextRun - the next group of identical pixels
*=======================================================================
* The pointer is walked rather than indexed, which is cheaper; but a
* room is forty thousand bytes and the Memory Manager puts it where it
* likes, so it can run off the end of a bank. The carry has to reach the
* bank byte.
NextRun          sep   #$20
                 mx    %10
                 lda   [zpSrc]
                 inc   zpSrc
                 bne   :oklo
                 inc   zpSrc+1
                 bne   :oklo
                 inc   zpSrc+2
:oklo            sta   RunByte
                 rep   #$20
                 mx    %00
                 lda   RunByte
                 and   #$00FF
                 sta   RunByte

                 and   #$000F
                 sta   ColLo
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   ColHi

                 lda   RunByte
                 and   #$0080
                 beq   :normale
                 lda   RunByte
                 and   #$007F
                 sta   RunLen
                 lda   #1
                 sta   Dither
                 bra   :controlla
:normale         lda   RunByte
                 lsr   a
                 lsr   a
                 lsr   a
                 lsr   a
                 sta   RunLen
                 stz   Dither
:controlla       lda   RunLen
                 bne   :fine
                 sep   #$20
                 mx    %10
                 lda   [zpSrc]
                 inc   zpSrc
                 bne   :ok2
                 inc   zpSrc+1
                 bne   :ok2
                 inc   zpSrc+2
:ok2             sta   RunLen
                 stz   RunLen+1
                 rep   #$20
                 mx    %00
:fine            rts

*=======================================================================
* The text, in the game's own font
*=======================================================================
* The V2 font is not in the .LFL files: in the DOS version it lives
* inside the executable. It was pulled out of there and travels with us.
*
* A character is 8x8, one bit deep. On the IIGS screen a pixel is half a
* byte, so one character row is four bytes. To avoid looking at the bits
* one by one we keep a table: for each of the sixteen possible font
* nibbles, the word ready to be written to the screen.
*=======================================================================
* SetTextColor - A = colour. Tables for all sixteen colours are built
* once; afterwards this is a 32-byte copy, or nothing if the colour
* did not change.
SetTextColor     and   #$000F
                 cmp   TxtCol
                 bne   :cambia
                 rts
:cambia          sta   TxtCol
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 jmp   BuildEsp             ; a thousand cycles, on a change only

InitEspPal       lda   #$FFFF             ; the next colour is a change
                 sta   TxtCol
                 rts

BuildEsp         lda   TxtCol
                 and   #$000F
                 sta   TxtCol
                 stz   NibIdx
                 ldx   #0
:nib             stz   Byte0
                 stz   Byte1
                 txa
                 and   #$0008
                 beq   :p1
                 lda   TxtCol
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   Byte0
:p1              txa
                 and   #$0004
                 beq   :p2
                 lda   Byte0
                 ora   TxtCol
                 sta   Byte0
:p2              txa
                 and   #$0002
                 beq   :p3
                 lda   TxtCol
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   Byte1
:p3              txa
                 and   #$0001
                 beq   :salva
                 lda   Byte1
                 ora   TxtCol
                 sta   Byte1
:salva           lda   Byte1
                 xba
                 ora   Byte0
                 phx
                 ldx   NibIdx
                 sta   EspTab,x
                 inc   NibIdx
                 inc   NibIdx
                 plx
                 inx
                 cpx   #16
                 bcc   :nib
                 rts

*=======================================================================
* DrawChar - A = character, TxtX in characters, TxtY in pixel rows
*=======================================================================
DrawChar         and   #$007F
                 cmp   #33                  ; space and low codes: blank
                 bcs   :incolonna
                 rts
* Never write past the last column. A glyph at column 40+ lands on the
* next scanline's SHR control bytes and paints red stripes across the
* panel, so clamp here rather than trusting every caller to count.
:incolonna       pha
                 lda   TxtX
                 cmp   #40
                 pla
                 bcc   :disegna
                 rts
:disegna         asl   a
                 asl   a
                 asl   a                    ; eight bytes per character
                 sta   FontIdx

                 lda   TxtY
                 cmp   TxtYCache
                 beq   :rowok
                 sta   TxtYCache
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 sta   TxtRowBase
:rowok           lda   TxtX
                 asl   a
                 asl   a
                 clc
                 adc   TxtRowBase
                 sta   TxtOff

                 stz   Conta8
:riga            ldx   FontIdx
                 sep   #$20
                 mx    %10
                 lda   FontData,x
                 sta   Riga8
                 rep   #$20
                 mx    %00
                 inc   FontIdx

                 lda   TxtBold              ; bold: smear one pixel right
                 beq   :nobold
                 lda   Riga8
                 lsr   a
                 ora   Riga8
                 and   #$00FF
                 sta   Riga8
:nobold          lda   Riga8
                 and   #$00F0               ; the four left-hand pixels
                 lsr   a
                 lsr   a
                 lsr   a
                 tay
                 lda   EspTab,y
                 ldx   TxtOff
                 stal  SHRBASE,x

                 lda   Riga8
                 and   #$000F               ; and the right-hand ones
                 asl   a
                 tay
                 lda   EspTab,y
                 ldx   TxtOff
                 inx
                 inx
                 stal  SHRBASE,x

                 lda   TxtOff
                 clc
                 adc   #SCRW
                 sta   TxtOff
                 inc   Conta8
                 lda   Conta8
                 cmp   #8
                 bcc   :riga
                 rts

* Same as DrawChar, but only the ink bits: empty cells stay the paper
* colour. The game font writes a whole 8x8 stamp, which on a white
* dialog turns every letter into a black brick.
DrawCharInk      and   #$007F
                 cmp   #33
                 bcs   :incolonna
                 rts
:incolonna       pha                        ; same column clamp as DrawChar
                 lda   TxtX
                 cmp   #40
                 pla
                 bcc   :go
                 rts
:go              asl   a
                 asl   a
                 asl   a
                 sta   FontIdx
                 lda   TxtX
                 asl   a
                 asl   a
                 asl   a
                 sta   InkX0
                 lda   TxtY
                 sta   InkY
                 stz   Conta8
:riga            ldx   FontIdx
                 sep   #$20
                 mx    %10
                 lda   FontData,x
                 sta   Riga8
                 rep   #$20
                 mx    %00
                 inc   FontIdx
                 lda   InkX0
                 sta   InkX
                 lda   #8
                 sta   BitN
:bit             sep   #$20
                 mx    %10
                 asl   Riga8
                 rep   #$20
                 mx    %00
                 bcc   :skip
                 jsr   PlotInk
:skip            inc   InkX
                 dec   BitN
                 bne   :bit
                 inc   InkY
                 inc   Conta8
                 lda   Conta8
                 cmp   #8
                 bcc   :riga
                 rts

* Pixel (InkX,InkY) in TxtCol. Leaves the other nibble of the byte.
PlotInk          lda   InkY
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 sta   TmpW
                 asl   a
                 asl   a
                 clc
                 adc   TmpW
                 sta   TmpW
                 lda   InkX
                 lsr   a
                 clc
                 adc   TmpW
                 tax
                 lda   TxtCol
                 and   #$000F
                 sta   InkCol
                 sep   #$20
                 mx    %10
                 ldal  SHRBASE,x
                 tay
                 lda   InkX
                 and   #1
                 bne   :odd
                 tya
                 and   #$0F
                 sta   TmpW
                 lda   InkCol
                 asl   a
                 asl   a
                 asl   a
                 asl   a
                 ora   TmpW
                 bra   :wr
:odd             tya
                 and   #$F0
                 ora   InkCol
:wr              stal  SHRBASE,x
                 rep   #$20
                 mx    %00
                 rts

DrawCStr         ldy   #0
:lp              sty   StrIdx
                 lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
                 jsr   DrawCharInk
                 inc   TxtX
                 ldy   StrIdx
                 iny
                 bra   :lp
:fine            rts

*=======================================================================
* DrawStr - the long string (zpStr), from TxtX/TxtY
*=======================================================================
*=======================================================================
* DrawStrFino - like DrawStr, but it stops at column TxtMax
*=======================================================================
* The sentence line and the inventory boxes have a width of their own: a
* long sentence wrapping by itself would land on the verb panel, and a
* long name in the inventory would spill into the box next door. Here
* whatever does not fit is cut, the way V2 does it.
DrawStrFino      ldy   #0
:lp              sty   StrIdx
                 lda   TxtX
                 cmp   TxtMax
                 bcs   :fine
                 ldy   StrIdx
                 lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
* Object names are padded to a fixed length with at signs:
* "flashlight@@@@". They are not part of the name and are not written
* (in the game's font they would come out as a row of dashes).
                 cmp   #'@'
                 beq   :avanti
                 jsr   DrawChar
                 inc   TxtX
:avanti          ldy   StrIdx
                 iny
                 bra   :lp
:fine            rts

DrawStr          ldy   #0
:lp              sty   StrIdx
                 lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
                 jsr   DrawChar
                 inc   TxtX
                 lda   TxtX
                 cmp   #40
                 bcc   :avanti
                 stz   TxtX                 ; wraps by itself
                 lda   TxtY
                 clc
                 adc   #8
                 sta   TxtY
:avanti          ldy   StrIdx
                 iny
                 bra   :lp
:fine            rts

*=======================================================================
* DrawMsg - the panel below: the game's message and the credit line
*=======================================================================
* The pointer is hidden wherever it is: writing two rows of text is long,
* and it can get up here meanwhile (see BlitUno).
DrawMsg          _HideCursor
                 jsr   DrawMsgReal
                 _ShowCursor
                 rts

DrawMsgReal      stz   FillStart            ; the two rows at the top
                 lda   #ROOMOFF
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea

                 lda   MsgColor             ; the speaker's colour
                 bne   :colorato
                 lda   #15
:colorato        jsr   SetTextColor

                 lda   #MSGFONDO
                 sta   MsgFondo

* the message, which wraps by itself every forty characters
                 stz   TxtX
                 lda   #MSGTOP
                 sta   TxtY
                 lda   #MsgText
                 clc
                 adc   MsgPag
                 sta   zpStr
                 lda   #^MsgText
                 adc   #0
                 sta   zpStr+2
                 jsr   DrawStrWrap
                 lda   #15
                 jsr   SetTextColor
                 jmp   DrawPannelloReal

*=======================================================================
* DrawPannello - the whole band below the room
*=======================================================================
* In V2 it is three pieces: the line of the sentence being built, the
* verb panel, and the four inventory boxes. Plus a line at the bottom
* that we use for faults.
DrawPannello     _HideCursor
                 jsr   DrawPannelloReal
                 _ShowCursor
                 rts

DrawPannelloReal lda   #PANOFF
                 sta   FillStart
                 lda   #PANEND
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 stz   CredVis
                 jsr   DrawCredit
                 jsr   DrawGuasto
                 jsr   CiSonoVerbi          ; until the game has set up
                 bcs   :fine                ; the verbs there is no panel
                 jsr   DrawFraseReal
                 jsr   DrawInvReal
                 jsr   DrawVerbiSoli
:fine            rts

*=======================================================================
* DrawGuasto - the last line: missing opcodes and room number
*=======================================================================
DrawDbg          _HideCursor
                 lda   #DBGTOP*SCRW
                 sta   FillStart
                 lda   #PANEND
                 sta   FillEnd
                 lda   #$0000
                 jsr   FillArea
                 jsr   DrawGuasto
                 _ShowCursor
                 rts

DrawGuasto       lda   BadOp
                 beq   :niente
                 brl   :guasto
:niente          lda   DbgOn                ; the room only with the D key
                 bne   :acceso
                 rts
:acceso          lda   IsZak                ; Maniac keeps the camera line;
                 beq   :stanza              ; Zak lists actors in the room
                 brl   DrawDbgZak
* With debug on, the last line says everything needed to understand the
* camera: where the player character is, where the camera looks, where it
* is going, its right-hand limit, who it follows, and the last three
* commands that touched it.
:stanza          stz   TxtX
                 lda   #DBGTOP
                 sta   TxtY
                 lda   #MsgR
                 jsr   ScriviDbg
                 lda   CurRoom
                 jsr   DrawNum
                 lda   #MsgX
                 jsr   ScriviDbg
                 lda   Vars+VO_EGO
                 jsr   ActIndex
                 bcs   :senzax
                 lda   ActX,x
                 bra   :hox
:senzax          lda   #0
:hox             jsr   DrawNum
                 lda   #MsgC
                 jsr   ScriviDbg
                 lda   CamCur
                 jsr   DrawNum
                 lda   #MsgS
                 jsr   ScriviDbg
                 lda   ScrollX
                 jsr   DrawNum
                 lda   #MsgMax
                 jsr   ScriviDbg
                 lda   Vars+VO_CAMMAX
                 jsr   DrawNum
                 lda   #MsgL                ; how the room is lit
                 jsr   ScriviDbg
                 lda   Vars+VO_LIGHTS
                 jsr   DrawNum
                 lda   #MsgK                ; and which scripts are running
                 jsr   ScriviDbg
                 stz   DbgIdx
* DrawStr wraps at the fortieth column, and the debug line is the last one
* on the screen: wrapping it walked off the bottom and sprayed the whole
* display with rubbish that nothing ever cleaned up again. So stop while
* there is still room.
:copioni         lda   TxtX
                 cmp   #35
                 bcc   :c_eposto
                 rts
:c_eposto        ldx   DbgIdx
                 lda   SlotStat,x
                 beq   :prossimo
                 lda   SlotWhere,x
                 bne   :prossimo            ; only the global ones
                 ldx   DbgIdx
                 lda   SlotNum,x
                 cmp   #$7FFF
                 beq   :prossimo
                 jsr   DrawNum
                 lda   #MsgSpazio
                 jsr   ScriviDbg
:prossimo        lda   DbgIdx
                 clc
                 adc   #2
                 sta   DbgIdx
                 cmp   #SLOTS*2
                 bcc   :copioni
                 rts

*=======================================================================
* DrawDbgZak - D key line for Zak only: room + actors in it
*   r<room> <id>:<cost>@<x>,<y>e<elev>f<face> ...
* Stops before column 35 so DrawStr never wraps off the bottom
* (wrapping corrupts the SHR scanline control bytes → red stripes).
*=======================================================================
DrawDbgZak       stz   TxtX
                 lda   #DBGTOP
                 sta   TxtY
                 lda   SempreCompone        ; F: whole room every frame
                 beq   :nofull
                 lda   #MsgFull
                 jsr   ScriviDbg
:nofull          lda   PaintUno             ; U: costumes the old way
                 beq   :nouno
                 lda   #MsgUno
                 jsr   ScriviDbg
:nouno           lda   #MsgR
                 jsr   ScriviDbg
                 lda   CurRoom
                 jsr   DrawNum
                 lda   #MsgSn               ; most scripts together, and how
                 jsr   ScriviDbg            ; many could not start at all
                 lda   SlotMax
                 jsr   DrawNum
                 lda   #MsgSf
                 jsr   ScriviDbg
                 lda   SlotFail
                 jsr   DrawNum
* With F on, the line says what the two objects of the power-cord puzzle
* are doing instead of listing the characters: the whole byte of each,
* so both the state nibble and the flags are visible. If the numbers do
* not move when the cord is used on the outlet, the script never set
* them and nothing about drawing is to blame.
                 lda   SempreCompone
                 beq   :attori
                 lda   #MsgO1
                 jsr   ScriviDbg
                 lda   #20
                 jsr   DbgStatoObj
                 lda   #MsgO2
                 jsr   ScriviDbg
                 lda   #118
                 jsr   DbgStatoObj
                 lda   #MsgO3
                 jsr   ScriviDbg
                 lda   #131
                 jsr   DbgStatoObj
                 rts
:attori          stz   DbgIdx
:lp              lda   TxtX                 ; a whole actor record still fits
                 cmp   #20
                 bcc   :c_e
                 rts
:c_e             ldx   DbgIdx
                 lda   ActRoom,x
                 cmp   CurRoom
                 bne   :next
                 lda   ActCost,x
                 and   #$00FF
                 beq   :next
                 jsr   DbgZakUno
:next            lda   DbgIdx
                 clc
                 adc   #2
                 sta   DbgIdx
                 cmp   #NACT*2
                 bcc   :lp
                 rts

* A = object number: its whole flag byte onto the debug line.
DbgStatoObj      tax
                 sep   #$20
                 mx    %10
                 lda   ObjFlag,x
                 rep   #$20
                 mx    %00
                 and   #$00FF
                 jmp   DrawNum

* One actor from DbgIdx onto the debug line (Zak only).
DbgZakUno        lda   #MsgSpazio
                 jsr   ScriviDbg
                 lda   DbgIdx
                 lsr   a
                 jsr   DrawNum
                 lda   #MsgColon
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActCost,x
                 and   #$00FF
                 jsr   DrawNum
                 lda   #MsgAt
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActX,x
                 jsr   DrawNum
                 lda   #MsgComma
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActY,x
                 jsr   DrawNum
                 lda   #MsgZe
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActElev,x
                 jsr   DrawNum
                 lda   #MsgZf
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActFace,x
                 jsr   DrawNum
* b = the walk box he stands on, k = the mask that box asks for. Those
* two decide whether the costume is cut against the room's plane, which
* is what goes wrong on the stairs.
                 lda   #MsgZb
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActBox,x
                 jsr   DrawNum
                 lda   #MsgZk
                 jsr   ScriviDbg
                 ldx   DbgIdx
                 lda   ActBox,x
                 jsr   MascheraCasella
                 jmp   DrawNum

* The debug labels all live in the same bank: the low word is enough to
* pick one.
ScriviDbg        sta   zpStr
                 lda   TxtX                 ; stop at field boundaries, so a
                 cmp   #36                  ; long record ends on a whole field
                 bcs   :pieno                ; instead of a chopped number
                 lda   #^MsgR
                 sta   zpStr+2
                 jmp   DrawStr
:pieno           rts
:guasto          stz   TxtX
                 lda   #DBGTOP
                 sta   TxtY
                 lda   #MsgBad
                 sta   zpStr
                 lda   #^MsgBad
                 sta   zpStr+2
                 jsr   DrawStr
                 lda   BadOp
                 jmp   DrawNum

*=======================================================================
* CiSonoVerbi - carry clear if the game has already set up the panel
*=======================================================================
CiSonoVerbi      stz   VerbIdx
:lp              ldx   VerbIdx
                 lda   VerbId,x
                 bne   :si
                 lda   VerbIdx
                 clc
                 adc   #2
                 sta   VerbIdx
                 cmp   #NVERBS*2
                 bcc   :lp
                 sec
                 rts
:si              clc
                 rts

*=======================================================================
* DrawCredit - who ported it, at the bottom of the screen
*=======================================================================
* Zak: only under the Lucasfilm splash (room 46, camera on the left
* half). VAR_CAMERA_POS_X is in strips of eight, so 40 is the middle.
DrawCredit       lda   InCarico             ; not on the black "Loading..."
                 bne   :no
                 jsr   CredSi
                 bcs   :no
                 jsr   CredDisegna
                 lda   #1
                 sta   CredVis
:no              rts

* Called every frame: keep the splash credit painted (DrawRoom does not
* touch the panel, but a message or a load can rub it out), and rub it
* out as soon as the camera leaves the logo.
AggiornaCredit   lda   InCarico
                 bne   :off
                 jsr   CredSi
                 bcc   :on
:off             lda   CredVis
                 beq   :fine
                 jsr   CredPulisci
                 stz   CredVis
                 rts
:on              lda   CredVis              ; already up: paint it again only
                 beq   :disegna             ; now and then (a message or a
                 inc   CredTick             ; load may have rubbed it out);
                 lda   CredTick             ; every frame cost two thirds
                 and   #15                  ; of the CPU on the title screen
                 bne   :fine
:disegna         jsr   CredDisegna
                 lda   #1
                 sta   CredVis
:fine            rts

CredSi           lda   IsZak
                 beq   :mm
                 lda   CurRoom
                 cmp   #46
                 bne   :no
                 lda   Vars+VO_CAMPOS
                 cmp   #40
                 bcc   :si
:no              sec
                 rts
:si              clc
                 rts
:mm              lda   CurRoom
                 cmp   #45
                 bne   :no
                 jsr   CiSonoVerbi          ; title / kid select: no verbs yet
                 bcc   :no
                 clc
                 rts

CredDisegna      lda   #15
                 jsr   SetTextColor
                 lda   #CRED1TOP
                 sta   TxtY
                 lda   #MsgCred1
                 jsr   CredRiga
                 lda   #MsgCred2
                 jsr   CredRiga
                 lda   #15
                 jmp   SetTextColor

CredPulisci      lda   #CRED1TOP*SCRW
                 sta   FillStart
                 lda   #DBGTOP*SCRW
                 sta   FillEnd
                 lda   #$0000
                 jmp   FillArea

* Why the game did not start, when 00.LFL is not one we can play.
IdxMsg           lda   #15
                 jsr   SetTextColor
                 lda   #80
                 sta   TxtY
                 lda   IdxV1
                 beq   :altro
                 lda   #MsgIdxV1a
                 jsr   CredRiga
                 lda   #MsgIdxV1b
                 bra   :tasto
:altro           lda   #MsgIdxErr
:tasto           jsr   CredRiga
                 lda   TxtY
                 clc
                 adc   #8
                 sta   TxtY
                 lda   #MsgIdxTasto
                 jmp   CredRiga

* A = one credit line in this bank: centred at TxtY, then one row down.
CredRiga         sta   zpStr
                 lda   #^MsgCred1
                 sta   zpStr+2
                 jsr   DrawStrCenter
                 lda   TxtY
                 clc
                 adc   #8
                 sta   TxtY
                 rts

*=======================================================================
* FondoMsg - how far down the game's text may reach
*=======================================================================
* If the verb panel is not there yet (the credits, the title) the message
* can use the whole panel. As soon as the verbs are installed it has to
* stop above them.
FondoMsg         stz   VerbIdx
:lp              ldx   VerbIdx
                 lda   VerbId,x
                 bne   :cisono
                 lda   VerbIdx
                 clc
                 adc   #2
                 sta   VerbIdx
                 cmp   #NVERBS*2
                 bcc   :lp
                 lda   #INVTOP              ; no verbs: there is room
                 rts
:cisono          lda   #VERBTOP
                 rts

*=======================================================================
* DrawStrCenter - like DrawStr, but centred on the line
*=======================================================================
DrawStrCenter    ldy   #0
:conta           lda   [zpStr],y
                 and   #$00FF
                 beq   :misurato
                 iny
                 cpy   #40
                 bcc   :conta
:misurato        tya
                 sta   TmpW
                 lda   #40
                 sec
                 sbc   TmpW
                 lsr   a                    ; (40 - length) / 2
                 sta   TxtX
                 jmp   DrawStr

*=======================================================================
* DrawStrWrap - like DrawStr but code $0A breaks the line
*=======================================================================
DrawStrWrap      ldy   #0
:lp              sty   StrIdx
                 lda   [zpStr],y
                 and   #$00FF
                 beq   :fine
                 cmp   #1                   ; the page ends here
                 beq   :fine
                 cmp   #$000A
                 bne   :normale
                 lda   TxtX                 ; a 40-char line has already
                 beq   :avanti              ; wrapped: do not skip a row
                 stz   TxtX
                 lda   TxtY
                 clc
                 adc   #8
                 sta   TxtY
                 bra   :avanti
:normale         jsr   DrawChar
                 inc   TxtX
                 lda   TxtX
                 cmp   #40
                 bcc   :avanti
                 stz   TxtX
                 lda   TxtY
                 clc
                 adc   #8
                 sta   TxtY
:avanti          lda   TxtY
                 cmp   MsgFondo             ; do not intrude on the panel
                 bcs   :fine
                 ldy   StrIdx
                 iny
                 bra   :lp
:fine            rts

*=======================================================================
* DrawNum - A, in decimal, from TxtX/TxtY
*=======================================================================
DrawNum          sta   DecVal
                 ldy   #0
:cento           lda   DecVal
                 cmp   #100
                 bcc   :fattoC
                 sec
                 sbc   #100
                 sta   DecVal
                 iny
                 bra   :cento
:fattoC          sty   DecHun
                 ldy   #0
:dieci           lda   DecVal
                 cmp   #10
                 bcc   :fattoD
                 sec
                 sbc   #10
                 sta   DecVal
                 iny
                 bra   :dieci
:fattoD          sty   DecTen

                 lda   DecHun
                 beq   :nocento
                 clc
                 adc   #'0'
                 jsr   DrawChar
                 inc   TxtX
:nocento         lda   DecHun
                 ora   DecTen
                 beq   :nodieci
                 lda   DecTen
                 clc
                 adc   #'0'
                 jsr   DrawChar
                 inc   TxtX
:nodieci         lda   DecVal
                 clc
                 adc   #'0'
                 jsr   DrawChar
                 inc   TxtX
                 rts

*=======================================================================
* SayState - redraw the panel only when it is really needed
*=======================================================================
SayState         lda   MsgNew
                 bne   :scrivi
                 lda   CurRoom
                 cmp   ShownRoom
                 bne   :scrivi
                 lda   BadOp
                 cmp   ShownBad
                 bne   :scrivi
                 rts
:scrivi          stz   MsgNew
                 lda   CurRoom
                 sta   ShownRoom
                 lda   BadOp
                 sta   ShownBad
                 jsr   DrawMsg
                 rts

*=======================================================================
DiskError        _InitCursor
:lp              PushWord #0
                 PushWord #$FFFF
                 PushPtr EventRec
                 _GetNextEvent
                 pla
                 beq   :lp
                 lda   EvtWhat
                 cmp   #3
                 bne   :lp
                 bra   Shutdown

NoMem            anop
Shutdown         jsr   ZmHBOff
                 jsr   FermaSf
                 lda   SndOn
                 beq   :nosnd
                 PushWord #$FFFF
                 _FFStopSound
                 _SoundShutDown
                 sep   #$20
                 mx    %10
                 ldal  $E100CA
                 and   #$F0
                 sta   VolSis+1
                 lda   VolSis
                 and   #$0F
                 ora   VolSis+1
                 stal  $E100CA
                 rep   #$20
                 mx    %00
:nosnd           _EMShutDown
                 _QDShutDown
                 _MTShutDown
                 lda   #0
                 tcd
                 PushLong DPHandle
                 _DisposeHandle
                 PushWord MyID
                 _MMShutDown
                 _TLShutDown

Bye              jsl   $E100A8
                 dw    QuitGS
                 adrl  QuitParm
                 brk   $00

* Costume 31 pointing cel +104 with a solid armpit (see PatchCost31Arm).
Cel31Arm         hex   1400160042001e00000000000a620a0961e2610909e3610909e3611108036611
                 hex   e26111080162e611e261110861e811e2611101130461e811e2611603e911e261
                 hex   1603ea11e161160361e911e161160361ea1161160301ea116116030261e26111
                 hex   e411611603036311e411611601120a11e1611441c1130a11e1011201c4120961
                 hex   e2011103c3120ae107c2020016

*=======================================================================
QuitParm         dw    $0002
                 adrl  $00000000
                 dw    $0000

OpenParm         dw    $0002
OpenRef          dw    $0000
OpenPath         adrl  $00000000

ReadParm         dw    $0004
ReadRef          dw    $0000
ReadBuf          adrl  $00000000
ReadCount        adrl  $00000000
ReadXfer         adrl  $00000000

MarkParm         dw    $0003
MarkRef          dw    $0000
                 dw    $0000                ; absolute position
MarkPos          adrl  $00000000

CloseParm        dw    $0001
CloseRef         dw    $0000

EofParm          dw    2
EofRef           dw    $0000
EofLen           ds    4

FFSynth          anop
FFWave           adrl  $00000000
FFPages          dw    $0000
FFFreq           dw    $0000
FFDoc            dw    $0000
FFBuf            dw    $0000                ; bytes, power of two (TN #37)
FFNext           adrl  $00000000
FFVol            dw    $0000                ; 0-255, after nextWave

CreateParm       dw    $0004
CreatePath       adrl  $00000000
                 dw    $00C3                ; access: everything allowed
                 dw    $0006                ; type BIN
                 adrl  $00000000            ; auxtype

DestroyParm      dw    $0001
DestroyPath      adrl  $00000000

OpenWParm        dw    $0003
OpenWRef         dw    $0000
OpenWPath        adrl  $00000000
                 dw    $0003                ; read and write

WriteParm        dw    $0004
WriteRef         dw    $0000
WriteBuf         adrl  $00000000
WriteCount       adrl  $00000000
WriteXfer        adrl  $00000000

* ProDOS names must start with a letter, so the game files on the disk
* are called L00.LFL instead of 00.LFL. The folder is chosen at startup.
PathA            dw    0
                 ds    62
PathB            dw    0
                 ds    62
GamePre          dw    2
                 asc   'MM'
                 ds    14
PathTail         ds    16
SufSfxI          asc   'SFXI'
                 hex   00
SufSfx           asc   'SFX'
SufMusI          asc   'MUSI'
                 hex   00
SufMus0          asc   'MUS0'
                 hex   00
SufMusQ          asc   'MUSQ'
                 hex   00
SufZMus          asc   'ZMUS'
                 hex   00
SufSave          asc   'SAVE'
SufL00           asc   'L00.LFL'
                 hex   00

SfPrompt         str   'Open the L00.LFL file for the game you want to run:'  ; Pascal string
SfReply          anop
SfGood           dw    0
SfType           dw    0
SfAux            ds    4
SfName           ds    16
MsgSfErr         asc   'Toolbox error $'
                 hex   00
MsgSfTasto       asc   'Opening MM - press a key'
                 hex   00

* The V2 prepositions: they were written inside the engine, not in the
* game files. These are the English ones; other languages have their own.
Preposiz         asc   ' in'
                 hex   000000
                 asc   ' with'
                 hex   00
                 asc   ' on'
                 hex   000000
                 asc   ' to'
                 hex   000000

*=======================================================================
* The pointer
*=======================================================================
* The IIGS stock one gets lost in dark rooms. This is the classic arrow:
* white body and black outline, with the mask keeping the outline opaque,
* so it shows up on light and on black alike.
FrecciaCur       dw    16                   ; rows
                 dw    6                    ; bytes per row (two pixels each)
                 hex   000000000000
                 hex   000000000000
                 hex   0F0000000000
                 hex   0FF000000000
                 hex   0FFF00000000
                 hex   0FFFF0000000
                 hex   0FFFFF000000
                 hex   0FFFFFF00000
                 hex   0FFFFFFF0000
                 hex   0FFFFFFFF000
                 hex   0FFFF0000000
                 hex   0FF0F0000000
                 hex   0F000F000000
                 hex   00000F000000
                 hex   000000F00000
                 hex   000000000000
                 hex   F00000000000
                 hex   FF0000000000
                 hex   FFF000000000
                 hex   FFFF00000000
                 hex   FFFFF0000000
                 hex   FFFFFF000000
                 hex   FFFFFFF00000
                 hex   FFFFFFFF0000
                 hex   FFFFFFFFF000
                 hex   FFFFFFFFFF00
                 hex   FFFFFFFFFF00
                 hex   FFFFFF000000
                 hex   FFF0FFF00000
                 hex   FF00FFF00000
                 hex   F0000FFF0000
                 hex   000000FF0000
                 dw    0                    ; hot spot: the tip
                 dw    0

MsgR             asc   'r'
                 dfb   0
                 dfb   0
MsgX             asc   ' x'
                 dfb   0
MsgC             asc   ' c'
                 dfb   0
MsgD             asc   ' d'
                 dfb   0
MsgS             asc   ' s'
                 dfb   0
MsgM             asc   ' m'
                 dfb   0
MsgMax           asc   ' M'
                 dfb   0
MsgU             asc   ' u'
                 dfb   0
MsgP             asc   ' P'
                 dfb   0
MsgL             asc   ' L'
                 dfb   0
MsgK             asc   ' k'
                 dfb   0
MsgSpazio        asc   ' '
                 dfb   0
* Zak D-debug separators (same bank as MsgR for ScriviDbg)
MsgColon         asc   ':'
                 dfb   0
MsgAt            asc   '@'
                 dfb   0
MsgComma         asc   ','
                 dfb   0
MsgZe            asc   'e'
                 dfb   0
MsgFull          asc   'F '
                 dfb   0
MsgUno           asc   'U '
                 dfb   0
MsgO1            asc   ' c20:'
                 dfb   0
MsgO2            asc   ' p118:'
                 dfb   0
MsgO3            asc   ' 131:'
                 dfb   0
MsgSn            asc   ' n'
                 dfb   0
MsgSf            asc   'f'
                 dfb   0
MsgZb            asc   ' b'
                 dfb   0
MsgZk            asc   ' k'
                 dfb   0
MsgZf            asc   'f'
                 dfb   0
MsgZo            asc   'o'
                 dfb   0
MsgRoom          asc   'room '
                 dfb   0
MsgBad           asc   'unknown opcode: '
                 dfb   0
MsgIIGS          asc   'IIGS porting by Michele Di Paola'
                 hex   00
MsgMusica        asc   'Ported from DOS Version'
                 hex   00
MsgAmiga         asc   'Ported from Amiga Version'
                 hex   00
MsgPuntini       asc   '........................'
                 hex   00
MsgMusic         asc   'Music and Sound Effects'
                 hex   00
MsgCred1         asc   'SCUMMv2 interpreter for Apple IIGS'
                 dfb   0
MsgCred2         asc   'by Michele Di Paola with Claude AI'
                 dfb   0
MsgIdxV1a        asc   'These are SCUMM V1 game files:'
                 dfb   0
MsgIdxV1b        asc   'only V2 is supported for now.'
                 dfb   0
MsgIdxErr        asc   'L00.LFL is not a SCUMM V2 index.'
                 dfb   0
MsgIdxTasto      asc   'Press a key to quit.'
                 dfb   0
MsgLoad          asc   'Loading...'
                 dfb   0
MsgAudio         asc   'snd:0 sfx:0 te:0 se:0 n:00'
                 dfb   0
MsgQuit1         asc   'Quit the game?'
                 dfb   0
* No '=' in the engine's own text: the game's DOS font keeps the
* copyright sign in that slot (the game's strings never use '=').
MsgQuit2         asc   'Y - yes     N - no'
                 dfb   0
MsgPausa         asc   'Paused  -  SPACE to continue'
                 dfb   0
MsgRest1         asc   'Restart the game?'
                 dfb   0

* The table of the 256 opcodes, generated from the same list verified in
* Python against all 1093 code blocks in the game.
*=======================================================================
* The disk - saving a game and reading it back
*=======================================================================
* I do not draw the screen: it is all in the game. Script 163 loads room
* 50 - the octopus band and the three buttons - and its objects 545 and
* 546 create ten verbs, "Game A" .. "Game J", which are the list of
* saved games; the ones already on disk carry an asterisk.
* The interpreter only has to answer, and the command says what it wants:
*
*    32       get ready, and say which drive the disk is in
*     7       how many more games will fit
*   192 + n   is game n there? (six means yes)
*   128 + n   save into slot n (zero done, two not)
*    64 + n   read slot n back (three done, five not)
*
* The three on a read is not an error: it is how the script knows it must
* close the screen and go back to the game.

hSaveLoad        jsr   FetchB
                 jsr   ResolveVar
                 stx   DestVar
                 jsr   VOB1
                 sta   DiscoCmd
                 jsr   FaiDisco
                 ldx   DestVar
                 sta   Vars,x
                 stz   Esito
                 rts

FaiDisco         lda   DiscoCmd
                 cmp   #32
                 bne   :nonprepara
                 lda   #1                   ; the screen is opening
                 sta   DiscoAperto
                 lda   #0                   ; no disk to swap
                 rts
:nonprepara      cmp   #7
                 bne   :nonquante
                 lda   #NPOS
                 rts
:nonquante       cmp   #192
                 bcc   :nonchiede
                 sec
                 sbc   #192
                 sta   PosI
                 jsr   C_ePos
                 bcs   :nonc_e
                 lda   #6
                 rts
:nonc_e          lda   #0
                 rts
:nonchiede       cmp   #128
                 bcc   :noncarica
                 sec
                 sbc   #128
                 sta   PosI
                 jsr   SalvaPos
                 bcs   :nonsalvata
                 lda   #0
                 rts
:nonsalvata      lda   #2
                 rts
:noncarica       cmp   #64
                 bcc   :niente
                 sec
                 sbc   #64
                 sta   PosI
                 jsr   CaricaPos
                 bcs   :nonletta
                 lda   #3                   ; done: the screen closes
                 rts
:nonletta        lda   #5
                 rts
:niente          lda   #0
                 rts

*=======================================================================
* C_ePos - is game PosI on the disk? Carry set if not.
*=======================================================================
C_ePos           jsr   ApriPosR
                 bcs   :no
                 jsr   LeggiCapo
                 php
                 jsr   ChiudiPos
                 plp
                 bcs   :no
                 jmp   ControllaFirma
:no              sec
                 rts

*=======================================================================
* The blocks that make up a saved game: address and length
*=======================================================================
* Scripts caught mid-run are not there: the game only lets you save
* during normal play, never inside a scene, and on the way back the room
* starts again as it does when you walk in.
* The room is not CurRoom, which by then is the fifty of the screen, but
* the one hCutscene put aside on the way in: the room the player was
* really in.
TabDisco         dw    Vars,512
                 dw    BitVars,512
                 dw    ObjFlag,800
                 dw    ActRoom,50
                 dw    ActX,50
                 dw    ActY,50
                 dw    ActCost,50
                 dw    ActFace,50
                 dw    ActTalk,50
                 dw    ActName,400
                 dw    InvObj,INVSLOTS*2
                 dw    InvPos,INVSLOTS*2
                 dw    InvLen,INVSLOTS*2
                 dw    InvTop,2
                 dw    INVBUF,7680          ; INVBUF: zpInv's block, not in here
                 dw    RunCol,64,RunCol,64,RunCol,64,RunCol,64,RunCol,64,RunCol,64,RunCol,64,RunCol,64   ; the file keeps its 8192 bytes of arena; the last 512 are not held in memory
                 dw    NomiObj,NNOMISALV*2
                 dw    NomiBuf,NNOMISALV*24
                 dw    CutRoom,2
                 dw    CutCursor,2
                 dw    CutCam,2
* The script slots: seven tables, only their first twelve words saved
* (the file format is the one of the twelve-slot engine). Without them a saved game came back with nothing running - no
* timers, no background scripts - and Edna stood at her fridge for ever,
* because the door of the kitchen only sets her on you while script 152
* is still counting.
                 dw    SlotNum,24
                 dw    SlotStat,24
                 dw    SlotWhere,24
                 dw    SlotPC,24
                 dw    SlotBaseT,24
                 dw    SlotDelLo,24
                 dw    SlotDelHi,24
* Renamed objects past the first ten: Zak renames more than that (the lit
* lighter was lost). They go last, so a game saved before has none and
* still loads: CaricaPos clears them when the file ends here.
TabDiscoNomi     dw    NomiObj+{NNOMISALV*2},{NNOMI-NNOMISALV}*2
                 dw    NomiBuf+{NNOMISALV*24},{NNOMI-NNOMISALV}*24
                 dw    0,0

*=======================================================================
* SalvaPos - write slot PosI
*=======================================================================
SalvaPos         jsr   ViaPos               ; if it was there, throw it away
                 jsr   CreaPos
                 bcs   :male
                 jsr   ApriPosW
                 bcs   :male
                 lda   #Firma
                 sta   WriteBuf
                 lda   #^Firma
                 sta   WriteBuf+2
                 lda   #FIRMALEN
                 sta   WriteCount
                 stz   WriteCount+2
                 jsr   ScriviPezzo
                 bcs   :chiudimale
                 stz   DiscoIdx
:lp              ldx   DiscoIdx
                 lda   TabDisco,x
                 beq   :finito
                 jsr   DiscoBuf
                 sta   WriteBuf
                 sty   WriteBuf+2
                 inx
                 inx
                 lda   TabDisco,x
                 sta   WriteCount
                 stz   WriteCount+2
                 inx
                 inx
                 stx   DiscoIdx
                 jsr   ScriviPezzo
                 bcc   :lp
:chiudimale      jsr   ChiudiPos
                 sec
                 rts
:finito          jsr   ChiudiPos
                 clc
                 rts
:male            sec
                 rts

* DiscoBuf - A = a TabDisco address: A/Y = where it really is
DiscoBuf         ldy   #^Vars
                 cmp   #INVBUF
                 bne   :qui
                 lda   zpInv
                 ldy   zpInv+2
:qui             rts

*=======================================================================
* CaricaPos - read slot PosI back
*=======================================================================
CaricaPos        jsr   ApriPosR
                 bcs   :male
                 jsr   LeggiCapo
                 bcs   :chiudimale
                 jsr   ControllaFirma
                 bcs   :chiudimale
* from here on the previous game is gone. Everything is stopped except
* the screen's own script, which has to reach the end: it is its
* endCutscene that takes us back to the right room.
                 jsr   SpegniAltri
                 jsr   MettiDaParte         ; the screen's own slot: the file
                 stz   DiscoIdx             ; is about to write over it
:lp              ldx   DiscoIdx
                 lda   TabDisco,x
                 beq   :finito
                 jsr   DiscoBuf
                 sta   ReadBuf
                 sty   ReadBuf+2
                 inx
                 inx
                 lda   TabDisco,x
                 sta   ReadCount
                 stz   ReadCount+2
                 inx
                 inx
                 stx   DiscoIdx
                 jsr   LeggiPezzo
                 bcc   :lp
                 lda   DiscoIdx             ; the file ends before the names
                 cmp   #TabDiscoNomi-TabDisco+4   ; added later: an older
                 bne   :chiudimale          ; save, they start empty
                 ldx   #NNOMISALV*2
:zn              stz   NomiObj,x
                 inx
                 inx
                 cpx   #NNOMI*2
                 bcc   :zn
                 bra   :finito
:chiudimale      jsr   ChiudiPos
                 sec
                 rts
:finito                           jsr   ChiudiPos
                 jsr   RiattivaScript       ; and the scripts start again
                 lda   ScrVerbi             ; the verb panel the screen
                 jsr   StartScript          ; had wiped
                 clc
                 rts
:male            sec
                 rts

*=======================================================================
* MettiDaParte / RiattivaScript - the scripts across a load
*=======================================================================
* The slot tables are written straight from the file, and one of those
* slots is the disk screen itself, which still has to reach its
* endCutscene. So it is put aside first and given back its place
* afterwards, and whatever the saved game had in that slot is moved
* somewhere else.
*
* Only the code's whereabouts are on disk, never the code: every script
* that was running is read in again from the game's own files, into the
* piece of the store its slot owns. Scripts that lived inside a room are
* dropped - changing room throws those away in any case, and the room is
* about to be entered again from the top.
MettiDaParte     ldx   CurSlot
                 lda   SlotNum,x
                 sta   MioNum
                 lda   SlotWhere,x
                 sta   MioWhere
                 lda   SlotPC,x
                 sta   MioPC
                 lda   SlotBaseT,x
                 sta   MioBase
                 lda   SlotDelLo,x
                 sta   MioDelLo
                 lda   SlotDelHi,x
                 sta   MioDelHi
                 rts

RiattivaScript   ldx   CurSlot              ; what the file left in my slot
                 lda   SlotStat,x
                 sta   AltroStat
                 lda   SlotNum,x
                 sta   AltroNum
                 lda   SlotPC,x
                 sta   AltroPC
                 lda   SlotWhere,x
                 sta   AltroWhere
                 lda   SlotDelLo,x
                 sta   AltroDelLo
                 lda   SlotDelHi,x
                 sta   AltroDelHi

                 ldx   CurSlot              ; and my own place back
                 lda   #VIVO
                 sta   SlotStat,x
                 lda   MioNum
                 sta   SlotNum,x
                 lda   MioWhere
                 sta   SlotWhere,x
                 lda   MioPC
                 sta   SlotPC,x
                 lda   MioBase
                 sta   SlotBaseT,x
                 lda   MioDelLo
                 sta   SlotDelLo,x
                 lda   MioDelHi
                 sta   SlotDelHi,x

* the one that was thrown out finds another slot, if it was a real one -
* unless it is the disk screen's own script as it was when the game was
* saved: that copy would wait for ever in its menu loop and light up
* whatever object a sentence names (the seat, the bus, the gate).
                 lda   AltroStat
                 beq   :nessunaltro
                 lda   AltroNum
                 cmp   MioNum
                 beq   :nessunaltro
                 lda   AltroWhere
                 bne   :nessunaltro         ; only the global ones come back
                 jsr   FreeSlot
                 bcs   :nessunaltro
                 asl   a
                 tax
                 lda   #VIVO
                 sta   SlotStat,x
                 lda   AltroNum
                 sta   SlotNum,x
                 stz   SlotWhere,x
                 lda   AltroPC
                 sta   SlotPC,x
                 lda   AltroDelLo
                 sta   SlotDelLo,x
                 lda   AltroDelHi
                 sta   SlotDelHi,x

:nessunaltro     stz   RiIdx                ; now read every code back in
:lp              ldx   RiIdx
                 cpx   CurSlot
                 bne   :nonmio
                 brl   :prossimo
:nonmio          lda   SlotStat,x
                 bne   :vivo
                 brl   :prossimo
:vivo            lda   SlotNum,x            ; a second copy of the disk screen
                 cmp   MioNum               ; script is the one that was saved
                 bne   :altro               ; in its menu loop: it must not
                 lda   SlotWhere,x          ; come back to life
                 bne   :altro
                 lda   #MORTO
                 sta   SlotStat,x
                 brl   :prossimo
:altro           lda   SlotWhere,x
                 beq   :dalpool
                 lda   #MORTO               ; room and object scripts go
                 sta   SlotStat,x
                 bra   :prossimo

:dalpool         lda   SlotNum,x
                 sta   ScrNo
                 cmp   NumScr
                 bcs   :buttalo
                 asl   a
                 tax
                 lda   ScrOffs,x
                 sta   ScrOff
                 cmp   #$FFFF
                 beq   :buttalo
                 ora   #0
                 beq   :buttalo
                 ldx   ScrNo
                 sep   #$20
                 mx    %10
                 lda   ScrRoom,x
                 sta   ScrRm
                 rep   #$20
                 mx    %00
                 lda   ScrRm
                 and   #$00FF
                 sta   FileNo
                 lda   RiIdx
                 lsr   a
                 jsr   SlotBase
                 sta   PoolOff
                 jsr   LoadResource
                 bcs   :buttalo
                 ldx   RiIdx
                 lda   PoolOff
                 clc
                 adc   #4                   ; past the resource header
                 sta   SlotBaseT,x
                 bra   :prossimo

:buttalo         ldx   RiIdx
                 lda   #MORTO
                 sta   SlotStat,x
:prossimo        lda   RiIdx
                 clc
                 adc   #2
                 sta   RiIdx
                 cmp   #SLOTS*2
                 bcs   :basta
                 brl   :lp
:basta           rts

*=======================================================================
* SpegniAltri - stop every script except the one running
*=======================================================================
SpegniAltri      jsr   Disgela              ; what comes off the disk is not frozen
                 ldx   #0
:lp              cpx   CurSlot
                 beq   :avanti
                 lda   #MORTO
                 sta   SlotStat,x
:avanti          inx
                 inx
                 cpx   #SLOTS*2
                 bcc   :lp
                 rts

ControllaFirma   ldy   #0
                 sep   #$20
                 mx    %10
:lp              lda   Capo,y
                 cmp   Firma,y
                 bne   :no
                 iny
                 cpy   #FIRMALEN
                 bcc   :lp
                 rep   #$20
                 mx    %00
                 clc
                 rts
:no              rep   #$20
                 mx    %00
                 sec
                 rts

*=======================================================================
* The disk calls
*=======================================================================
* The file name is the slot's, in the same folder where OpenLFL found the
* game files.
PosPath          ldx   #0
:c               lda   SufSave,x
                 and   #$00FF
                 sta   PathTail,x
                 inx
                 cpx   #4
                 bcc   :c
                 lda   PosI
                 clc
                 adc   #'0'
                 sep   #$20
                 mx    %10
                 sta   PathTail+4
                 stz   PathTail+5
                 rep   #$20
                 mx    %00
                 jsr   MkPaths
                 lda   PathUsata
                 bne   :seconda
                 lda   #PathA
                 sta   PathPos
                 lda   #^PathA
                 sta   PathPos+2
                 rts
:seconda         lda   #PathB
                 sta   PathPos
                 lda   #^PathB
                 sta   PathPos+2
                 rts

ViaPos           jsr   PosPath
                 lda   PathPos
                 sta   DestroyPath
                 lda   PathPos+2
                 sta   DestroyPath+2
                 jsl   $E100A8
                 dw    DestroyGS
                 adrl  DestroyParm
                 rts                        ; if it was not there, never mind

CreaPos          jsr   PosPath
                 lda   PathPos
                 sta   CreatePath
                 lda   PathPos+2
                 sta   CreatePath+2
                 jsl   $E100A8
                 dw    CreateGS
                 adrl  CreateParm
                 rts

ApriPosW         jsr   PosPath
                 lda   PathPos
                 sta   OpenWPath
                 lda   PathPos+2
                 sta   OpenWPath+2
                 jsl   $E100A8
                 dw    OpenGS
                 adrl  OpenWParm
                 bcs   :male
                 lda   OpenWRef
                 sta   WriteRef
                 sta   ReadRef
                 sta   CloseRef
                 clc
                 rts
:male            sec
                 rts

ApriPosR         jsr   PosPath
                 lda   PathPos
                 sta   OpenPath
                 lda   PathPos+2
                 sta   OpenPath+2
                 jsl   $E100A8
                 dw    OpenGS
                 adrl  OpenParm
                 bcs   :male
                 lda   OpenRef
                 sta   ReadRef
                 sta   CloseRef
                 clc
                 rts
:male            sec
                 rts

LeggiCapo        lda   #Capo
                 sta   ReadBuf
                 lda   #^Capo
                 sta   ReadBuf+2
                 lda   #CAPOLEN
                 sta   ReadCount
                 stz   ReadCount+2
LeggiPezzo       jsl   $E100A8
                 dw    ReadGS
                 adrl  ReadParm
                 rts

ScriviPezzo      jsl   $E100A8
                 dw    WriteGS
                 adrl  WriteParm
                 rts

ChiudiPos        jsl   $E100A8
                 dw    CloseGS
                 adrl  CloseParm
                 rts

Firma            asc   'SCUMMGS3'

OpTab            anop
                 dw    hStop,hPutActor,hStartMusic,hActorRoom   ; $00
                 dw    hUnless,hDrawObject,hResB,hSetState   ; $04
                 dw    hUnless,hFaceActor,hMoveInd,hObjPrep   ; $08
                 dw    hRes,hWalkActor,hPutAtObj,hUnlessState   ; $0C
                 dw    hGetOwner,hAnimate,hPanCamera,hActorOps   ; $10
                 dw    hPrint,hActorFromPos,hRandom,hClearState   ; $14
                 dw    hGoto,hSentence,hMove,hSetBit   ; $18
                 dw    hStartSound,hClassOf,hWalkTo,hUnlessState   ; $1C
                 dw    hStopMusic,hPutActor,hSaveLoad,hGetActY   ; $20
                 dw    hRoomEgo,hDrawObject,hVarRange,hSetState   ; $24
                 dw    hUnless,hSetOwner,hAddInd,hDelayVar   ; $28
                 dw    hAssignB,hPutInRoom,hDelay,hUnlessState   ; $2C
                 dw    hBoxFlags,hGetBit,hSetCamera,hRoomOps   ; $30
                 dw    hGetDist,hFindObject,hWalkToObj,hSetState   ; $34
                 dw    hUnless,hSentence,hSub,hWaitActor   ; $38
                 dw    hStopSound,hSetElev,hWalkTo,hUnlessState   ; $3C
                 dw    hCutscene,hPutActor,hStartScript,hGetActX   ; $40
                 dw    hUnless,hDrawObject,hInc,hClearState   ; $44
                 dw    hUnless,hFaceActor,hChainScript,hObjPrep   ; $48
                 dw    hWaitSent,hWalkActor,hPutAtObj,hUnlessState   ; $4C
                 dw    hPickup,hAnimate,hFollowCam,hActorOps   ; $50
                 dw    hObjName,hActorFromPos,hGetMoving,hSetState   ; $54
                 dw    hOverride,hSentence,hAdd,hSetBit   ; $58
                 dw    hNop,hClassOf,hWalkTo,hUnlessState   ; $5C
                 dw    hCursor,hPutActor,hStopScript,hGetFacing   ; $60
                 dw    hRoomEgo,hDrawObject,hVicino,hClearState   ; $64
                 dw    hIsRunning,hSetOwner,hSubInd,hNop   ; $68
                 dw    hObjPrepOf,hPutInRoom,hNop,hUnlessState   ; $6C
                 dw    hLights,hGetCostume,hLoadRoom,hRoomOps   ; $70
                 dw    hGetDist,hFindObject,hWalkToObj,hClearState   ; $74
                 dw    hUnless,hSentence,hVerbOps,hGetBox   ; $78
                 dw    hIsSound,hSetElev,hWalkTo,hUnlessState   ; $7C
                 dw    hBreak,hPutActor,hStartMusic,hActorRoom   ; $80
                 dw    hUnless,hDrawObject,hResB,hSetState   ; $84
                 dw    hUnless,hFaceActor,hMoveInd,hObjPrep   ; $88
                 dw    hRes,hWalkActor,hPutAtObj,hUnlessState   ; $8C
                 dw    hGetOwner,hAnimate,hPanCamera,hActorOps   ; $90
                 dw    hPrint,hActorFromPos,hRandom,hClearState   ; $94
                 dw    hRestart,hSentence,hMove,hSetBit   ; $98
                 dw    hStartSound,hClassOf,hWalkTo,hUnlessState   ; $9C
                 dw    hStop,hPutActor,hSaveLoad,hGetActY   ; $A0
                 dw    hRoomEgo,hDrawObject,hVarRange,hSetState   ; $A4
                 dw    hUnless,hSetOwner,hAddInd,hDelayVar   ; $A8
                 dw    hNop,hPutInRoom,hWaitMsg,hUnlessState   ; $AC
                 dw    hBoxFlags,hGetBit,hSetCamera,hRoomOps   ; $B0
                 dw    hGetDist,hFindObject,hWalkToObj,hSetState   ; $B4
                 dw    hUnless,hSentence,hSub,hWaitActor   ; $B8
                 dw    hStopSound,hSetElev,hWalkTo,hUnlessState   ; $BC
                 dw    hEndCut,hPutActor,hStartScript,hGetActX   ; $C0
                 dw    hUnless,hDrawObject,hInc,hClearState   ; $C4
                 dw    hUnless,hFaceActor,hChainScript,hObjPrep   ; $C8
                 dw    hPseudo,hWalkActor,hPutAtObj,hUnlessState   ; $CC
                 dw    hPickup,hAnimate,hFollowCam,hActorOps   ; $D0
                 dw    hObjName,hActorFromPos,hGetMoving,hSetState   ; $D4
                 dw    hPrintEgo,hSentence,hAdd,hSetBit   ; $D8
                 dw    hNop,hClassOf,hWalkTo,hUnlessState   ; $DC
                 dw    hCursor,hPutActor,hStopScript,hGetFacing   ; $E0
                 dw    hRoomEgo,hDrawObject,hVicino,hClearState   ; $E4
                 dw    hIsRunning,hSetOwner,hSubInd,hNop   ; $E8
                 dw    hObjPrepOf,hPutInRoom,hNop,hUnlessState   ; $EC
                 dw    hLights,hGetCostume,hLoadRoom,hRoomOps   ; $F0
                 dw    hGetDist,hFindObject,hWalkToObj,hClearState   ; $F4
                 dw    hUnless,hSentence,hVerbOps,hGetBox   ; $F8
                 dw    hIsSound,hSetElev,hWalkTo,hUnlessState   ; $FC

* The EGA palette: its values 0, 85, 170 and 255 become 0, 5, 10 and 15
* on the IIGS with nothing lost.
EgaPal           dw    $0000,$000A,$00A0,$00AA
                 dw    $0A00,$0A0A,$0A50,$0AAA
                 dw    $0555,$055F,$05F5,$05FF
                 dw    $0F55,$0F5F,$0FF5,$0FFF

*=======================================================================
MyID             ds    2
DPHandle         ds    4
DPAddr           ds    2
TmpHandle        ds    4
BlockLo          ds    2
BlockHi          ds    2
PixBase          ds    2
RetAddr          ds    2
Attr             ds    2
Size             ds    4

FileNo           ds    2
RawLen           ds    2
IdxV1            ds    2      ; 00.LFL is a SCUMM V1 index
InCarico         ds    2      ; 1 while the black "Loading..." is up
IsZak            ds    2      ; the game is Zak McKracken
ScrVerbi         ds    2      ; script that rebuilds verbs after save screen
CredVis          ds    2      ; the splash credit is on the panel
CredTick         ds    2      ; frames since it was last painted
IdxPos           ds    2
TabN             ds    2
TabMax           ds    2
TabRoom          ds    2
TabOffs          ds    2
DecN             ds    2
NumObj           ds    2
NumCos           ds    2
NumScr           ds    2
NumSnd           ds    2

CurRoom          ds    2
ShownRoom        ds    2
ShownBad         ds    2
BadOp            ds    2
RoomW            ds    2
RoomH            ds    2
Pitch            ds    2
ScrollX          ds    2
MaxScroll        ds    2
Redraw           ds    2
ScrollDis        ds    2
TxtMax           ds    2
MsgPag           ds    2
PagLen           ds    2
CamChi           ds    2
CamChi2          ds    2
CamChi3          ds    2
CamQuale         ds    2
SlotUcciso       ds    2      ; the script that ordered the pan
SlotFuori        ds    2      ; the running slot was killed from under it
TastoQ           ds    2      ; the key pressed
DiscoCmd         ds    2      ; what the game asks the disk
DiscoIdx         ds    2
PosI             ds    2      ; the slot being worked on
PathPos          ds    4
PathUsata        ds    2      ; which of the two paths worked
SfOn             ds    2
SfDPHandle       ds    4
SfDPAddr         ds    2
SfErr            ds    2
HexVal           ds    2
InkX             ds    2
InkY             ds    2
InkX0            ds    2
InkCol           ds    2
BitN             ds    2
Capo             ds    CAPOLEN
CutRoom          ds    2      ; the room before a cutscene
CutCam           ds    2
CutLiv           ds    2      ; nested cutscene() count; ESC must not quit
PadreCd          ds    2      ; walking an object's parent chain
PadreNo          ds    2
PadreMask        ds    2
PadreLen         ds    2
ClipOn           ds    2      ; draw only inside the rectangle
ColFuori         ds    2      ; this column is outside it altogether
ClipX1           ds    2
ClipX2           ds    2
ClipY1           ds    2
ClipY2           ds    2
ClipQui          ds    2      ; DecodeRLE: clipped after all (0: the piece holds it)
OcOk             ds    2      ; and given
OcBase           ds    4
OcRoom           ds    2
OcEnd            ds    2      ; entries in use, times 16
OcUsed           ds    2      ; bytes in use
OcSize           ds    2
OcRow            ds    2
OcRighe          ds    2
OcDir            ds    2
OcPari           ds    2
OcTab            ds    {OCMAX}*16
RunNow           ds    2      ; pixels left in a fast RLE/cel run
CelLit           ds    2      ; bit 3 of lights: 0 = grey costumes
CopiaCP          ds    CPROVA               ; CacheProva: the screen words it changes
SlamOn           ds    2      ; SlamStanza has its bank $01 rows and its code
SlamSv           ds    2      ; the real stack, while S walks the screen
SlamS            ds    2      ; where the slam stack has got to
SlamErr          ds    2
SpecialeOra      ds    2      ; a special doSentence verb
NestSlot         ds    2      ; the slot to run here and now
NestLiv          ds    2      ; how deep the nesting has gone
NestNum          ds    2      ; which script the caller was
NestWhere        ds    2      ; and where his code lived
MioNum           ds    2      ; the disk screen's own slot,
MioWhere         ds    2      ; put aside while the file is read
MioPC            ds    2
MioBase          ds    2
MioDelLo         ds    2
MioDelHi         ds    2
AltroNum         ds    2      ; and what the file had in it
AltroStat        ds    2
AltroWhere       ds    2
AltroPC          ds    2
AltroDelLo       ds    2
AltroDelHi       ds    2
RiIdx            ds    2      ; the slot being read back in
UserSt           ds    2      ; the high half of cursorCommand
UserIface        ds    2      ; sentence, inventory, verbs
InvOff           ds    2      ; the first object shown
InvQuanti        ds    2      ; how many were counted drawing
InvTot           ds    2
FrecciaY         ds    2
FrecciaVerso     ds    2
FrecciaR         ds    2
FrecciaN         ds    2
FrecciaM         ds    2
FrecciaP         ds    2
FrecciaX0        ds    2
FrecciaI         ds    2
DiscoAperto      ds    2      ; the disk screen is open
LuceA            ds    2      ; the numbers from lights()
LuceB            ds    2
TorciaW          ds    2      ; the flashlight cone, in pixels
TorciaH          ds    2
TorMezzaW        ds    2
TorMezzaH        ds    2
TorOn            ds    2
TorAOk           ds    2      ; TorAX/TorAY hold the beam laid in zpPix
TorAX            ds    2      ; (room pixels and rows)
TorAY            ds    2
TorNX            ds    2
TorNY            ds    2
TorT             ds    2
TorH             ds    2
SfR              ds    2      ; ScuroFuori
SfFine           ds    2
SfX1             ds    2
SfX2             ds    2
SfL              ds    2
SfRr             ds    2
SfBase           ds    2
SfE              ds    2
SfE2             ds    2
TorX1            ds    2
TorX2            ds    2
TorY1            ds    2
TorY2            ds    2
BuioY            ds    2
BuioL            ds    2
BuioR            ds    2
BuioSm           ds    2
BuioOn           ds    2      ; the room is dark
FineCopia        ds    2
DistQ            ds    2      ; the x difference, while y is measured
BuioStato        ds    2      ; how it was lit last time
DaComporre       ds    2      ; the room is decoded but not composed
Scia             ds    2      ; the dream girl has left copies behind her
DbgIdx           ds    2      ; the slot the debug line is at
DbgObjN          ds    2      ; room object count while listing lit ones
MaskSrc          ds    2      ; where the room's own mask begins
MascLen          ds    2      ; bytes in one mask plane for this room
Masc0Room        ds    2      ; the room whose clean mask zpMask0 holds
MascC1           ds    2      ; first and last byte column of the piece
MascNb           ds    2
MascY            ds    2
MascRett         ds    2      ; RidisegnaRett also stamps object masks
Alive            ds    2
Tick             ds    4
LastTick         ds    2
Elapsed          ds    2
EnterOff         ds    2
DirtyX           ds    2
DirtyY           ds    2
DirtyR           ds    2                    ; right edge
DirtyB           ds    2                    ; bottom edge
DirtyN           ds    2                    ; how many dirty rectangles
DirtyI           ds    2
DirtyXs          ds    8
DirtyYs          ds    8
DirtyRs          ds    8
DirtyBs          ds    8

ObjConfine       ds    2                    ; the pictures end here
CalcA            ds    2
CalcB            ds    2
ConfN            ds    2
ConfI            ds    2

MvnS             ds    2                    ; the block move's row
MvnD             ds    2
MvnC             ds    2
MvnX             ds    2
MvnRip           ds    2
MvnSrcB          ds    2
MvnDstB          ds    2
MvnPtrS          ds    2
MvnPtrD          ds    2
SrcBase          ds    2
AnimSeen         ds    64
MvnN             ds    2
MvnI             ds    2

PC               ds    2
Op               ds    2
Esito            ds    2
CurSlot          ds    2
SlotIdx          ds    2
SlotIdx2         ds    2
CamCur           ds    2
CamDest          ds    2
CamMode          ds    2
CamFollow        ds    2
CamGo            ds    2
CutCursor        ds    2
CutIface         ds    2      ; panel bits saved across a cutscene
DbgOn            ds    2
SempreCompone    ds    2      ; F key: compose the whole room every frame
RndSeed          ds    2
RndX             ds    2
RndN             ds    2
AccLo            ds    2
AccHi            ds    2
ShLo             ds    2
ShHi             ds    2
AggX             ds    2
AggY             ds    2
AggR             ds    2
AggB             ds    2
AggNum           ds    2
AggLen           ds    2
AggIdx           ds    2
GeoOn            ds    2
NoFast           ds    2      ; test switch: 1 = the fast paths are off
GeoFull          ds    2
GeoN             ds    2
GeoId            ds    GEOMAX*2
GeoX             ds    GEOMAX*2
GeoY             ds    GEOMAX*2
GeoH             ds    GEOMAX*2
GeoW             ds    GEOMAX*2
DecFrame         ds    2
LimbExtra        ds    2
AnimArg          ds    2
AnimDir          ds    2
AnimChore        ds    2
DefTalk          ds    2
MsgColor         ds    2
MirrorOn         ds    2
MsgFondo         ds    2
VerbLast         ds    2
MsgDopo          ds    2
BoxOff           ds    2
NumBox           ds    2
BoxLockOk        ds    2                    ; 1: locked+walk, 2: locked only
BoxFlag          ds    2                    ; the box's own flag byte
BoxSlack         ds    2                    ; 1: one cell of slack, 0: exact
ClasseChiesta    ds    2                    ; classOf: the classes asked for
DistIdxVero      ds    2                    ; getDist: ActIdx, to be put back
PseudoVera       ds    2                    ; pseudoRoom: the real room
MappaStanze      ds    128                  ; room 128..255 -> the real one
BoxPtr           ds    2
BoxUy            ds    2
BoxLy            ds    2
BoxUlx           ds    2
BoxUrx           ds    2
BoxLlx           ds    2
BoxLrx           ds    2
BoxSx            ds    2
BoxDx            ds    2
BoxDy            ds    2
BoxDd            ds    2
BoxQx            ds    2
BoxQy            ds    2
BoxQyOld         ds    2
BoxSave          ds    2
BoxCx            ds    2
BoxCy            ds    2
BoxNx            ds    2
BoxNy            ds    2
BoxDist          ds    2
BoxBest          ds    2
BoxI             ds    2
BoxTmp           ds    2
BoxTmp2          ds    2
BoxScelta        ds    2
BoxDa            ds    2
BoxA             ds    2
BoxMat           ds    2
BoxProx          ds    2
TappaPx          ds    2      ; ProssimaTappa: the point one step into the next box
TappaPy          ds    2
TappaGiri        ds    2      ; boxes crossed without moving, this call
EgoObj           ds    2
EgoStanza        ds    2
EgoAndX          ds    2
EgoAndY          ds    2
MulA             ds    2
MulB             ds    2
ProdLo           ds    2
ProdHi           ds    2
DivB             ds    2
DivQ             ds    2
DivR             ds    2
SetLimb          ds    2
WalkDX           ds    2
WalkDY           ds    2
WalkAX           ds    2
WalkAY           ds    2
WalkSX           ds    2
WalkSY           ds    2
ActDirty         ds    2
ActTutti         ds    2
ActSporco        ds    {25}*2
ActOrd           ds    {25}*2
ActNOrd          ds    2
DrawSoloSporco   ds    2
OrdI             ds    2
OrdJ             ds    2
OrdAct           ds    2
OrdY             ds    2
OrdTmp           ds    2
ActScan          ds    2
TmpAct           ds    2
EspandiN         ds    2
FillCol          ds    2
CelMbit          ds    2
CelMcol          ds    2
SprX1            ds    2
SprY1            ds    2
SprX2            ds    2
SprY2            ds    2
OvrPC            ds    2
OvrSlot          ds    2
ScrNo            ds    2
ScrOff           ds    2
ScrRm            ds    2
PoolOff          ds    2
DestVar          ds    2
RangeN           ds    2
CmpA             ds    2
CmpB             ds    2
TmpW             ds    2
DelLo            ds    2
DelHi            ds    2
ObjNo            ds    2
StBit            ds    2
BitBase          ds    2
BitNo            ds    2
BitVal           ds    2
BitMask          ds    2
ActNo            ds    2
ActArg           ds    2
ActArg2          ds    2
ActSub           ds    2
RoomA            ds    2
RoomB            ds    2

SrcOff           ds    2
SrcIdx           ds    2
DstX             ds    2
DstY             ds    2
BlkW             ds    2
BlkH             ds    2
ColX             ds    2
ColByte          ds    2
PixOff           ds    2
Riga             ds    2
RunLen           ds    2
RunByte          ds    2
ColLo            ds    2
ColHi            ds    2
Dither           ds    2
Dispari          ds    2
NumRoomObj       ds    2
ObjTabLen        ds    2
ObjIdx           ds    2
ObjImg           ds    2
ObjCode          ds    2

SrcRow           ds    2
DstRow           ds    2
FineRiga         ds    2
FillStart        ds    2
FillEnd          ds    2
DecVal           ds    2
DecHun           ds    2
DecTen           ds    2
MsgLen           ds    2
MsgKeep          ds    2      ; the last print ended with code 2
MsgDa            ds    2      ; where this print's own letters begin
MsgNew           ds    2
MsgTimer         ds    2
MsgText          ds    {240}+2
MsgPrev          ds    {240}+2
ChTmp            ds    2
TxtCol           ds    2
TxtX             ds    2
TxtY             ds    2
StrIdx           ds    2
NibIdx           ds    2
Byte0            ds    2
Byte1            ds    2
FontIdx          ds    2
Riga8            ds    2
Conta8           ds    2
TxtOff           ds    2
EspTab           ds    32

VerbId           ds    {16}*2
VerbX            ds    {16}*2
VerbY            ds    {16}*2
VerbW            ds    {16}*2
VerbOn           ds    {16}*2
VerbName         ds    {16}*VERBNAME
VerbsDirty       ds    2
VerbIdx          ds    2
VerbXT           ds    2
VerbYT           ds    2
VerbCmd          ds    2
VerbHover        ds    2                    ; the verb under the pointer, plus one
VerbHoverLast    ds    2
SentHotLast      ds    2
InvHotLast       ds    2
HoverNow         ds    2
BestArea         ds    2
PtoX             ds    2                    ; the point to look for a verb at
PtoY             ds    2
MouA             ds    4                    ; the pointer one pass ago
MouB             ds    4                    ; and two (SottoIlPuntatore)
PunMin           ds    4                    ; the box around the three places
PunMax           ds    4
PuntoMou         ds    4                    ; where the IIGS writes the pointer
TmpW2            ds    2
NameLen          ds    2

SentVerb         ds    {6}*2
SentObjA         ds    {6}*2
SentObjB         ds    {6}*2
SentN            ds    2

MouseX           ds    2
MouseY           ds    2
FindX            ds    2
FindY            ds    2
HitId            ds    2
HitW             ds    2
ObjFound         ds    2
ObjCd            ds    2
VerbWanted       ds    2
VerbOff          ds    2
SentBT           ds    2
CopyLen          ds    2
DestLo           ds    2
DestHi           ds    2
DestMax          ds    2
ClipX            ds    2
ColScr           ds    2
ColRoom          ds    2
ByteCount        ds    2
NameBase         ds    2
ObjImgOff        ds    2
ObjWant          ds    2
ChainCd          ds    2
ParState         ds    2
ParIdx           ds    2
DrawObj          ds    2
DrawX            ds    2
DrawY            ds    2
RectX            ds    2
RectY            ds    2
RectW            ds    2
RectH            ds    2
ScanIdx          ds    2
ScanObj          ds    2
ActIdx           ds    2
AnimNo           ds    2
AnimPtr          ds    2
NAnim            ds    2
CmdOff           ds    2
LimbMask         ds    2
LimbNo           ds    2
LimbJ            ds    2
LimbCmd          ds    2
FramePtr         ds    2
CelPtr           ds    2
CelSrc           ds    2
CelW             ds    2
CelH             ds    2
CelX             ds    2
CelY             ds    2
CelCol           ds    2
CelRow           ds    2
CelPx            ds    2
CelRun           ds    2
CelColor         ds    2
CelSkip          ds    2      ; 1 = this run is the file's colour 0

* PaintCelDue: two columns of the cel as lists of runs, the second one
* RUNUNO bytes along. A column is at most 100 rows, so it can hold at
* most that many runs; 128 leaves room for the stop at the end.
RUNUNO           =     256
RunCol           ds    {RUNUNO}*2    ; the colour, $FFFF for transparent
RunEnd           ds    {RUNUNO}*2    ; the row the run stops before
PaintUno         ds    2      ; a test forcing the old per-pixel path
HMax             ds    2      ; rows of the room that are on screen
StreamCol        ds    2      ; which column of the file comes next
SolaPrima        ds    2      ; the first column cannot be paired
XA               ds    2
XB               ds    2
SingX            ds    2
ListaOff         ds    2
ListaSx          ds    2
ListaDx          ds    2
IdxSx            ds    2
IdxDx            ds    2
RunIdx           ds    2
RigaCol          ds    2
RigaMrg          ds    2
CodMsg           ds    2
DecPot           ds    2
DecFatto         ds    2
FineIdx          ds    2
RigaIdx          ds    2
CasoPair         ds    2
SxVuoto          ds    2
DxVuoto          ds    2
RigaDa           ds    2
RigaLo           ds    2
RigaHi           ds    2
CelPal           ds    32     ; the sixteen file colours, ready to paint
RigaY            ds    2
FineSx           ds    2
FineDx           ds    2
FineMrg          ds    2
ContaR           ds    2
ColSx            ds    2
ColDx            ds    2
ValPair          ds    2
ValSx            ds    2
ValDx            ds    2
PairX            ds    2
PairOff          ds    2
PairMcol         ds    2
PairBits         ds    2
BitSx            ds    2
BitDx            ds    2
HatClip          ds    2      ; Zak costume 31: 18x22 flying hat (HatRowSkip)
HatPal6          ds    2      ; saved DrawPal[6] while painting the hat
TvSoftMask       ds    2      ; Zak room 2 TV: punch mask in glass only
TvColOk          ds    2      ; this column is inside the glass
TvSoftX1         ds    2
TvSoftX2         ds    2
TvSoftY1         ds    2
TvSoftY2         ds    2
SoftY            ds    2      ; scanline while punching TV mask
SkipCloud8       ds    2      ; Zak room 49: object colour 8 = transparent
RigaX            ds    2      ; the row inside the block, counted in words
RigaXF           ds    2
FineTratto       ds    2
FatteOra         ds    2
XMove            ds    2
YMove            ds    2
CostWant         ds    2
CostSlot         ds    2
CostOff          ds    2
CostNext         ds    2
CostNum          ds    {6}*2
ActRoom          ds    {25}*2
ActX             ds    {25}*2
ActY             ds    {25}*2
ActElev          ds    {25}*2
ActCost          ds    {25}*2
ActFace          ds    {25}*2
ActFrame         ds    {25}*2
ActSnd           ds    {25}*2
ActSndCnt        ds    {25}*2
ActVis           ds    {25}*2
ActTalk          ds    {25}*2
ActPal           ds    {25}*16            ; actorOps Color remap
DrawPal          ds    16                 ; that table, ready to draw with
ActDstX          ds    {25}*2
ActDstY          ds    {25}*2
ActMoving        ds    {25}*2
ActErr           ds    {25}*2
ActOldX          ds    {25}*2
ActOldY          ds    {25}*2
ActStuck         ds    {25}*2     ; frames spent walking without moving
ActBX1           ds    {25}*2
ActBY1           ds    {25}*2
ActBX2           ds    {25}*2
ActBY2           ds    {25}*2
ActBox           ds    {25}*2
ActBoxFin        ds    {25}*2
ActFinX          ds    {25}*2
ActFinY          ds    {25}*2
ActUltima        ds    {25}*2
CostPos          ds    {25}*32
CostStart        ds    {25}*32
CostEnd          ds    {25}*32
CostFrm          ds    {25}*32
CostStop         ds    {25}*2
RigaScr          ds    2
ContaB           ds    2
SentSub          ds    2

DitLo            ds    {128}*2             ; a word apart, so the row index
DitHi            ds    {128}*2             ; serves for RowOff as well
RowOff           ds    {128}*2
MaskRow          ds    {128}*2              ; the same table, for the mask
ActName          ds    {25}*16              ; what the characters are called
InvObj           ds    {80}*2               ; what is being carried
InvPos           ds    {80}*2               ; where its description sits
InvLen           ds    {80}*2               ; and how long it is
InvTop           ds    2                    ; first free byte of the arena
ToltoNo          ds    2
ToltoPos         ds    2
ToltoLen         ds    2
ToltoSrc         ds    2
ToltoDst         ds    2
ToltoByte        ds    2
InvIdx           ds    2                    ; room they were found in
InvVisti         ds    2
InvQuale         ds    2
NomeChi          ds    2
NomeNuovo        ds    2
NomeSlot         ds    2
NomiObj          ds    NNOMI*2
NomiBuf          ds    NNOMI*24
NomeOff          ds    2
ObjDove          ds    2
ObjBaseT         ds    2
CopiaQ           ds    2
CopiaDst         ds    2
CopiaByte        ds    2
NameBase2        ds    2
SentLast         ds    2
ChiParla         ds    2
ParlaOra         ds    2
DistA            ds    2
DistB            ds    2
DistX1           ds    2
DistY1           ds    2
DistRB           ds    2      ; which room the second one is in
PosX             ds    2
PosY             ds    2
SentHot          ds    2
InvHot           ds    2
InvHotT          ds    2
MouseSave        ds    2
PanDirty         ds    2
TickAcc          ds    2
FrameDue         ds    2      ; RunScripts: a game frame is due this pass
SlotPausa        ds    SLOTS*2   ; the slot stopped at a breakHere
CercaX           ds    2
CercaY           ds    2
VicinoChi        ds    2
VicinoQ          ds    2
VicinoIdx        ds    2
PassoT           ds    2
InvDirty         ds    2
MaskPitch        ds    2
MascAtt          ds    2                    ; the mask of the box he stands on
ActMasc          ds    {NACT}*2             ; the last mask each one really had
CelRy            ds    2                    ; the pixel's row inside the room
CelVis           ds    2
TxtYCache        ds    2
TxtRowBase       ds    2
MskX             ds    2
MskEnd           ds    2
MskY             ds    2
MskOff           ds    2
MskRun           ds    2
MskRep           ds    2
MskData          ds    2

Vars             ds    {256}*2
BitVars          ds    512
ObjFlag          ds    {800}
ScrRoom          ds    {256}
ScrOffs          ds    {256}*2
CosRoom          ds    {64}
CosOffs          ds    {64}*2
SndRoom          ds    {128}
SndOffs          ds    {128}*2
SndOn            ds    2
SfxOn            ds    2
SndErr           ds    2
SfxErr           ds    2
SndTried         ds    2
SndPlays         ds    2
SndDP            ds    2
PlayingId        ds    2
SndWant          ds    2
SndWaitT         ds    2
MusFinta         ds    2      ; no score playing: the timer counts seconds
MusFintaT        ds    2      ; ticks towards the next second
SndWaitId        ds    2
SndLen           ds    2
SndLoop          ds    2
SfxPlayLo        ds    2
SfxPlayHi        ds    2
SfxHave          ds    2
SndBank          ds    2
SndPage          ds    2
SndVol           ds    2
SfxLvl           ds    2
GameDP           ds    2
MusReady         ds    2
MusOn            ds    2
MusId            ds    2
MusWant          ds    2
MusClock         ds    2
MusLoop          ds    2
MusTLen          ds    2
MusTmp           ds    2
MusPage          ds    2
MusPlayLo        ds    2
MusPlayHi        ds    2
MusEgoLast       ds    2
MusPend          ds    2
MusBurst         ds    2
MusFreq          ds    2
MusWSize         ds    2
MusOsc           ds    2
MusCh            ds    2
MusMute          ds    2
ZmOn             ds    2      ; a ZMUS file is loaded: sounds go through it
ZmCur            ds    2      ; the sound playing (0 = none)
ZmNext           ds    2      ; the sound waiting to start once it is done
ZmWait           ds    2      ; frames to the next event (signed)
ZmPtr            ds    2      ; the next event, in the events buffer
ZmLoopT          ds    2      ; $FFFF = plays once
ZmLoopOff        ds    2      ; where the loop starts
ZmCtl            ds    2
ZmFo             ds    2
ZmBurst          ds    2
ZmTmp            ds    2
ZmId             ds    2
ZmY              ds    2
ZmNew            ds    2
ZmOld            ds    2
ZmPrN            ds    2
ZmPrX            ds    2
ZmPrC            ds    2
ZmReN            ds    2
ZmStepN          ds    2
ZmKindN          ds    2
ZmX              ds    2
ZmRun            ds    8      ; per voice: the oscillator is going
ZmStep           ds    8      ; per voice: its volume step
ZmKind           ds    8      ; per voice: which wave it has
MusLvl           ds    2
MusEvTick        ds    2
VolTmp           ds    2
CometHold        ds    2
RampOn           ds    2
RampV            ds    2
RampStep         ds    2
RampFin          ds    2
RampLast         ds    2
MusOneShot       ds    2
MusSlot          ds    2
MusLoadDuck      ds    2
MusCatch         ds    2
MusN             ds    8
MusPtr           ds    8
MusEnd           ds    8
MusLastPg        ds    8

SlotMax          ds    2
SlotFail         ds    2
SlotNum          ds    SLOTS*2
SlotStat         ds    SLOTS*2
SlotWhere        ds    SLOTS*2
SlotPC           ds    SLOTS*2
SlotBaseT        ds    SLOTS*2
SlotDelLo        ds    SLOTS*2
SlotDelHi        ds    SLOTS*2

EventRec
EvtWhat          ds    2
EvtMessage       ds    4
EvtWhen          ds    4
EvtWhere         ds    4
EvtModifiers     ds    2

                 put   fontdata

