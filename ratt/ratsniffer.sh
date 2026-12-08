#!/usr/bin/env bash


script_path="$(readlink -f "$0")"
install_path="/usr/local/bin/ratsniffer"

real_user="${SUDO_USER:-$USER}"
real_home=$(getent passwd "$real_user" | cut -d: -f6)
capture_dir="$real_home/ratsniffer_captures"
backup_dir="/var/backups/ratsniffer_backups"

[ -L "$capture_dir" ] && { echo "capture_dir is a symlink, refusing to continue"; exit 1; }
mkdir -p "$capture_dir"
[ -n "$SUDO_USER" ] && chown -h "$SUDO_USER" "$capture_dir"


clear
root_perms=$EUID
local_ip=$(ip -4 -br a show up | grep -v '^lo' | awk '{print $3}' | cut -d/ -f1 | head -n 1)
version_num="0.3"
version_name="Rabid"
last_updated="8/12/2026"
improper_syntax_msg="Incorrect syntax, use help or syntax for usage - syntax_h (cmdname)"


if [ "$root_perms" -eq 0 ]; then
    if ! cmp -s "$script_path" "$install_path"; then
        rm -f "$install_path"
        install -m 755 -o root -g root "$script_path" "$install_path"
        echo "Installed 'ratsniffer' command -> $install_path"
        echo "From now on, run 'sudo ratsniffer'. After editing the script, run it once with sudo bash to update the installed copy."
    fi
fi



show_banner() {
  local grey=$'\e[1;37m' pink=$'\e[1;35m' reset=$'\e[0m' splash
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
  splash=$(/usr/games/fortune -s 2>/dev/null)
  echo "$splash"
  echo ""
if [ "$root_perms" -ne 0 ]; then
		echo "WARNING - Ratsniffer was not ran as root, some commands might not work as intended or might not work at all. Please rerun the script with Sudo or as a superuser."
	fi
}

check_value() {
[ -z "$1" ] && { echo "$improper_syntax_msg"; return 1; }
case "$1" in
-*) echo "$improper_syntax_msg"; return 1 ;;
esac
return 0
}


sniff_port_func() {
local port option
read -r port option <<< "$1"

if [ -z "$port" ]; then
	echo "Usage: sniff <port number>"
	return
fi

case "$port" in
-*) echo "Usage: sniff <port number>"; return;;
esac

local timestamp file
timestamp=$(date +%Y-%m-%d_%H-%M-%S)
file="$capture_dir/ratsniffer_${port}_${timestamp}.pcap"

if [ "$option" = "-s" ]; then
tcpdump -i any port "$port" -w "$file" --print
[ -n "$SUDO_USER" ] && chown -h "$SUDO_USER" "$file"
echo "Capture saved to: $file"
else
tcpdump -i any port "$port"
fi
}


readCaptureSniff() {
local name option file
read -r name option <<< "$1"
file="$capture_dir/$name"

if [ -z "$name" ]; then
echo "Available captures:"
ls "$capture_dir"
echo ""
echo "Usage: readcap <capture name> [-x]"
return
fi

case "$name" in
*/*|.|..|-*) echo "Invalid capture name"; return ;;
esac

if [ ! -f "$file" ]; then
echo "No capture called $name"
return
fi

if [ "$option" = "-x" ]; then
tcpdump -r "$file" -n -X | less
else
tcpdump -r "$file" -n | less
fi

}


show_logs_fw() {
local log_file="/var/log/ufw.log"

if [ ! -f "$log_file" ]; then
echo "No ufw log found, is logging enabled? (fwc --enablelogs)"
return
fi

grep "UFW BLOCK" "$log_file" | tail -n 20
}


ssh_log() {
local auth_file="/var/log/auth.log" results

if [ -f "$auth_file" ]; then
results=$(grep -E "Failed|Invalid user" "$auth_file" | tail -n 20)
else
results=$(journalctl -u ssh | grep -E "Failed|Invalid user" | tail -n 20)
fi

if [ -z "$results" ]; then
echo "No failed ssh attempts found."
else
echo "$results"
fi

}


fw_backup() {
local timestamp dest
timestamp=$(date +%Y-%m-%d_%H-%M-%S)
dest="$backup_dir/ufw_${timestamp}"
mkdir -p "$dest"
chmod 700 "$backup_dir"
cp /etc/ufw/user.rules /etc/ufw/user6.rules "$dest"/ || return

echo "Backup saved to: $dest"
}


fw_restore() {
local src="$backup_dir/$1" answer

if [ -z "$1" ]; then
echo "Available backups:"
ls "$backup_dir"
echo ""
echo "Usage: fwc --restore <backup name>"
return
fi

case "$1" in
*/*|.|..) echo "Invalid backup name"; return ;;
esac

if [ ! -d "$src" ]; then
echo "No backup available called $1"
return
fi

read -rp "Restore $1? Current rules will be replaced. (y/N) " answer
case "$answer" in
y|Y) cp "$src"/user.rules "$src"/user6.rules /etc/ufw || return
ufw reload
echo "Restored $1" ;;
*) echo "Cancelled, rules unchanged." ;;
esac
}




