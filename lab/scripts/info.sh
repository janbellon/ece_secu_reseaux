#!/usr/bin/env bash
# Etat du lab : noeuds containerlab, pont OVS, adresses et acces depuis l'hote.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

PREFIX="clab-ctf"
NODES=(gw lb web bastion grafana loki mimir alloy attacker)

containerlab inspect -t ctf.clab.yml || true

echo
echo "Pont OVS br-ctf :"
if ovs-vsctl br-exists br-ctf 2>/dev/null; then
  ovs-vsctl --format=table --columns=name,tag,trunks list Port
  if ovs-ofctl dump-flows br-ctf | grep -qi 'actions=normal'; then
    echo "Commutation active."
  else
    echo "Commutation bloquee (post-deploy non applique)."
  fi
else
  echo "  absent"
fi

echo
echo "Interfaces des noeuds (eth1 = plan de donnees, eth0 = gestion) :"
for n in "${NODES[@]}"; do
  pid="$(podman inspect -f '{{.State.Pid}}' "$PREFIX-$n" 2>/dev/null || echo 0)"
  if [ "${pid:-0}" = 0 ]; then
    printf '  %-9s arrete\n' "$n"
    continue
  fi
  eth1="$(nsenter -t "$pid" -n ip -br -4 addr | awk '$1 ~ /^eth1/ {printf "%s ", $3}')"
  eth0="$(nsenter -t "$pid" -n ip -br link show eth0 2>/dev/null | awk '{print $2}')"
  mtu="$(nsenter -t "$pid" -n ip -o link show eth1 2>/dev/null | grep -o 'mtu [0-9]*' | cut -d' ' -f2)"
  printf '  %-9s eth1 %-42s mtu %-5s eth0 %s\n' "$n" "${eth1:-sans adresse}" "${mtu:-?}" "${eth0:-absente}"
done

echo
echo "Enregistrements ctf.local dans /etc/hosts de l'hote :"
sed -n '/^# BEGIN ctf-lab$/,/^# END ctf-lab$/{/^#/d;s/^/  /;p}' /etc/hosts | grep . || echo "  aucun (make post-deploy)"

echo
echo "Acces depuis l'hote (CA : lab/pki/ca.crt) :"
echo "  Grafana  https://grafana.ctf.local  admin / $(cat .grafana-admin-password 2>/dev/null || echo '?')"
echo "  Depot    https://apt.ctf.local"
echo "  Bastion  ssh deploy@bastion.ctf.local"
