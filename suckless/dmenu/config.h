/* See LICENSE file for copyright and license details. */
/* Default settings; can be overriden by command line. */

static int topbar = 1;                      /* -b  option; if 0, dmenu appears at bottom     */
static const unsigned int menuwidth = 720;  /* centered window width in pixels */
static const int lineheight = 34;           /* minimum row height in pixels */
static const unsigned int borderwidth = 1;  /* border pixel of the window */
static const char bordercolor[] = "#545458";
/* -fn option overrides fonts[0]; default X11 font or font set */
static const char *fonts[] = {
	"SF Pro Text:medium:pixelsize=15:antialias=true",
	"Symbols Nerd Font Mono:pixelsize=16:antialias=true",
	"JoyPixels:pixelsize=15:antialias=true:autohint=true",
};
static const char *prompt      = NULL;      /* -p  option; prompt to the left of input field */
static const char *colors[SchemeLast][2] = {
	/*     fg         bg       */
	[SchemeNorm] = { "#EBEBF5", "#1E1E1E" },
	[SchemeSel] = { "#FFFFFF", "#0A84FF" },
	[SchemeOut] = { "#000000", "#00ffff" },
};
/* -l option; if nonzero, dmenu uses vertical list with given number of lines */
static unsigned int lines      = 0;

/*
 * Characters not considered part of a word while deleting words
 * for example: " /?\"&[]"
 */
static const char worddelimiters[] = " ";
