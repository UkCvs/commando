#include "bcm_host.h"
#include <gst/app/gstappsink.h>
#include <gst/video/video.h>
#include <pthread.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <vector>

static pthread_mutex_t g_raspi_vid_mutex = PTHREAD_MUTEX_INITIALIZER;
static DISPMANX_DISPLAY_HANDLE_T g_raspi_display = DISPMANX_NO_HANDLE;
static DISPMANX_ELEMENT_HANDLE_T g_raspi_elem = DISPMANX_NO_HANDLE;
static DISPMANX_RESOURCE_HANDLE_T g_raspi_res[2] = { DISPMANX_NO_HANDLE, DISPMANX_NO_HANDLE };
static uint32_t g_raspi_vc_ptr[2] = { 0, 0 };
static DISPMANX_MODEINFO_T g_raspi_mode;
static int g_raspi_curr = 0;
static int g_raspi_w = 0;
static int g_raspi_h = 0;
static bool g_raspi_active = false;
static std::vector<unsigned char> g_raspi_tmp;

static void raspi_cleanup_video_sink_locked(void)
{
	g_raspi_active = false;
	if (g_raspi_elem != DISPMANX_NO_HANDLE)
	{
		DISPMANX_UPDATE_HANDLE_T upd = vc_dispmanx_update_start(0);
		if (upd != DISPMANX_NO_HANDLE)
		{
			vc_dispmanx_element_remove(upd, g_raspi_elem);
			vc_dispmanx_update_submit_sync(upd);
		}
		g_raspi_elem = DISPMANX_NO_HANDLE;
	}
	for (int i = 0; i < 2; i++)
	{
		if (g_raspi_res[i] != DISPMANX_NO_HANDLE)
		{
			vc_dispmanx_resource_delete(g_raspi_res[i]);
			g_raspi_res[i] = DISPMANX_NO_HANDLE;
			g_raspi_vc_ptr[i] = 0;
		}
	}
	if (g_raspi_display != DISPMANX_NO_HANDLE)
	{
		vc_dispmanx_display_close(g_raspi_display);
		g_raspi_display = DISPMANX_NO_HANDLE;
	}
	g_raspi_w = 0;
	g_raspi_h = 0;
	g_raspi_curr = 0;
}

static void raspi_cleanup_video_sink(void)
{
	pthread_mutex_lock(&g_raspi_vid_mutex);
	raspi_cleanup_video_sink_locked();
	pthread_mutex_unlock(&g_raspi_vid_mutex);
}

