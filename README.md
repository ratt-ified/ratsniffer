RATSNIFFER

Ratsniffer is a user-friendly bash script designed to assist with firework configuration and general network shenanigans. Only usable in Linux (obviously) and coded entirely in an Ubuntu environment. As the name suggests, it's capable of packet sniffing, firewall junk, and a whole lot of other stuff that anybody new to network configuration would find really useful.

NOTE: Ratsniffer will only run EXPLICITLY on Ubuntu/Debian and - likely - distros derived from these sources.
Ratsniffer installs a couple packages on launch and also establishes a symlink, that way it can be run simply with 'sudo ratsniffer' rather than having to run the bash file every time.
The packages being installed can be found near the bottom of the script, marked as '##fetch any missing dependencies.'
Alternatively, you can find them in the REQUIRED_PACKAGES variable.

Use 'help' to get started.
