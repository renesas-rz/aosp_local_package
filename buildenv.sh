#!/bin/bash

#
# Copyright (C) Renesas Electronics Corporation 2017-2025 All rights reserved.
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

TOP=`pwd`
DATE=`date +"%Y%m%d_%H%M%S"`
REPO_OPTION="-j8"

VERSION=15.0.0_r23
ANDROID_VERSION=android-${VERSION}
MYDROID_DIR=mydroid

REPO_URL_MIRROR=https://android.googlesource.com/mirror/manifest
REPO_URL_DIRECT=https://android.googlesource.com/platform/manifest

UPDATE_MIRROR="NO"
UPDATE_MIRROR_BY_SUDO="NO"
USE_MIRROR="NO"
LOCAL_MIRROR_DIR=${TOP}/aosp_mirror
RZG_ANDROID_MANIFEST=https://github.com/renesas-rz/local_manifests

#
# update AOSP mirror
#
update_aosp_mirror()
{
	cd ${TOP}

	${SUDO} ls
	${SUDO} mkdir ${LOCAL_MIRROR_DIR} 2> /dev/null
	if [ $? -eq 0 ] ; then
		cd ${LOCAL_MIRROR_DIR} \
		&& ${SUDO} repo init -u ${REPO_URL_MIRROR} --mirror \
		|| exit 1
	else
		cd ${LOCAL_MIRROR_DIR} \
		|| exit 1
	fi
	${SUDO} repo sync ${REPO_OPTION} \
	&& cd .. \
	|| exit 1

	cd ${TOP}
}


#
# get AOSP specfic version (from the mirror)
#
get_aosp()
{
	cd ${TOP}

	mkdir ${MYDROID_DIR} 2> /dev/null
	if [ $? -ne 0 ] ; then
		echo "remove ${TOP}/${MYDROID_DIR} directory."
		exit 1
	fi

	###
	# $ time repo init -u https://android.googlesource.com/platform/manifest -b android-6.0.1_r13
	# $ time repo sync -j8

	cd ${MYDROID_DIR} \
	|| exit 1

		repo init -u ${URL} -b ${ANDROID_VERSION} || exit 1
		get_rzg_android
		cd ${TOP}/${MYDROID_DIR}
		repo sync ${REPO_OPTION} || exit 1

	cd ${TOP}
}

get_rzg_android(){
        if [ -d "${TOP}/${MYDROID_DIR}/.repo/" ] ; then
                cd ${TOP}/${MYDROID_DIR}/.repo/
                git clone ${RZG_ANDROID_MANIFEST} local_manifests
                cd local_manifests
                git checkout android15-26q2
	        cd ${TOP}
        else
                echo "Please check repo initialize for ${TOP}/${MYDROID_DIR}."
                exit 1
        fi
	if [[ ${USE_KERNEL_6_1} == "false" ]]; then
		sed -i 's/android15_6.1-cip28-base-update1/android14_5.10-cip13-base/g' ${TOP}/${MYDROID_DIR}/.repo/local_manifests/local_manifest.xml
	fi

	if [ "${TARGET_SOC}" != "r9a09g057" ]; then
		sed -i -e '/vendor_arm_mali_kernel_module/s/android15-dev-update1/android15-dev/' ${TOP}/${MYDROID_DIR}/.repo/local_manifests/local_manifest.xml
	fi
}


if [ ${UPDATE_MIRROR} = "YES" ] ; then
	if [ ${UPDATE_MIRROR_BY_SUDO} = "YES" ] ; then
		SUDO=sudo
	fi
	update_aosp_mirror
fi

if [ ${USE_MIRROR} = "YES" ] ; then
	URL=${LOCAL_MIRROR_DIR}/platform/manifest.git
else
	URL=${REPO_URL_DIRECT}
fi
if [ ! ${USE_KERNEL_6_1-} ]; then
	export USE_KERNEL_6_1="true"
fi
get_aosp

echo
echo "Done"
echo
