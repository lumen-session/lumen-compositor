// Windows for glass.sh: one-pixel stripes on the root and, over them, ARGB windows
// with transparent shadow margins as GTK draws them. Prints their ids and waits.
#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <stdio.h>
#include <unistd.h>

static Display *dpy;
static XVisualInfo argb;

#define TINT 0x40000000UL        // black at a quarter: stripes show through

static void set(Window w, const char *name, Atom type, const long *v, int n) {
	XChangeProperty(dpy, w, XInternAtom(dpy, name, False), type, 32, PropModeReplace,
	                (const unsigned char *)v, n);
}

// A window clear all over but for the box x y w h, painted TINT
static Window window(Window parent, int x, int y, int width, int height, int bx, int by,
                     int bw, int bh, const char *name) {
	XSetWindowAttributes a = {
	    .colormap = XCreateColormap(dpy, DefaultRootWindow(dpy), argb.visual, AllocNone),
	};
	Window win = XCreateWindow(dpy, parent, x, y, (unsigned)width, (unsigned)height, 0, 32,
	                           InputOutput, argb.visual,
	                           CWColormap | CWBorderPixel | CWBackPixel, &a);
	Pixmap p = XCreatePixmap(dpy, win, (unsigned)width, (unsigned)height, 32);
	GC gc = XCreateGC(dpy, p, 0, NULL);
	XSetForeground(dpy, gc, 0);
	XFillRectangle(dpy, p, gc, 0, 0, (unsigned)width, (unsigned)height);
	XSetForeground(dpy, gc, TINT);
	XFillRectangle(dpy, p, gc, bx, by, (unsigned)bw, (unsigned)bh);
	XSetWindowBackgroundPixmap(dpy, win, p);
	XFreeGC(dpy, gc);
	XFreePixmap(dpy, p);
	XStoreName(dpy, win, name);
	return win;
}

int main(void) {
	dpy = XOpenDisplay(NULL);
	if (dpy == NULL || !XMatchVisualInfo(dpy, DefaultScreen(dpy), 32, TrueColor, &argb)) {
		return 1;
	}
	Window root = DefaultRootWindow(dpy);
	int sw = DisplayWidth(dpy, 0), sh = DisplayHeight(dpy, 0);
	Pixmap stripes = XCreatePixmap(dpy, root, (unsigned)sw, (unsigned)sh,
	                               (unsigned)DefaultDepth(dpy, 0));
	GC gc = XCreateGC(dpy, stripes, 0, NULL);
	for (int x = 0; x < sw; x++) {
		XSetForeground(dpy, gc, x % 2 ? WhitePixel(dpy, 0) : BlackPixel(dpy, 0));
		XDrawLine(dpy, stripes, gc, x, 0, x, sh - 1);
	}
	XSetWindowBackgroundPixmap(dpy, root, stripes);
	XClearWindow(dpy, root);
	long pixmap = (long)stripes, one = 1;
	set(root, "_XROOTPMAP_ID", XA_PIXMAP, &pixmap, 1);

	// left, right, top, bottom
	long gtk[4] = {20, 20, 20, 20};

	// No window manager: the window is its own client
	Window plain = window(root, 40, 40, 200, 200, 20, 20, 160, 160, "plain");
	set(plain, "_LUMEN_GLASS", XA_CARDINAL, &one, 1);
	set(plain, "_GTK_FRAME_EXTENTS", XA_CARDINAL, gtk, 4);

	// The same, not marked as glass
	Window unmarked = window(root, 280, 40, 200, 200, 20, 20, 160, 160, "unmarked");
	set(unmarked, "_GTK_FRAME_EXTENTS", XA_CARDINAL, gtk, 4);

	// Framed as by a window manager: a title bar of 30 and borders of 4 around a
	// 232x200 client whose margins all differ
	long client_gtk[4] = {40, 20, 24, 32};
	long net[4] = {4, 4, 30, 4};
	long state[2] = {1, 0};
	Window frame = window(root, 40, 300, 240, 234, 0, 0, 240, 234, "frame");
	Window client = window(frame, 4, 30, 232, 200, 40, 24, 172, 144, "client");
	set(frame, "_LUMEN_GLASS", XA_CARDINAL, &one, 1);
	set(client, "WM_STATE", XInternAtom(dpy, "WM_STATE", False), state, 2);
	set(client, "_NET_FRAME_EXTENTS", XA_CARDINAL, net, 4);
	set(client, "_GTK_FRAME_EXTENTS", XA_CARDINAL, client_gtk, 4);

	XMapWindow(dpy, plain);
	XMapWindow(dpy, unmarked);
	XMapWindow(dpy, client);
	XMapWindow(dpy, frame);
	XSync(dpy, False);
	printf("%#lx %#lx %#lx\n", plain, frame, client);
	fflush(stdout);
	pause();
	return 0;
}
