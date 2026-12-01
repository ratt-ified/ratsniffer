#!/usr/bin/env bash

clear
root_perms=$EUID
local_ip=$(ip -4 -br a show up | grep -v '^lo' | awk '{print $3}' | cut -d/ -f1 | head -n 1)
version_num="1.1"
version_name="Rabid"
last_updated="1/12/2026"

show_banner() {
  local grey=$'\e[1;37m' pink=$'\e[1;35m' reset=$'\e[0m'
  printf '%s' "$grey"
  cat <<'EOF'
                    _..------.._
         __     _.-'            '-.
        (  )_.-'                   '.
     _.-'`'                          \
  =*___   o                           |
   vv   \ _                           /
      M_/'--.._   _..------.._ _  _.-'
              \ \         \ \     '-.__
             _/_/        _/_/           '--.__
                                             '--..__..--~
EOF
  printf '%s\n        [  R A T S N I F F E R  ]\n\n%s' "$pink" "$reset"
  echo "${pink}        Version:${reset} $version_num ($version_name)"
  echo "${pink}        Last Updated:${reset} $last_updated"
  echo "        IP: $local_ip"
  echo ""
if [ "$root_perms" -ne 0 ]; then
		echo "WARNING - Ratsniffer was not ran as root, some commands might not work as intended or might not work at all. Please rerun the script with Sudo or as a superuser."
	fi
}

version_paste() {
 echo "${pink}Version: $version_num ($version_name)${reset}"
 echo ""
}


help_list() {
 echo "Key = (cmd name) / (other cmd names) - (cmd explanation) - (cmd syntax)|(other cmd names)"
 echo ""
 echo "Help - Shows a helpful list of commands - help"
 echo "Version - Shows the listed version number and name for Ratsniffer - version"
 echo "Exit / Quit - Exits out of Ratsniffer - exit|quit"
 echo "Status - Generic firewall status command - status"
 echo "Netstat / Show ports - Does what it says on the tin - netstat|ports"
 echo "whoami / My IP - Shows your own IPs, helpful if you use tailscale for SSH - ips|ip|whoami"
 echo "Port Sniffing / Sniff - Sniffs network traffic on a selected port, works well with netstat - sniff $args (where 'args' is the port number"

}


show_ports() {
if [ "$1" = "-a" ]; then
ss -tulpn
else
ss -tuln
fi
}




show_banner

##fetch any missing dependencies
PACKAGES_TO_INSTALL=""
REQUIRED_PACKAGES="ufw tcpdump iproute2"

for pkg in $REQUIRED_PACKAGES; do
	if ! dpkg -s "$pkg" &> /dev/null; then
		PACKAGES_TO_INSTALL="$PACKAGES_TO_INSTALL $pkg"
	fi
done

if [ -n "$PACKAGES_TO_INSTALL" ]; then
	echo "Installing missing packages:$PACKAGES_TO_INSTALL"
	sudo apt update && sudo apt install -y $PACKAGES_TO_INSTALL
else
	echo "All packages already installed"
fi

while true; do
    read -erp "ratt> " cmd args

    case "$cmd" in
        help)  help_list ;;
        version) version_paste ;;
	status) ufw status ;;
        sniff) tcpdump -i any port "$args" ;;
        netstat|ports) show_ports ;;
        ips|ip|whoami) ip -4 -br a ;;
        exit|quit) break ;;
        "")    ;;  # empty line, just re-prompt
        *)     echo "Unknown command: $cmd" ;;
    esac
done
