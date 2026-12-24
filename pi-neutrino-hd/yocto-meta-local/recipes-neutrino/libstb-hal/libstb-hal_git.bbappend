FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI:append:rpi = " file://raspi_dispmanx_sink.inc"

DEPENDS:append:rpi = " userland gstreamer1.0 gstreamer1.0-plugins-base gstreamer1.0-plugins-bad"
RDEPENDS:${PN}:append:rpi = " userland gstreamer1.0 gstreamer1.0-plugins-base-meta gstreamer1.0-plugins-good-meta gstreamer1.0-plugins-bad-meta gstreamer1.0-libav"
EXTRA_OECONF:append:rpi = " --enable-gstreamer"

do_configure:prepend:rpi() {
    if [ -f "${WORKDIR}/raspi_dispmanx_sink.inc" ]; then
        cp -f "${WORKDIR}/raspi_dispmanx_sink.inc" "${S}/libraspi/raspi_dispmanx_sink.inc"
    fi
    if [ -f "${S}/libgeneric-pc/playback_gst.h" ]; then
        cp -f "${S}/libgeneric-pc/playback_gst.h" "${S}/libraspi/playback_gst.h"
    fi
    if [ -f "${S}/libgeneric-pc/playback_gst.cpp" ]; then
        cp -f "${S}/libgeneric-pc/playback_gst.cpp" "${S}/libraspi/playback_gst.cpp"
        python3 - "${S}/libraspi/playback_gst.cpp" << 'PYEOF'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('#include "playback_gst.h"', '#include "playback_gst.h"\n#include "raspi_dispmanx_sink.inc"', 1)
s = s.replace('int m_buffer_size = 5 * 1024 * 1024;', 'int m_buffer_size = 3 * 1024 * 1024;')
s = s.replace('5LL * GST_SECOND', '3LL * GST_SECOND')
s = s.replace('flags |= GST_PLAY_FLAG_BUFFERING;', '/* live IPTV: do not pause on GST_PLAY_FLAG_BUFFERING */')
s = s.replace(
    'g_object_set(G_OBJECT(m_gst_playbin), "flags", flags, NULL);',
    'g_object_set(G_OBJECT(m_gst_playbin), "flags", flags, NULL);\n\t\t{\n\t\t\tGstClock *sysclk = gst_system_clock_obtain();\n\t\t\tif (sysclk) {\n\t\t\t\tgst_pipeline_use_clock(GST_PIPELINE(m_gst_playbin), sysclk);\n\t\t\t\tgst_object_unref(sysclk);\n\t\t\t}\n\t\t\tGstElement *vsink = raspi_create_video_sink();\n\t\t\tif (vsink)\n\t\t\t\tg_object_set(G_OBJECT(m_gst_playbin), "video-sink", vsink, NULL);\n\t\t\tGstElement *asink = gst_element_factory_make("alsasink", "raspi-audiosink");\n\t\t\tif (asink) {\n\t\t\t\tg_object_set(G_OBJECT(asink), "sync", FALSE, "provide-clock", FALSE, "buffer-time", (gint64)200000, NULL);\n\t\t\t\tg_object_set(G_OBJECT(m_gst_playbin), "audio-sink", asink, NULL);\n\t\t\t}\n\t\t}'
)
s = s.replace('gst_element_set_state(m_gst_playbin, GST_STATE_NULL);', 'raspi_cleanup_video_sink();\n\tgst_element_set_state(m_gst_playbin, GST_STATE_NULL);')
s = s.replace('m_gst_playbin = NULL;\n\n}', 'm_gst_playbin = NULL;\n\traspi_cleanup_video_sink();\n\n}')
s = s.replace('bool cPlayback::Stop(void)\n{\n\tif (playing == false)\n\t\treturn false;', 'bool cPlayback::Stop(void)\n{\n\tif (playing == false) {\n\t\traspi_cleanup_video_sink();\n\t\treturn false;\n\t}')
s = s.replace('playstate = STATE_STOP;\n\n\treturn true;', 'playstate = STATE_STOP;\n\traspi_cleanup_video_sink();\n\n\treturn true;')
open(p, 'w').write(s)
PYEOF
    fi
    if [ -f "${S}/libraspi/Makefile.am" ]; then
        sed -i "s|/opt/vc/include|${STAGING_INCDIR}|g; s|-L/opt/vc/lib/|-L${STAGING_LIBDIR}|g; s|-lopenmaxil||g" "${S}/libraspi/Makefile.am"
        sed -i "s|playback\.cpp|playback_gst.cpp|g" "${S}/libraspi/Makefile.am"
        if ! grep -q "GSTREAMER_CFLAGS" "${S}/libraspi/Makefile.am"; then
            cat >> "${S}/libraspi/Makefile.am" << 'MKEOF'

if ENABLE_GSTREAMER
AM_CPPFLAGS += \
	@GSTREAMER_CFLAGS@ \
	@GSTREAMER_AUDIO_CFLAGS@ \
	@GSTREAMER_VIDEO_CFLAGS@ \
	@GSTREAMER_TAG_CFLAGS@ \
	@GSTREAMER_PBUTILS_CFLAGS@ \
	@GSTREAMER_MPEGTS_CFLAGS@

AM_LDFLAGS += \
	-lgstapp-1.0 \
	@GSTREAMER_LIBS@ \
	@GSTREAMER_AUDIO_LIBS@ \
	@GSTREAMER_VIDEO_LIBS@ \
	@GSTREAMER_TAG_LIBS@ \
	@GSTREAMER_PBUTILS_LIBS@ \
	@GSTREAMER_MPEGTS_LIBS@
endif
MKEOF
        fi
    fi
    if [ -f "${S}/libraspi/hardware_caps.c" ]; then
        sed -i "s/caps\.model/caps.boxmodel/g" "${S}/libraspi/hardware_caps.c"
    fi
    if [ -f "${S}/libraspi/video.cpp" ]; then
        python3 - "${S}/libraspi/video.cpp" << 'VPY'
import sys, re
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'bool cVideo::ShowPicture\(const char \*fname\)\s*\{[^}]*\}', 'bool cVideo::ShowPicture(const char * /*fname*/)\n{\n\treturn false;\n}', s, flags=re.S)
open(p, 'w').write(s)
VPY
    fi
    if [ -f "${S}/libraspi/glfb.cpp" ]; then
        python3 - "${S}/libraspi/glfb.cpp" << 'GLPY'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('memset(image, 0x7f, osd_buf.size());', 'memset(image, 0x00, osd_buf.size());')
