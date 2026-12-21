#!/usr/bin/env bash


# essential/key start-up variables + self-install


script_path="$(readlink -f "$0")"
install_path="/usr/local/bin/ratsniffer"

real_user="${SUDO_USER:-$USER}"
real_home=$(getent passwd "$real_user" | cut -d: -f6)
capture_dir="$real_home/ratsniffer_captures"
backup_dir="/var/backups/ratsniffer_backups"
last_backup=""


[ -L "$capture_dir" ] && { echo "capture_dir is a symlink, refusing to continue"; exit 1; }
mkdir -p "$capture_dir"
[ -n "$SUDO_USER" ] && chown -h "$SUDO_USER" "$capture_dir"


clear
root_perms=$EUID
local_ip=$(ip -4 -br a show up | grep -v '^lo' | awk '{print $3}' | cut -d/ -f1 | head -n 1)
version_num="0.6"
version_name="Rabid"
last_updated="21/12/2026"
improper_syntax_msg="Incorrect syntax, use help or syntax for usage - syntax_h (cmdname)"


if [ "$root_perms" -eq 0 ]; then
    if ! cmp -s "$script_path" "$install_path"; then
        rm -f "$install_path"
        install -m 755 -o root -g root "$script_path" "$install_path"
        echo "Installed 'ratsniffer' command -> $install_path"
        echo "From now on, run 'sudo ratsniffer'. After editing the script, run it once with sudo bash to update the installed copy."
    fi
fi


## ratsniffer below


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





changelog() {
cat <<EOF

version: $version_num ($version_name)
last updated: $last_updated

changelog:

- added ctrlc_on and ctrlc_off to prevent ctrl+c ending ratsniffer in certain commands
- final update/fixes before v1, ensures it'll be a stable launch
- added check_port to make sure a port is actually a valid port before doing anything with it
- typing an empty line in syntax_h now presents the available options for syntax_h
- fixed the deadman switch not working properly
- removed the deprecated status command
- added needs_root to readcap, conns and sshlog
    - reasoning: if writing them needs root, reading them should too
    - besides you're meant to use this tool in sudo anyway
- readcap now reads captures as the user, not root
- new cmd stuff
    - fwc --status (gives a full, detailed look at firewall setup) (plans to deprecate fwc --list)
        - includes:
        - firewall status - active/disabled
        - logging - on/off, low/medium/high
        - default - deny/allow incoming, deny/allow outgoing, enabled/disabled routed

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



check_port() {
local num="${1%%/*}"

case "$num" in
""|*[!0-9]*) return 0 ;;
esac

[ "${#num}" -gt 5 ] && { echo "Invalid port: $num must be between 1 and 65535"; return 1; }

if [ "$num" -lt 1 ] || [ "$num" -gt 65535 ]; then
echo "Invalid port: $num must be between 1 and 65535"
return 1
else
return 0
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
sudo -u "$real_user" tcpdump -r "$file" -n -X 2>/dev/null | less
else
sudo -u "$real_user" tcpdump -r "$file" -n 2>/dev/null | less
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
last_backup="$dest" ## remember to add for dead-man's switch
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
y|Y) fw_backup
 cp "$src"/user.rules "$src"/user6.rules /etc/ufw || return
 ufw reload
 echo "Restored $1"
 deadman ;;
*) echo "Cancelled, rules unchanged." ;;
esac
}



trace_host() {
local host amount
read -r host amount <<< "$1"

check_value "$host" || return
ctrlc_on
if [ -z "$amount" ]; then
tracepath -m 15 "$host"
else
tracepath -m "$amount" "$host"
fi
ctrlc_off
}



deadman() {
local answer revert="$1"

if [ -z "$revert" ]; then
if [ -z "$last_backup" ]; then
echo "No backup to revert to, skipping the dead-man switch."
return
fi
revert="cp '$last_backup/user.rules' '$last_backup/user6.rules' /etc/ufw/ && /usr/sbin/ufw reload"
fi

systemctl stop ratsniffer-revert.timer 2>/dev/null
systemd-run --quiet --collect --on-active=22 --timer-property=AccuracySec=1s --unit=ratsniffer-revert /bin/sh -c "$revert"

echo "WARNING: If this change cut you off, it will be undone automatically."
read -t 20 -rp "Type 'keep' or 'k' within 20 seconds to keep it: " answer

case "$answer" in
keep|k) systemctl stop ratsniffer-revert.timer
echo "Change kept." ;;
*) echo ""
echo "Not confirmed, reverting in a few seconds. . ." ;;
esac

}

