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
version_num="0.4"
version_name="Rabid"
last_updated="10/12/2026"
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


show_credits() {
cat <<EOF

	~ R A T S N I F F E R ~

   made by: ratt_ified
   version: $version_num ($version_name) -- the 600th line added to this script!
   built on: $REQUIRED_PACKAGES
   licensed: GPL-3.0

EOF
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
tcpdump -r "$file" -n -X 2>/dev/null | less
else
tcpdump -r "$file" -n 2>/dev/null | less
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
mkdir -p "$dest" || return
chmod 700 "$backup_dir"
cp /etc/ufw/user.rules /etc/ufw/user6.rules "$dest"/ || return

echo "Backup saved to: $dest"
}


fw_restore() {
local src="$backup_dir/$1" answer

if [ -z "$1" ]; then
if [ -d "$backup_dir" ]; then
echo "Available backups:"
ls "$backup_dir"
else
echo "No backups yet, try fwc --backup"
return
fi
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
 echo "Status - Generic firewall status command (DEPRECATED: Use fwc --list) - status"
 echo "Netstat / Show ports - Does what it says on the tin - netstat|ports (-a = Advanced)"
 echo "My IP - Shows your own IPs, helpful if you use tailscale for SSH - ips|ip|myip"
 echo "Port Sniffing / Sniff - Sniffs network traffic on a selected port, works well with netstat - sniff <portnumber> [-s]"
 echo "Firewall Control - Allows you to configure firewall rules, backups and logs - fwc <flag> [value]"
 echo "Syntax Help - Provides a handy way to collect syntax rules for commands - syntax_h <cmdnamehere>"
 echo "SSH Logs - Scans ssh logs to detect failed or invalid user attempts - sshlog"
 echo "Connections - Shows who your PC is currently connected to - conns [-a]"
 echo "Read Capture - Opens a saved 'sniff' capture, -x shows the packet contents - readcap [name] [-x]"
 echo "Credits - Shows the credits - credits"
 echo "Port Cheatsheet - Loads a helpful 'cheatsheet' for ports - portsheet"
 echo "Doctor - A general diagnosis command for networking - doctor"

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
	--list) ufw status numbered ;;
	--limit) check_value "$port" || return
	if [ -z "$extra" ]; then
	ufw limit "$port"
	else
	ufw insert 1 limit from "$port" to any port "$extra"
	fi ;;
        "") echo "$improper_syntax_msg"   ;;  # empty line, just re-prompt ;;
        *)     echo "Unknown argument: $flag, check syntax_h" ;;
    esac
}

doc_line() {

if [ "$1" -eq 0 ]; then
echo "[✓] $2"
else
echo "[x] $2 -> $3"
fi
}

showDoctor() {

## ran as root?
[ "$root_perms" -eq 0 ]
doc_line $? "running as root" "restart with: sudo ratsniffer"


## firewall enabled?
ufw status | grep -q "Status: active"
doc_line $? "firewall active" "fwc --enable"


## logging on?
ufw status verbose | grep -q "Logging: on"
doc_line $? "logging on" "fwc --enablelogs"

## SSH rule?
ufw show added | grep -qiE "port 22($| )|allow 22($|/| )|ssh|tailscale0"
doc_line $? "ssh rule added" "fwc -A <ip> 22"

## gateway reachable?
local gw
gw=$(ip route | awk '/default/ {print $3; exit}')
ping -c 1 -W 1 "$gw" &>/dev/null
doc_line $? "gateway reachable (${gw:-none found})" "check your network cable / Wi-Fi"

## internet?
ping -c 1 -W 2 1.1.1.1 &>/dev/null
doc_line $? "internet connected" "check your internet connection"

## DNS?
getent hosts google.com >/dev/null
doc_line $? "DNS resolving" "check resolvectl status"


## SSH server running? / anything listening on port 22?
systemctl is-active --quiet ssh || systemctl is-active --quiet ssh.socket
doc_line $? "SSH running" "sudo systemctl start ssh (fine if you aren't actively using SSH)"


## is rdp running?
local rdp_port p
rdp_port=$(ss -tlnp | grep -iE "gnome-remote|xrdp" | awk '{print $4}' | grep -o '[0-9]*$' | sort -u)

if [ -n "$rdp_port" ]; then
## rdp found, woohoo
for p in $rdp_port; do
ufw show added | grep -qiE "allow $p($|/| )|port $p($| )|tailscale0"
doc_line $? "RDP rule for port $p" "fwc -A <ip> $p"
done
else
echo "[-] RDP not running (skipped)"
fi

}


