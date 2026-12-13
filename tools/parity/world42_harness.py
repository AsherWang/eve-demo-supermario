"""CPU entry prelude; uses actual integrated dispatch without replacements."""
PRELUDE='''
eve_init <- function() {};eve_update <- function(dt) {};
eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld42Assets();
PARITY_MOVIE_ENABLED=false;
'''