ping_host() {
## not desperately needed, but handy
## means u wont have to switch out of ratsniffer
local host amount
read -r host amount <<< "$1"


check_value "$host" || return
if [ -z "$amount" ]; then
ping -c 4 "$host"
else
ping -c "$amount" "$host"
fi
}





dns_grab() {
local name="$1" result

check_value "$name" || return
result=$(getent hosts "$name")

v4=$(getent ahostsv4 "$name" | awk '{print $1}' | sort -u)
v6=$(getent ahostsv6 "$name" | awk '{print $1}' | sort -u)

if [ -z "$v4" ] && [ -z "$v6" ]; then
echo "Couldn't resolve $name -- Run 'doctor' and check DNS is set up correctly"
return
else
echo "ipv4"
echo ""
echo "$v4"
echo ""
echo "ipv6"
echo ""
echo "$v6"
fi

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


why_port() {
local port="$1" listening allowed # bash syntax is the bane of my existence
check_value "$port" || return
check_port "$port" || return


ss -tuln | grep -q ":$port "
listening=$?
doc_line $listening "something listening on $port" "start the service that should use port $port"

ufw show added | grep -qiE "allow $port($|/| )|port $port($| )" ||
ufw status verbose | grep -q "allow (incoming)"
allowed=$?
doc_line $allowed "firewall allows $port" "fwc -a $port (or fwc -A <ip> $port)"

case "$listening$allowed" in
00) echo "-> Something's running on $port and the firewall allows it."
echo " Fix: Check the connecting device, typo in the IP, or if a service is only running on 127.0.0.1" ;;
01) echo "-> Something's running on $port, but the firewall is blocking it."
echo " Fix: fwc -a $port (or fwc -A <ip> $port for only one device)" ;;
10) echo "-> Nothing is running on $port, but the firewall is fine."
echo " Fix: The program either crashed, failed to start, is running on a different port, or isn't running at all. Attempt to start the program, check the logs/status of the program, or check which port it's running on." ;;
11) echo "-> Nothing is running on $port, and the firewall is blocking it."
echo " Fix: Start the program first, then allow the port with fwc -a $port (or fwc -A <ip> $port)" ;;
*) echo "-> Couldn't check port $port properly (one of the checks hit an error)"
echo " Fix: Try running doctor to make sure ufw and ss are working." ;;
esac

}




version_paste() {
 echo "${pink}Version: $version_num ($version_name)${reset}"
 echo ""
}


help_list() {
# formatting here is weird but im not changing it


## note to self: change to an EOF at some point

 echo "Key = (cmd name) / (other cmd names) - (cmd explanation) - (cmd syntax)|(other cmd names) (any other specific args, such as -a or -h)"
 echo ""
 echo "Help - Shows a helpful list of commands - help"
 echo "Changelog - Shows the changelog for your version  of Ratsniffer - changelog"
 echo "Version - Shows the listed version number and name for Ratsniffer - version"
 echo "Exit / Quit - Exits out of Ratsniffer - exit|quit"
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
 echo "Port Diagnostics - Doctor, but for a specific port pretty much - whyport <port>"
 echo "DNS resolve - Resolves the IP address for a website - dns <domain/url/website>"
 echo "Ping - Pings an ip address four times, added just for QoL - ping <ip> [how many times]"
 echo "Trace - Trace each 'hop' on a network to reach a desired domain - trace <domain/url/website> [how many times / max hops]"
}

## trap ctrl+c to closeo ut of a command like sniff, rather than closing out of ratsniffer entirely
## which is annoying :(

ctrlc_on() {
trap 'echo' INT
}

