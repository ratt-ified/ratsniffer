#!/usr/bin/env bash


script_dir=$(dirname "$(readlink -f "$0")")
script_path="$(readlink -f "$0")"
capture_dir="$script_dir/captures"
link_path="/usr/local/bin/ratsniffer"
mkdir -p "$capture_dir"

clear
root_perms=$EUID
local_ip=$(ip -4 -br a show up | grep -v '^lo' | awk '{print $3}' | cut -d/ -f1 | head -n 1)
version_num="0.2"
version_name="Rabid"
last_updated="2/12/2026"
improper_syntax_msg="Incorrect syntax, use help or syntax for usage - syntax (cmdname)"

if [ "$root_perms" -eq 0 ]; then
	if [ "$(readlink "$link_path")" != "$script_path" ]; then
		chmod +x "$script_path"
		ln -sf "$script_path" "$link_path"
		echo "Installed 'ratsniffer' command -> $script_path"
		echo "From now on, feel free to run 'sudo ratsniffer' instead of executing the bash script."
	fi
fi

show_banner() {
  local grey=$'\e[1;37m' pink=$'\e[1;35m' reset=$'\e[0m'
  printf '%s' "$grey"
  cat <<'EOF'
                    _..------.._
         __     _.-'            '-.
        (  )_.-'                   '.
     _.-'`'                          \
  =*___   o                           |
   vv   \                             /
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

check_value() {
[ -z "$1" ] && { echo "$improper_syntax_msg"; return 1; }
return 0
}


sniff_port_func() {
if [ -z "$1" ]; then
	echo "Usage: sniff <port number>"
	return
fi
tcpdump -i any port "$1"
}




version_paste() {
 echo "${pink}Version: $version_num ($version_name)${reset}"
 echo ""
}


help_list() {
 echo "Key = (cmd name) / (other cmd names) - (cmd explanation) - (cmd syntax)|(other cmd names) (any other specific args, such as -a or -h)"
 echo ""
 echo "Help - Shows a helpful list of commands - help"
 echo "Version - Shows the listed version number and name for Ratsniffer - version"
 echo "Exit / Quit - Exits out of Ratsniffer - exit|quit"
 echo "Status - Generic firewall status command - status"
 echo "Netstat / Show ports - Does what it says on the tin - netstat|ports (-a = Advanced)"
 echo "My IP - Shows your own IPs, helpful if you use tailscale for SSH - ips|ip|myip"
 echo "Port Sniffing / Sniff - Sniffs network traffic on a selected port, works well with netstat - sniff $portnumber"
 echo "Firewall Controls - Allows you to configure firewall rules - fwc"
 echo "Syntax Help - Provides a handy way to collect syntax rules for commands - syntax_h $cmdnamehere"

}


show_ports() {
if [ "$1" = "-a" ]; then
ss -tulpn
else
ss -tuln
fi
}


firewall_allow_and_block() {
local flag port
read -r flag port <<< "$1"

## note to self - port is just the name for the second argument, not strictly only for ports as shown with -d
## i could change it but i think we both know i probably wont

if [ -z "$port" ]; then
echo "$improper_syntax_msg"
return
fi

    case "$flag" in
        -a) check_value "$port" || return
	    ufw allow "$port" ;;
	-b) check_value "$port" || return
	    ufw deny "$port" ;;
	-d) check_value "$port" || return
	    ufw delete "$port" ;;
	--enable) ufw enable ;;
	--disable) read -rp "Disable the firewall? (y/N)" answer
		   case "$answer" in
			y|Y) ufw disable ;;
			*) echo "Cancelled, firewall still on." ;;
		  esac ;; ## reusable internal case, really handy for future confirmation messages
        "")    ;;  # empty line, just re-prompt ;;
        *)     echo "Unknown argument: $flag, check syntax_h" ;;
    esac
}


syntax_help() {
local cmd_help
read -r cmd_help <<< "$1"

if [ -z "$cmd_help" ]; then
echo "Incorrect Syntax - use 'syntax (cmdname)' and any command from 'help' that requires further arguments."
echo "If you did type a valid command, it's likely that it doesn't require any further arguments. Worth a check."
return
fi


case "$cmd_help" in
fwc) echo "Syntax: -a $port (allow) // -b $port (block) // -d $rule ((firewall rules can be found by using status command)) (delete)" ;;
netstat|ports) echo "Syntax: -a (advanced)" ;;
"") ;; #empty line, just re-prompt
esac
}


ratt_mascot_load() {
  cat <<'EOF'
                    _..------.._
         __     _.-'            '-.
        (  )_.-'                   '.
     _.-'`'                          \
  =*___   o                           |
   vv   \                             /
      M_/'--.._   _..------.._ _  _.-'
              \ \         \ \     '-.__
             _/_/        _/_/           '--.__
                                             '--..__..--~
EOF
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
        sniff) sniff_port_func "$args" ;;
        netstat|ports) show_ports "$args" ;;
        ips|ip|myip) ip -4 -br a ;;
	syntax_h) syntax_help "$args" ;;
	fwc) firewall_allow_and_block "$args" "$args" ;;
	ratt) ratt_mascot_load ;;
        exit|quit) break ;;
        "")    ;;  # empty line, just re-prompt
        *)     echo "Unknown command: $cmd" ;;
    esac
done
