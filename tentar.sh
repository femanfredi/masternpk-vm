#!/bin/bash
# Tenta criar a VM Always Free da Oracle. Roda no GitHub Actions a cada 10 minutos.
set +e

T=$(oci iam user list --query 'data[0]."compartment-id"' --raw-output)
VCN=$(oci network vcn list --compartment-id "$T" --display-name vcn-masternpk --query 'data[0].id' --raw-output)
SUB=$(oci network subnet list --compartment-id "$T" --vcn-id "$VCN" --display-name subnet-publica --query 'data[0].id' --raw-output)
ADS=$(oci iam availability-domain list --query 'data[].name' --raw-output | jq -r '.[]')

echo "Compartimento: $T"
echo "Sub-rede: $SUB"
echo "Dominios: $ADS"

IMG_ARM=$(oci compute image list --compartment-id "$T" --operating-system "Canonical Ubuntu" \
  --operating-system-version "24.04" --shape VM.Standard.A1.Flex --sort-by TIMECREATED \
  --query 'data[0].id' --raw-output)
IMG_X86=$(oci compute image list --compartment-id "$T" --operating-system "Canonical Ubuntu" \
  --operating-system-version "24.04" --shape VM.Standard.E2.1.Micro --sort-by TIMECREATED \
  --query 'data[0].id' --raw-output)

launch() {
  local AD="$1"; shift
  oci compute instance launch --compartment-id "$T" --availability-domain "$AD" "$@" \
    --subnet-id "$SUB" --assign-public-ip true --display-name masternpk \
    --metadata "{\"ssh_authorized_keys\": \"$PUBKEY\"}" \
    --wait-for-state RUNNING --query 'data.id' --raw-output 2>/tmp/erro.txt
}

for AD in $ADS; do
  echo "== ARM 1/6 em $AD"
  ID=$(launch "$AD" --shape VM.Standard.A1.Flex --shape-config '{"ocpus":1,"memoryInGBs":6}' --image-id "$IMG_ARM")
  case "$ID" in ocid1.instance*) echo "CRIADO: $ID"; exit 0;; esac
  head -c 400 /tmp/erro.txt

  echo "== ARM 1/12 em $AD"
  ID=$(launch "$AD" --shape VM.Standard.A1.Flex --shape-config '{"ocpus":1,"memoryInGBs":12}' --image-id "$IMG_ARM")
  case "$ID" in ocid1.instance*) echo "CRIADO: $ID"; exit 0;; esac
  head -c 400 /tmp/erro.txt

  echo "== Micro em $AD"
  ID=$(launch "$AD" --shape VM.Standard.E2.1.Micro --image-id "$IMG_X86")
  case "$ID" in ocid1.instance*) echo "CRIADO: $ID"; exit 0;; esac
  head -c 400 /tmp/erro.txt
done

echo "Sem vaga nesta rodada."
exit 0
