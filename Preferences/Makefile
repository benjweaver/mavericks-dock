PREFERENCES_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

include $(THEOS)/makefiles/common.mk

ARCHS = arm64 arm64e

_THEOS_TARGET_LDFLAGS := $(filter-out -multiply_defined suppress,$(_THEOS_TARGET_LDFLAGS))

BUNDLE_NAME = MavericksDockPrefs
MavericksDockPrefs_FILES = RootListController.m
MavericksDockPrefs_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore
MavericksDockPrefs_PRIVATE_FRAMEWORKS = Preferences
MavericksDockPrefs_INSTALL_PATH = /Library/PreferenceBundles
MavericksDockPrefs_CFLAGS = -O3 -fobjc-arc -fno-autolink -Wall -Wextra -Werror \
    -fmodules-cache-path=$(abspath $(THEOS_PROJECT_DIR)/build/ModuleCache)
MavericksDockPrefs_USE_MODULES = 0
MavericksDockPrefs_LDFLAGS = -F$(PREFERENCES_DIR)/../stubs

include $(THEOS_MAKE_PATH)/bundle.mk