show_top_offenders() {
local log_file="/var/log/ufw.log"

if [ ! -f "$log_file" ]; then
echo "No ufw log found, is logging enabled? (fwc --enablelogs)"
return
fi

grep "UFW BLOCK" "$log_file" |
grep -o "SRC=[0-9.]*" |
cut -d= -f2 |
sort |
uniq -c |
sort -nr |
head -n 10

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
 echo "Port Sniffing / Sniff - Sniffs network traffic on a selected port, works well with netstat - sniff <portnumber> [-s]"
 echo "Firewall Control - Allows you to configure firewall rules, backups and logs - fwc <flag> [value]"
 echo "Syntax Help - Provides a handy way to collect syntax rules for commands - syntax_h <cmdnamehere>"
 echo "SSH Logs - Scans ssh logs to detect failed or invalid user attempts - sshlog"
 echo "Connections - Shows who your PC is currently connected to - conns [-a]"
 echo "Read Capture - Opens a saved 'sniff' capture, -x shows the packet contents - readcap [name] [-x]"

}


show_ports() {
## show_ports, older brother of show_conns

if [ "$1" = "-a" ]; then
ss -tulpn
else
ss -tuln
fi
}


show_conns() {
## show_conns, younger brother of show_ports

if [ "$1" = "-a" ]; then
ss -tnp state established
else
ss -tn state established
fi

}


firewall_allow_and_block() {
local flag port extra answer
read -r flag port extra <<< "$1"

## note to self - port is just the name for the second argument, not strictly only for ports as shown with -d
## i could change it but i think we both know i probably wont


    case "$flag" in
        -a) check_value "$port" || return
	    ufw allow "$port" ;;
	-b) check_value "$port" || return
	    ufw deny "$port" ;;
	-B) check_value "$port" || return
	    if [ -z "$extra" ]; then
	    ufw insert 1 deny from "$port"
	    else
	    ufw insert 1 deny from "$port" to any port "$extra"
	    fi ;;
	-A) check_value "$port" || return
	    if [ -z "$extra" ]; then
	    ufw insert 1 allow from "$port"
	    else
	    ufw insert 1 allow from "$port" to any port "$extra"
	    fi ;;
	-d) check_value "$port" || return
	    ufw delete "$port" ;;
	--enable) ssh_check_fwc ;;
	--disable) read -rp "Disable the firewall? (y/N) " answer
		   case "$answer" in
			y|Y) ufw disable ;;
			*) echo "Cancelled, firewall still on." ;;
		   esac ;; ## reusable internal case, really handy for future confirmation messages
	--enablelogs) ufw logging on ;;
	--disablelogs) ufw logging off ;;
	--loglevel) check_value "$port" || return
		    ufw logging "$port"  ;;
	--logs) case "$port" in
		"") show_logs_fw ;;
		top) show_top_offenders ;;
		*) echo "Unknown option: $port (try: fwc --logs or fwc --logs top) " ;;
		esac ;;
        --backup) fw_backup ;;
        --restore) fw_restore "$port" ;;
        "") echo "$improper_syntax_msg"   ;;  # empty line, just re-prompt ;;
        *)     echo "Unknown argument: $flag, check syntax_h" ;;
    esac
}


ssh_check_fwc() {
if ! ufw show added | grep -q "22"; then
	echo "WARNING: no SSH rule found, you may lose remote access if that's what you're using!"
fi
ufw enable
}


syntax_help() {
local cmd_help
read -r cmd_help <<< "$1"

if [ -z "$cmd_help" ]; then
echo "Incorrect Syntax - use 'syntax_h (cmdname)' and any command from 'help' that requires further arguments."
echo "If you did type a valid command, it's likely that it doesn't require any further arguments. Worth a check."
return
fi


case "$cmd_help" in
fwc) echo "Syntax: -a <port> (allow) // -b <port> (block) // -d <rule> ((firewall rules can be found by using status command)) (delete) // --enable (enable firewall) // --disable (disable firewall) // --enablelogs (enables firewall logs) // --disablelogs (disables firewall logs) // --loglevel <low|medium|high> // --logs [top] (lets you view top offenders) // -B <ipaddress> [port] (blocks ip, all ports or just one) // -A <ip> [port] (allows ip, all ports or just one) // --backup (Backs up your firewall config rules) // --restore (Restores from listed backups, could also be used to import rulesets so long as it has both ipv4 and 6 provided)" ;;
sniff) echo "Syntax: sniff <port> // sniff <port> -s (saves to ~/ratsniffer_captures, read with readcap)" ;;
ports) echo "Syntax: ports // ports -a (shows programs)" ;;
conns)echo "Syntax: conns // conns -a (shows programs)" ;;
readcap) echo "Syntax: readcap (lists captures available) // readcap <name> // readcap <name> -x" ;;
*) echo "No syntax info for that command." ;;
esac
}


ratt_mascot_load_v0() {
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
REQUIRED_PACKAGES="ufw tcpdump iproute2 fortune-mod"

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
	fwc) firewall_allow_and_block "$args" ;;
	ratt) ratt_mascot_load_v0 ;;
	qwertyuiop|qwerty|asdfghjkl|zxcvbnm) echo "Bored? Try the 'ratt' command!" ;;
	sshlog|sshlogs) ssh_log ;;
	conns) show_conns "$args" ;;
	readcap) readCaptureSniff "$args" ;;
        exit|quit) break ;;
        "")    ;;  # empty line, just re-prompt
        *)     echo "Unknown command: $cmd" ;;
    esac
done