ctrlc_off() {
trap - INT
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


## firewall stuff here
## saves you from scrolling too far

firewall_allow_and_block() {
local flag port extra answer
read -r flag port extra <<< "$1"

## note to self - port is just the name for the second argument, not strictly only for ports as shown with -d
## i could change it but i think we both know i probably wont


    case "$flag" in
        -a) check_value "$port" || return
	    check_port "$port" || return
	    ufw allow "$port" ;;
	-b) check_value "$port" || return
	    check_port "$port" || return
	    fw_backup
	    ufw deny "$port" && deadman ;;
	-B) check_value "$port" || return
	    [ -n "$extra" ] && { check_value "$extra" || return; }
	    fw_backup
	    if [ -z "$extra" ]; then
	    ufw insert 1 deny from "$port"
	    else
	    ufw insert 1 deny from "$port" to any port "$extra"
	    fi && deadman ;;
	-A) check_value "$port" || return
	    if [ -z "$extra" ]; then
	    ufw insert 1 allow from "$port"
	    else
	    ufw insert 1 allow from "$port" to any port "$extra"
	    fi ;;
	-d) check_value "$port" || return
	    fw_backup
	    ufw delete "$port" && deadman ;;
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
	[ -n "$extra" ] && { check_value "$extra" || return; }
	fw_backup
	if [ -z "$extra" ]; then
	ufw limit "$port"
	else
	ufw insert 1 limit from "$port" to any port "$extra"
	fi
	deadman ;;
	--default) check_value "$port" || return
		case "$port" in
		deny) read -rp "Deny all incoming traffic except anything explicitly allowed? (Y/N) " answer
		      case "$answer" in
		      Y|y) ufw default deny incoming && deadman "/usr/sbin/ufw default allow incoming" ;;
		      N|n) echo "Operation cancelled. No rules changed." ;;
		      *) echo "Unknown option -- No rules changed." ;;
		      esac ;;
		allow) read -rp "Allow all incoming traffic except anything explicitly blocked? (Y/N) " answer
		       case "$answer" in
		       Y|y)fw_backup
		           ufw default allow incoming ;;
		       N|n) echo "Operation cancelled. No rules changed." ;;
		       *) echo "Unknown option -- No rules changed." ;;
		       esac ;;
		*) echo "Unknown option: $port (try: fwc --default allow or fwc --default deny)" ;;
		esac ;;
	--status) ufw status verbose ;;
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
ufw enable && deadman "/usr/sbin/ufw disable"
}


syntax_help() {
local cmd_help
read -r cmd_help <<< "$1"

if [ -z "$cmd_help" ]; then
echo "Incorrect Syntax - use 'syntax_h (cmdname)' and any command from 'help' that requires further arguments."
echo "If you did type a valid command, it's likely that it doesn't require any further arguments. Worth a check."
echo ""
echo "Available commands: fwc // sniff // ports // conns // readcap"
echo ""
return
fi

echo "Key:"
echo "(cmd arg) <required> [not required arg]"
echo ""
case "$cmd_help" in
fwc) echo "Syntax: -a <port> (allow) // -b <port> (block) // -d <rule> ((firewall rules can be found by using fwc --list)) (delete) // --enable (enable firewall) // --disable (disable firewall) // --enablelogs (enables firewall logs) // --disablelogs (disables firewall logs) // --loglevel <low|medium|high> // --logs [top] (lets you view top offenders) // -B <ipaddress> [port] (blocks ip, all ports or just one) // -A <ip> [port] (allows ip, all ports or just one) // --backup (Backs up your firewall config rules) // --restore (Restores from listed backups, could also be used to import rulesets so long as it has both ipv4 and 6 provided) // --list (replaces 'status' cmd, lists firewall rules) // --limit [ip] <port> (rate-limits a specific port or ip) // --default <allow / deny> (configures default firewall rule, allow = everything not blocked can come in, deny = everything is blocked except specific rules) // --status (expanded version of --list, shows firewall status, logging, and default rules)" ;;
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
# ratsniffer's golden child
if [ "$root_perms" -ne 0 ]; then
                echo "WARNING - This command requires root to run. Rerun ratsniffer with 'sudo ratsniffer' to run as root."
		return 1
fi
return 0

}


ratt_mascot_gallery() {
# just something nice to have really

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
REQUIRED_PACKAGES="ufw tcpdump iproute2 fortune-mod iputils-ping iputils-tracepath"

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
        sniff) needs_root && sniff_port_func "$args" ;;
        netstat|ports) show_ports "$args" ;;
        ips|ip|myip) ip -4 -br a ;;
	syntax_h) syntax_help "$args" ;;
	fwc) needs_root && firewall_allow_and_block "$args" ;;
	ratt) ratt_mascot_gallery "$args" ;;
	qwertyuiop|qwerty|asdfghjkl|zxcvbnm) echo "Bored? Try the 'ratt' command!" ;;
	sshlog|sshlogs) needs_root && ssh_log ;;
	conns) needs_root && show_conns "$args" ;;
	readcap) needs_root && readCaptureSniff "$args" ;;
	credits) show_credits ;;
	portsheet) port_cheatsheet ;;
	doctor) needs_root && showDoctor ;;
	whyport) needs_root && why_port "$args" ;;
	dns) dns_grab "$args" ;;
	trace) trace_host "$args" ;;
	ping) ping_host "$args" ;;
	changelog) changelog ;;
        exit|quit) break ;;
        "")    ;;  # empty line, just re-prompt
        *)     echo "Unknown command: $cmd" ;;
    esac
done
