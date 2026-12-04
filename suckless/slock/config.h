/* user and group to drop privileges to */
static const char *user  = "nobody";
static const char *group = "nobody";
/* clock: strftime formats, font and text color per state (INIT, INPUT, FAILED) */
static const char *timeformat = "%H:%M";
static const char *dateformat = "%A, %d %B";
static const float textsize = 96.0;
static const char *textfamily = "sans-serif";
static const double textrgb[][3] = {
	{ 1.0, 1.0, 1.0 },
	{ 0.04, 0.52, 1.0 },
	{ 1.0, 0.27, 0.23 },
};

static const char *colorname[NUMCOLS] = {
	[INIT] =   "#1c1c1e",     /* after initialization */
	[INPUT] =  "#005577",   /* during input */
	[FAILED] = "#CC3333",   /* wrong password */
};

/* treat a cleared input like a wrong password (color) */
static const int failonclear = 1;

/* must be readable by the user above, not under a private home */
static const char *background_image = "/usr/local/share/slock/lock.png";
