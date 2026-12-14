#!/usr/bin/env bash

source build/envsetup.sh
# Use same lunch combo as parent shell, whether it's user or userdebug build
lunch $TARGET_PRODUCT-$TARGET_RELEASE-$TARGET_BUILD_VARIANT

ANDROID_CERTS_DIR=$ANDROID_BUILD_TOP/.android-certs
ANDROID_CSR_CONF=$ANDROID_CERTS_DIR/csr.conf

if [[ -z $TARGET_BOARD_PLATFORM ]]; then
	echo "TARGET_BOARD_PLATFORM cannot be empty. "
	exit
fi

subject='/C=JP/ST=Tokyo/L=Tokyo/O=Renesas Electronics \
	Corporation/OU=Headquarters/CN=Renesas/emailAddress=androidrzg2@renesas.com'

rm -rf $ANDROID_CERTS_DIR
mkdir $ANDROID_CERTS_DIR

for x in releasekey platform shared media networkstack sdk_sandbox; do \
	./development/tools/make_key $ANDROID_CERTS_DIR/$x "$subject"; \
done

cat > $ANDROID_CSR_CONF <<EOF
[req]
default_bits = 4096
distinguished_name = dn
prompt             = no

[dn]
C="JP"
ST="Tokyo"
L="Tokyo"
O="Renesas Electronics Corporation"
OU="Headquarters"
emailAddress="androidrzg2@renesas.com"
CN="Renesas"
EOF
#

declare -a apex_names_list=(
	"com.android.adbd"
	"com.android.adservices"
	"com.android.adservices.api"
	"com.android.appsearch"
	"com.android.art"
	"com.android.bluetooth"
	"com.android.btservices"
	"com.android.cellbroadcast"
	"com.android.compos"
	"com.android.connectivity.resources"
	"com.android.conscrypt"
	"com.android.extservices"
	"com.android.hotspot2.osulogin"
	"com.android.i18n"
	"com.android.ipsec"
	"com.android.media"
	"com.android.media.swcodec"
	"com.android.mediaprovider"
	"com.android.nearby.halfsheet"
	"com.android.neuralnetworks"
	"com.android.ondevicepersonalization"
	"com.android.os.statsd"
	"com.android.permission"
	"com.android.resolv"
	"com.android.runtime"
	"com.android.safetycenter.resources"
	"com.android.scheduling"
	"com.android.sdkext"
	"com.android.support.apexer"
	"com.android.telephony"
	"com.android.tethering"
	"com.android.tzdata"
	"com.android.uwb"
	"com.android.uwb.resources"
	"com.android.virt"
	"com.android.vndk.current"
	"com.android.wifi"
	"com.android.wifi.dialog"
	"com.android.wifi.resources"
	"com.qorvo.uwb"
	"com.android.vndk.v33"
	"com.android.apex.cts.shim"
	"com.android.rkpd"
	"com.android.healthfitness"
	"com.android.devicelock"
)

for name in "${apex_names_list[@]}"; do
	openssl req -x509 \
			-config $ANDROID_CSR_CONF \
			-newkey rsa:4096 -nodes -days 999999 \
			-keyout $ANDROID_CERTS_DIR/$name.pem \
			-out $ANDROID_CERTS_DIR/$name.x509.pem
	openssl pkcs8 -topk8 \
			-inform PEM \
			-outform DER \
			-in $ANDROID_CERTS_DIR/$name.pem \
			-out $ANDROID_CERTS_DIR/$name.pk8 \
			-nocrypt
done
rm $ANDROID_CSR_CONF
##
DIST_DIR_OUTPUT=dist_output_${TARGET_PRODUCT}
make dist DIST_DIR=${DIST_DIR_OUTPUT}
#

sign_apks_args="-t -$TARGET_BOARD_PLATFORM,-test,-test-keys,+release-keys -o -d $ANDROID_CERTS_DIR"
for name in "${apex_names_list[@]}"; do
	sign_apks_args+=" --extra_apks $name.apex=$ANDROID_CERTS_DIR/$name"
	sign_apks_args+=" --extra_apex_payload_key $name.apex=$ANDROID_CERTS_DIR/$name.pem"
done
sign_apks_args+=" ${DIST_DIR_OUTPUT}/*-target_files-*.zip"
sign_apks_args+=" signed-target_files_${TARGET_PRODUCT}.zip"

sign_target_files_apks $sign_apks_args
img_from_target_files \
	signed-target_files_${TARGET_PRODUCT}.zip signed-img_${TARGET_PRODUCT}.zip