ssh_check_fwc() {
if ! ufw show added | grep -qiE "port 22($| )|allow 22($|/| )|ssh|tailscale0"; then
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

echo "Key:"
echo "(cmd arg) <required> [not required arg]"
echo ""
case "$cmd_help" in
fwc) echo "Syntax: -a <port> (allow) // -b <port> (block) // -d <rule> ((firewall rules can be found by using fwc --list)) (delete) // --enable (enable firewall) // --disable (disable firewall) // --enablelogs (enables firewall logs) // --disablelogs (disables firewall logs) // --loglevel <low|medium|high> // --logs [top] (lets you view top offenders) // -B <ipaddress> [port] (blocks ip, all ports or just one) // -A <ip> [port] (allows ip, all ports or just one) // --backup (Backs up your firewall config rules) // --restore (Restores from listed backups, could also be used to import rulesets so long as it has both ipv4 and 6 provided) // --list (replaces 'status' cmd, lists firewall rules) // --limit [ip] <port> (rate-limits a specific port or ip)" ;;
sniff) echo "Syntax: sniff <port> // sniff <port> -s (saves to ~/ratsniffer_captures, read with readcap)" ;;
ports) echo "Syntax: ports // ports -a (shows programs)" ;;
conns)echo "Syntax: conns // conns -a (shows programs)" ;;
readcap) echo "Syntax: readcap (lists captures available) // readcap <name> // readcap <name> -x" ;;
*) echo "No syntax info for that command." ;;
esac
}


port_cheatsheet() {
cat <<'EOF'
Key: (!) = risky/commonly attacked ports, wise to keep closed

Port Number (!) - Protocol - What it does



Web/Internet Stuff

80 - TCP - HTTP: unencrypted web traffic
443 - TCP - HTTPS: encrypted web traffic
53 - UDP/TCP - DNS service
123 - UDP - NTP clock syncing
67/68 - UDP - DHCP

Remote Access Stuff

22 - TCP - SSH
23 (!) - TCP - telnet
3389 (!) - TCP - RDP/Remote Desktop
5900 (!) - TCP - VNC/Remote Desktop
41641 - UDP - Tailscale's encrypted tunnel

File Sharing Stuff

21 (!) - TCP - FTP (Unencrypted file sharing)
445 (!) - TCP - SMB (Windows file sharing)
2049 - TCP - NFS (Linux file sharing)

Email Stuff

25 - TCP - SMTP (Server-to-server mail service)
587 - TCP - SMTP submission (SMTP, but done from an app)
993 - TCP - IMAP (reading mail)

Database Stuff (ideally should all be closed)

3306 (!) - TCP - MySQL/MariaDB
5432 (!) - TCP - PostgreSQL
6379 (!) - TCP - Redis
27017 (!) - TCP - MongoDB

Local Network Stuff

1900 - UDP - SSDP/UPnP (Device discovery)
5353 - UDP - mDNS (.local names, printers, airplay, etc)
137-139 (!) - UDP/TCP - NetBIOS (old Windows network names)

Development and Testing Stuff

8080 / 8000 / 3000 / 5000 - TCP - common test web servers


Port Ranges

0-1023 - well-known ports (standard services, need root to listen on)
1024-49151 - registered ports (apps, databases, games, etc)
49152-65535 - ephemeral ports (random ports used for outgoing connections)


Not listed? Run: "grep -w <port> /etc/services" in your terminal

EOF
}


needs_root() {

if [ "$root_perms" -ne 0 ]; then
                echo "WARNING - This command requires root to run. Rerun ratsniffer with 'sudo ratsniffer' to run as root."
		return 1
fi
return 0

}


ratt_mascot_gallery() {
local num
read -r num <<< "$1"

case "$num" in
0) ratt_mascot_load_v0 ;;
*) echo "Available mascots - 0" ;;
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
REQUIRED_PACKAGES="ufw tcpdump iproute2 fortune-mod iputils-ping"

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
	status) echo "Deprecated command: try fwc --list" ;;
        sniff) needs_root && sniff_port_func "$args" ;;
        netstat|ports) show_ports "$args" ;;
        ips|ip|myip) ip -4 -br a ;;
	syntax_h) syntax_help "$args" ;;
	fwc) needs_root && firewall_allow_and_block "$args" ;;
	ratt) ratt_mascot_gallery "$args" ;;
	qwertyuiop|qwerty|asdfghjkl|zxcvbnm) echo "Bored? Try the 'ratt' command!" ;;
	sshlog|sshlogs) ssh_log ;;
	conns) show_conns "$args" ;;
	readcap) readCaptureSniff "$args" ;;
	credits) show_credits ;;
	portsheet) port_cheatsheet ;;
	doctor) needs_root && showDoctor ;;
        exit|quit) break ;;
        "")    ;;  # empty line, just re-prompt
        *)     echo "Unknown command: $cmd" ;;
    esac
done
