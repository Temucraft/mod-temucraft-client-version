-- Temucraft login music at the game's own loudness. The login, character select and character create screens play
-- retail tracks (GlueParent.lua TemucraftMusicTracks, vx_vars_init.lua vx_screen_listing) that are mastered much
-- louder than 3.3.5's music; _tools/normalize_glue_music.py made quiet copies (-18.3 LUFS, what the in-game music is
-- heard at). The copies have their own paths (Sound\Music\Temucraft\Glue\<the original name>), so the zones that
-- play the same tracks keep the originals.
-- This file ships in Data\patch-0.MPQ WITH the quiet copies, not in patch-^ (build_mpq.py GLUE_FILES_ELSEWHERE; the
-- GlueXML.toc of patch-^ lists it): without patch-0 it isn't there and the screens play the originals as before.
-- It turns every original path into its quiet copy: in TemucraftMusicTracks, and for PlayMusic itself (vx_vars_init
-- keeps its list in a local table, and patch-~ / patch-enUS-C, which hold those files, rank above patch-^).
-- Made by _tools/client-fixes-2026-12-01/build_glue_music.py from the 44 tracks of that run.
TEMUCRAFT_QUIET_GLUE_MUSIC = {
	["sound\\music\\battleforazeroth\\mus_80_beforethestorm_maintitle.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_80_beforethestorm_maintitle.mp3",
	["sound\\music\\battleforazeroth\\mus_80_event_teldrassil_darnassusintro_h.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_80_event_teldrassil_darnassusintro_h.mp3",
	["sound\\music\\battleforazeroth\\mus_80_maghar_a.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_80_maghar_a.mp3",
	["sound\\music\\battleforazeroth\\mus_83_boralus_extended.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_83_boralus_extended.mp3",
	["sound\\music\\battleforazeroth\\mus_83_mechagnome_alliedrace_a.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_83_mechagnome_alliedrace_a.mp3",
	["sound\\music\\battleforazeroth\\mus_83_vulpera_alliedrace_a.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_83_vulpera_alliedrace_a.mp3",
	["sound\\music\\cataclysm\\mus_darkironforge_gu01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_darkironforge_gu01.mp3",
	["sound\\music\\cataclysm\\mus_gilneasevent_e04.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_gilneasevent_e04.mp3",
	["sound\\music\\cataclysm\\mus_orgrimmarlegacy_gu01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_orgrimmarlegacy_gu01.mp3",
	["sound\\music\\cataclysm\\mus_shattering_uu01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_shattering_uu01.mp3",
	["sound\\music\\cataclysm\\mus_thunderbluff_gu03.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_thunderbluff_gu03.mp3",
	["sound\\music\\citymusic\\darnassus\\druid grove.mp3"] = "Sound\\Music\\Temucraft\\Glue\\druid grove.mp3",
	["sound\\music\\citymusic\\gnomeragon\\gnomeragon01-zone.mp3"] = "Sound\\Music\\Temucraft\\Glue\\gnomeragon01-zone.mp3",
	["sound\\music\\citymusic\\ironforge\\ironforge intro.mp3"] = "Sound\\Music\\Temucraft\\Glue\\ironforge intro.mp3",
	["sound\\music\\citymusic\\ironforge\\ironforge walking 02.mp3"] = "Sound\\Music\\Temucraft\\Glue\\ironforge walking 02.mp3",
	["sound\\music\\citymusic\\kezan\\muz_goblin_castaways.mp3"] = "Sound\\Music\\Temucraft\\Glue\\muz_goblin_castaways.mp3",
	["sound\\music\\citymusic\\stormwind\\stormwind01-moment.mp3"] = "Sound\\Music\\Temucraft\\Glue\\stormwind01-moment.mp3",
	["sound\\music\\citymusic\\stormwind\\stormwind03-moment.mp3"] = "Sound\\Music\\Temucraft\\Glue\\stormwind03-moment.mp3",
	["sound\\music\\citymusic\\undercity\\undercity02-zone.mp3"] = "Sound\\Music\\Temucraft\\Glue\\undercity02-zone.mp3",
	["sound\\music\\citymusic\\undercity\\undercity03-zone.mp3"] = "Sound\\Music\\Temucraft\\Glue\\undercity03-zone.mp3",
	["sound\\music\\draenor\\mus_60_asiegeofworlds_maintitle.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_60_asiegeofworlds_maintitle.mp3",
	["sound\\music\\dragonflight\\dragonflight_login_screen_music.mp3"] = "Sound\\Music\\Temucraft\\Glue\\Dragonflight_Login_Screen_Music.mp3",
	["sound\\music\\dragonflight\\mus_101_ebyssian_earthwarder_h.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_101_ebyssian_earthwarder_h.mp3",
	["sound\\music\\gluescreenmusic\\bc_main_theme.mp3"] = "Sound\\Music\\Temucraft\\Glue\\bc_main_theme.mp3",
	["sound\\music\\gluescreenmusic\\wotlk_main_title.mp3"] = "Sound\\Music\\Temucraft\\Glue\\WotLK_main_title.mp3",
	["sound\\music\\gluescreenmusic\\wow_main_theme.mp3"] = "Sound\\Music\\Temucraft\\Glue\\wow_main_theme.mp3",
	["sound\\music\\legion\\mus_70_demonhunterpt1_b.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_70_demonhunterpt1_b.mp3",
	["sound\\music\\legion\\mus_70_kingdomswillburn_maintitle.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_70_kingdomswillburn_maintitle.mp3",
	["sound\\music\\legion\\mus_70_suramar_pt1_h.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_70_suramar_pt1_h.mp3",
	["sound\\music\\legion\\mus_735_alliedrace_lightforgeddraenei_vindicaar_01_02.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_735_alliedrace_lightforgeddraenei_vindicaar_01_02.mp3",
	["sound\\music\\legion\\mus_735_alliedrace_voidelf_01_01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_735_alliedrace_voidelf_01_01.mp3",
	["sound\\music\\mus_80_zuldazar_dazaralor_intro.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_80_zuldazar_dazaralor_intro.mp3",
	["sound\\music\\pandaria\\mus_50_bamboo_hero_01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_50_bamboo_hero_01.mp3",
	["sound\\music\\pandaria\\mus_50_heartofpandaria_01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_50_heartofpandaria_01.mp3",
	["sound\\music\\pandaria\\mus_54_forthepandarenalliance_a_02.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_54_forthepandarenalliance_a_02.mp3",
	["sound\\music\\shadowlands\\mus_90_rtc_acc_alliance.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_90_rtc_acc_alliance.mp3",
	["sound\\music\\shadowlands\\mus_90_rtc_acc_horde.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_90_rtc_acc_horde.mp3",
	["sound\\music\\shadowlands\\mus_90_throughtheroofoftheworld_maintitle.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_90_throughtheroofoftheworld_maintitle.mp3",
	["sound\\music\\shadowlands\\mus_91_huln_highmountain_h.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_91_huln_highmountain_h.mp3",
	["sound\\music\\warwithin\\mus_110_thewarwithin_maintitle.mp3"] = "Sound\\Music\\Temucraft\\Glue\\mus_110_thewarwithin_maintitle.mp3",
	["sound\\music\\wow_a_call_to_arms.mp3"] = "Sound\\Music\\Temucraft\\Glue\\wow_a_call_to_arms.mp3",
	["sound\\music\\zonemusic\\azuremyst\\ai_exodarintro01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\ai_exodarintro01.mp3",
	["sound\\music\\zonemusic\\ebon hold\\eh_assaultuni01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\eh_assaultuni01.mp3",
	["sound\\music\\zonemusic\\eversong\\es_silvermoonintro01.mp3"] = "Sound\\Music\\Temucraft\\Glue\\es_silvermoonintro01.mp3",
};

TemucraftGlueMusicLogic = {};
local L = TemucraftGlueMusicLogic;

-- the quiet copy of a music path (any case, / or \), or the path itself
function L.Quiet(path)
	if ( type(path) ~= "string" ) then return path; end
	return TEMUCRAFT_QUIET_GLUE_MUSIC[string.lower((string.gsub(path, "/", "\\")))] or path;
end

-- env: the glue screens' globals. TemucraftMusicTracks points at the quiet copies, PlayMusic plays them for any
-- original path (once; a second call changes nothing)
function L.Apply(env)
	if ( type(env.TemucraftMusicTracks) == "table" ) then
		for key, path in pairs(env.TemucraftMusicTracks) do env.TemucraftMusicTracks[key] = L.Quiet(path); end
	end
	if ( type(env.PlayMusic) == "function" and not env.TemucraftGlueMusic_Wrapped ) then
		local play = env.PlayMusic;
		env.PlayMusic = function(path, ...) return play(L.Quiet(path), ...); end
		env.TemucraftGlueMusic_Wrapped = true;
	end
end

L.Apply(_G or getfenv(0));
