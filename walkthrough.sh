#!/bin/bash

#
# Copyright (C) Renesas Electronics Corporation 2017-2026 All rights reserved.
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

set -eu


TOP=`pwd`
if [ $# -ne 1 ]; then
	echo "Usage: $ `basename $0` [HIHOPE_RZG2N|SMARC_RZG2L|RZV2H_EVK_VER1|SMARC_RZG3E|SMARC_RZG3L]" 1>&2
	exit 1
fi

TARGET=$1
echo "TARGET=${TARGET}"
case ${TARGET} in
	# walkthrough.sh should only accept a strict list of supported devices
	# Be careful with regex usage here
	HIHOPE_RZG2N)
		TARGET_SOC=r8a774b1
		;;
	SMARC_RZG2L)
		TARGET_SOC=r9a07g044l
		;;
	RZV2H_EVK_VER1)
		TARGET_SOC=r9a09g057
		;;
	SMARC_RZG3E)
		TARGET_SOC=r9a09g047
		;;
	SMARC_RZG3L)
		TARGET_SOC=r9a08g046
		;;
	* )
		echo "Invalid TARGET=${TARGET}"
		exit 1
esac
echo "TARGET_SOC=${TARGET_SOC}"
export TARGET_SOC=${TARGET_SOC}

./buildenv.sh

##sed -i -e "s/USE_REFERENCE_OPTION=\"NO\"/USE_REFERENCE_OPTION=\"YES\"/" RELFILES/apply_patch.sh
cd RELFILES
	./apply_patch.sh
	./ota_setup.sh
cd ${TOP}
echo "Done : TARGET="$TARGET