bg_code = '''\t{\n\t\tstatic uint16_t black_px = 0x0000;\n\t\tuint32_t bg_ptr = 0;\n\t\tDISPMANX_RESOURCE_HANDLE_T bg_res = vc_dispmanx_resource_create(VC_IMAGE_RGB565, 1, 1, &bg_ptr);\n\t\tif (bg_res)\n\t\t{\n\t\t\tVC_RECT_T bg_rect, bg_src, bg_dst;\n\t\t\tVC_DISPMANX_ALPHA_T bg_alpha = { DISPMANX_FLAGS_ALPHA_FIXED_ALL_PIXELS, 255, 0 };\n\t\t\tvc_dispmanx_rect_set(&bg_rect, 0, 0, 1, 1);\n\t\t\tvc_dispmanx_resource_write_data(bg_res, VC_IMAGE_RGB565, 32, &black_px, &bg_rect);\n\t\t\tDISPMANX_UPDATE_HANDLE_T bg_upd = vc_dispmanx_update_start(10);\n\t\t\tvc_dispmanx_rect_set(&bg_src, 0, 0, 1 << 16, 1 << 16);\n\t\t\tvc_dispmanx_rect_set(&bg_dst, 0, 0, info.width, info.height);\n\t\t\tvc_dispmanx_element_add(bg_upd, display, 500, &bg_dst, bg_res, &bg_src, DISPMANX_PROTECTION_NONE, &bg_alpha, NULL, DISPMANX_NO_ROTATE);\n\t\t\tvc_dispmanx_update_submit_sync(bg_upd);\n\t\t}\n\t}\n\timage = &osd_buf[0];'''
s = s.replace('\timage = &osd_buf[0];', bg_code, 1)
open(p, 'w').write(s)
GLPY
    fi
}

do_install:append:rpi() {
    if [ -f "${S}/libraspi/glfb.h" ]; then
        install -m 0644 "${S}/libraspi/glfb.h" "${D}${includedir}/libstb-hal/glfb.h"
    fi
}
