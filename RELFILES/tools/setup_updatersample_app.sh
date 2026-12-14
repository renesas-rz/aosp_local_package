#!/bin/bash

#
# Copyright (C) Renesas Electronics Corporation 2020-2025 All rights reserved.
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
# THE SOFTWARE.
#

source build/envsetup.sh

lunch $TARGET_PRODUCT-$TARGET_RELEASE-$TARGET_BUILD_VARIANT

check_status(){
        if [ $? != 0 ]; then
                echo "$@"
                exit
        fi
}

echo "Preparing environment for SystemUpdaterSample app"

CONFIG_DIR="/data/user/0/com.example.android.systemupdatersample/files/configs"
FILE_DIR="/data/user/0/com.example.android.systemupdatersample/files"

Is_configDir=`$ANDROID_HOST_OUT/bin/adb shell ls $CONFIG_DIR &> /dev/null ; echo "$?"`
Is_fileDir=`$ANDROID_HOST_OUT/bin/adb shell ls $FILE_DIR &> /dev/null ; echo "$?"`

$ANDROID_HOST_OUT/bin/adb wait-for-device
$ANDROID_HOST_OUT/bin/adb root

if [ $Is_fileDir == 1 ]; then
        $ANDROID_HOST_OUT/bin/adb shell mkdir $FILE_DIR
fi

$ANDROID_HOST_OUT/bin/adb push $ANDROID_PRODUCT_OUT/$TARGET_PRODUCT-ota.zip $FILE_DIR/
check_status

if [ $Is_configDir == 1 ]; then
        $ANDROID_HOST_OUT/bin/adb shell mkdir $CONFIG_DIR
fi

$ANDROID_HOST_OUT/bin/adb push $ANDROID_PRODUCT_OUT/$TARGET_PRODUCT-config.json  $CONFIG_DIR/
check_status

# We need to set `setenforce 0` to disable SElinux. Because systemupdatersample app needs some permissions to run.
# SElinux will be enabled after rebooting
$ANDROID_HOST_OUT/bin/adb shell setenforce 0

echo
echo "$TARGET_PRODUCT-ota.zip located at $FILE_DIR "
echo "$TARGET_PRODUCT-config.json located at $CONFIG_DIR "
echo
echo "Done"