static GstFlowReturn raspi_on_new_sample(GstElement *sink, gpointer /*user_data*/)
{
	GstSample *sample = gst_app_sink_pull_sample(GST_APP_SINK(sink));
	if (!sample)
		return GST_FLOW_OK;

	pthread_mutex_lock(&g_raspi_vid_mutex);
	bool active = g_raspi_active;
	pthread_mutex_unlock(&g_raspi_vid_mutex);
	if (!active)
	{
		gst_sample_unref(sample);
		return GST_FLOW_FLUSHING;
	}

	GstCaps *caps = gst_sample_get_caps(sample);
	GstBuffer *buf = gst_sample_get_buffer(sample);
	GstVideoInfo vinfo;
	if (!caps || !buf || !gst_video_info_from_caps(&vinfo, caps))
	{
		gst_sample_unref(sample);
		return GST_FLOW_OK;
	}

	GstVideoFrame vframe;
	if (!gst_video_frame_map(&vframe, &vinfo, buf, GST_MAP_READ))
	{
		gst_sample_unref(sample);
		return GST_FLOW_OK;
	}

	int w = GST_VIDEO_FRAME_WIDTH(&vframe);
	int h = GST_VIDEO_FRAME_HEIGHT(&vframe);

	// Smooth local frame pacing (immune to live IPTV PTS jumps)
	static GstClockTime s_prev_pts = GST_CLOCK_TIME_NONE;
	static uint64_t s_prev_wall_us = 0;
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	uint64_t now_us = (uint64_t)ts.tv_sec * 1000000ULL + (uint64_t)(ts.tv_nsec / 1000ULL);
	GstClockTime pts = GST_BUFFER_PTS(buf);
	if (GST_CLOCK_TIME_IS_VALID(pts) && GST_CLOCK_TIME_IS_VALID(s_prev_pts) && pts > s_prev_pts)
	{
		uint64_t d_pts_us = (uint64_t)((pts - s_prev_pts) / 1000ULL);
		uint64_t d_wall_us = now_us - s_prev_wall_us;
		if (d_pts_us > 0 && d_pts_us <= 100000ULL && d_pts_us > d_wall_us)
		{
			usleep((useconds_t)(d_pts_us - d_wall_us));
			clock_gettime(CLOCK_MONOTONIC, &ts);
			now_us = (uint64_t)ts.tv_sec * 1000000ULL + (uint64_t)(ts.tv_nsec / 1000ULL);
		}
	}
	s_prev_pts = pts;
	s_prev_wall_us = now_us;
	int y_pitch = ALIGN_UP(w, 32);
	int uv_pitch = y_pitch / 2;
	int y_h = ALIGN_UP(h, 16);
	int uv_h = y_h / 2;

	pthread_mutex_lock(&g_raspi_vid_mutex);
	if (g_raspi_active && w > 0 && h > 0)
	{
		if (g_raspi_display == DISPMANX_NO_HANDLE)
		{
			bcm_host_init();
			g_raspi_display = vc_dispmanx_display_open(0);
			if (g_raspi_display != DISPMANX_NO_HANDLE)
				vc_dispmanx_display_get_info(g_raspi_display, &g_raspi_mode);
		}
		if (g_raspi_display != DISPMANX_NO_HANDLE)
		{
			if (g_raspi_w != w || g_raspi_h != h || g_raspi_elem == DISPMANX_NO_HANDLE)
			{
				if (g_raspi_elem != DISPMANX_NO_HANDLE)
				{
					DISPMANX_UPDATE_HANDLE_T upd = vc_dispmanx_update_start(0);
					if (upd != DISPMANX_NO_HANDLE)
					{
						vc_dispmanx_element_remove(upd, g_raspi_elem);
						vc_dispmanx_update_submit_sync(upd);
					}
					g_raspi_elem = DISPMANX_NO_HANDLE;
				}
				for (int i = 0; i < 2; i++)
				{
					if (g_raspi_res[i] != DISPMANX_NO_HANDLE)
					{
						vc_dispmanx_resource_delete(g_raspi_res[i]);
						g_raspi_res[i] = DISPMANX_NO_HANDLE;
					}
					g_raspi_res[i] = vc_dispmanx_resource_create(VC_IMAGE_YUV420, w, h, &g_raspi_vc_ptr[i]);
				}
				g_raspi_w = w;
				g_raspi_h = h;
				g_raspi_curr = 0;
			}

			size_t total_size = (size_t)y_pitch * (size_t)(y_h + uv_h);
			g_raspi_tmp.resize(total_size);

			const uint8_t *src_y = (const uint8_t *)GST_VIDEO_FRAME_PLANE_DATA(&vframe, 0);
			const uint8_t *src_u = (const uint8_t *)GST_VIDEO_FRAME_PLANE_DATA(&vframe, 1);
			const uint8_t *src_v = (const uint8_t *)GST_VIDEO_FRAME_PLANE_DATA(&vframe, 2);
			int stride_y = GST_VIDEO_FRAME_PLANE_STRIDE(&vframe, 0);
			int stride_u = GST_VIDEO_FRAME_PLANE_STRIDE(&vframe, 1);
			int stride_v = GST_VIDEO_FRAME_PLANE_STRIDE(&vframe, 2);

			uint8_t *dst_y = &g_raspi_tmp[0];
			uint8_t *dst_u = dst_y + (size_t)y_pitch * y_h;
			uint8_t *dst_v = dst_u + (size_t)uv_pitch * uv_h;

			for (int row = 0; row < h; row++)
				memcpy(dst_y + (size_t)row * y_pitch, src_y + (size_t)row * stride_y, w);
			for (int row = 0; row < h / 2; row++)
			{
				memcpy(dst_u + (size_t)row * uv_pitch, src_u + (size_t)row * stride_u, w / 2);
				memcpy(dst_v + (size_t)row * uv_pitch, src_v + (size_t)row * stride_v, w / 2);
			}

			VC_RECT_T rect;
			vc_dispmanx_rect_set(&rect, 0, 0, w, (y_h * 3) / 2);
			if (g_raspi_res[g_raspi_curr] != DISPMANX_NO_HANDLE)
			{
				vc_dispmanx_resource_write_data(g_raspi_res[g_raspi_curr], VC_IMAGE_YUV420, y_pitch, &g_raspi_tmp[0], &rect);
				DISPMANX_UPDATE_HANDLE_T upd = vc_dispmanx_update_start(0);
				if (upd != DISPMANX_NO_HANDLE)
				{
					if (g_raspi_elem == DISPMANX_NO_HANDLE)
					{
						VC_RECT_T src_rect, dsp_rect;
						VC_DISPMANX_ALPHA_T alpha = { DISPMANX_FLAGS_ALPHA_FIXED_ALL_PIXELS, 255, 0 };
						vc_dispmanx_rect_set(&src_rect, 0, 0, w << 16, h << 16);
						vc_dispmanx_rect_set(&dsp_rect, 0, 0, g_raspi_mode.width, g_raspi_mode.height);
						g_raspi_elem = vc_dispmanx_element_add(
							upd, g_raspi_display, 1000, &dsp_rect,
							g_raspi_res[g_raspi_curr], &src_rect,
							DISPMANX_PROTECTION_NONE, &alpha, NULL, DISPMANX_NO_ROTATE);
					}
					else
					{
						vc_dispmanx_element_change_source(upd, g_raspi_elem, g_raspi_res[g_raspi_curr]);
					}
					vc_dispmanx_update_submit(upd, NULL, NULL);
				}
				g_raspi_curr = !g_raspi_curr;
			}
		}
	}
	pthread_mutex_unlock(&g_raspi_vid_mutex);

	gst_video_frame_unmap(&vframe);
	gst_sample_unref(sample);
	return GST_FLOW_OK;
}

static GstElement *raspi_create_video_sink(void)
{
	static bool rank_patched = false;
	if (!rank_patched)
	{
		rank_patched = true;
		GstRegistry *reg = gst_registry_get();
		if (reg)
		{
			GstPluginFeature *f = gst_registry_lookup_feature(reg, "v4l2h264dec");
			if (f)
			{
				gst_plugin_feature_set_rank(f, GST_RANK_NONE);
				gst_object_unref(f);
			}
		}
	}

	pthread_mutex_lock(&g_raspi_vid_mutex);
	g_raspi_active = true;
	pthread_mutex_unlock(&g_raspi_vid_mutex);

	GstElement *appsink = gst_element_factory_make("appsink", "raspi-videosink");
	if (!appsink)
		return NULL;
	GstCaps *caps = gst_caps_from_string("video/x-raw,format=I420");
	g_object_set(G_OBJECT(appsink),
		"caps", caps,
		"emit-signals", TRUE,
		"max-buffers", 4,
		"drop", TRUE,
		"sync", FALSE,
		"qos", FALSE,
		NULL);
	gst_caps_unref(caps);
	g_signal_connect(appsink, "new-sample", G_CALLBACK(raspi_on_new_sample), NULL);
	return appsink;
}
