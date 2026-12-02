################################################################################
#
# libmali (Miyoo Flip SDK / Rockchip Mali-G52 g13p0)
#
################################################################################

LIBMALI_VERSION = 1.9.0
LIBMALI_SITE = $(BR2_EXTERNAL_MIYOO_KODI_PATH)/package/libmali/files
LIBMALI_SITE_METHOD = local
LIBMALI_INSTALL_STAGING = YES
LIBMALI_DEPENDENCIES = libdrm mesa3d-headers

define LIBMALI_INSTALL_STAGING_CMDS
	mkdir -p $(STAGING_DIR)/usr/include $(STAGING_DIR)/usr/lib/pkgconfig
	cp -a $(@D)/include/. $(STAGING_DIR)/usr/include/
	$(INSTALL) -D -m 0755 $(@D)/lib/libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libmali.so.1.9.0
	ln -sf libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libmali.so.1
	ln -sf libmali.so.1 $(STAGING_DIR)/usr/lib/libmali.so
	ln -sf libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libEGL.so
	ln -sf libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libGLESv2.so
	ln -sf libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libGLESv1_CM.so
	ln -sf libmali.so.1.9.0 $(STAGING_DIR)/usr/lib/libgbm.so
	$(INSTALL) -D -m 0755 $(@D)/lib/libmali_hook.so.1.9.0 $(STAGING_DIR)/usr/lib/libmali_hook.so.1.9.0
	ln -sf libmali_hook.so.1.9.0 $(STAGING_DIR)/usr/lib/libmali_hook.so.1
	ln -sf libmali_hook.so.1 $(STAGING_DIR)/usr/lib/libmali_hook.so
	$(INSTALL) -D -m 0644 $(@D)/lib/libmali_hook_injector.a $(STAGING_DIR)/usr/lib/libmali_hook_injector.a
	$(INSTALL) -D -m 0644 $(@D)/pkgconfig/egl.pc $(STAGING_DIR)/usr/lib/pkgconfig/egl.pc
	$(INSTALL) -D -m 0644 $(@D)/pkgconfig/glesv2.pc $(STAGING_DIR)/usr/lib/pkgconfig/glesv2.pc
	$(INSTALL) -D -m 0644 $(@D)/pkgconfig/gbm.pc $(STAGING_DIR)/usr/lib/pkgconfig/gbm.pc
	$(INSTALL) -D -m 0644 $(@D)/pkgconfig/mali.pc $(STAGING_DIR)/usr/lib/pkgconfig/mali.pc
endef

# Runtime: the real blob plus the vendor shell libraries.  The shells are not
# needed by Kodi (it links libmali.so.1 directly) but keep them so that the
# resulting rootfs can run vendor binaries that expect libEGL.so.1 & friends.
define LIBMALI_INSTALL_TARGET_CMDS
	mkdir -p $(TARGET_DIR)/usr/lib
	$(INSTALL) -D -m 0755 $(@D)/lib/libmali.so.1.9.0 $(TARGET_DIR)/usr/lib/libmali.so.1.9.0
	ln -sf libmali.so.1.9.0 $(TARGET_DIR)/usr/lib/libmali.so.1
	ln -sf libmali.so.1 $(TARGET_DIR)/usr/lib/libmali.so
	$(INSTALL) -D -m 0755 $(@D)/lib/libEGL.so.1 $(TARGET_DIR)/usr/lib/libEGL.so.1
	$(INSTALL) -D -m 0755 $(@D)/lib/libGLESv2.so.2 $(TARGET_DIR)/usr/lib/libGLESv2.so.2
	$(INSTALL) -D -m 0755 $(@D)/lib/libgbm.so.1 $(TARGET_DIR)/usr/lib/libgbm.so.1
	$(INSTALL) -D -m 0755 $(@D)/lib/libmali_hook.so.1.9.0 $(TARGET_DIR)/usr/lib/libmali_hook.so.1.9.0
	ln -sf libmali_hook.so.1.9.0 $(TARGET_DIR)/usr/lib/libmali_hook.so.1
	ln -sf libmali_hook.so.1 $(TARGET_DIR)/usr/lib/libmali_hook.so
endef

$(eval $(generic-package))
