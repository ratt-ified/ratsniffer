# RATSNIFFER


Ratsniffer is a user-friendly bash script designed to assist with firewall configuration and general network shenanigans. Only usable in Linux (obviously) and coded entirely in an Ubuntu environment. As the name suggests, it's capable of packet sniffing, firewall junk, and a whole lot of other stuff that anybody new to network configuration would find really useful.


It essentially works as a 'hub' rather than its own independent tool, allowing complex and long-dragging commands to be simplified in a clean, tidy, and readable format, allowing versatility to both casual users trying to get into networking and more advanced users configuring a firewall.


Use 'help' to get started. If the tool seems relatively incomplete, that's because it is. Version 0 "Rabid" serves more as a beta test launch, and feedback is not only appreciated but also welcomed. Leave it as a friendly comment of what you think would be interesting, needed or otherwise cool to have.


For first launch, run it as 'sudo bash ./ratsniffer.sh'



## NOTES


Ratsniffer will only run EXPLICITLY on Ubuntu/Debian and - likely - distros derived from these sources.
Ratsniffer installs a couple packages on launch and also creates a root-owned copy of itself to /usr/local/bin, that way it can be run simply with 'sudo ratsniffer' rather than having to run the bash file every time.
The packages being installed can be found in the REQUIRED_PACKAGES variable or viewed with the 'credits' command.

To update Ratsniffer, run the newly installed bash script and delete the old one. The files will be replaced and the 'sudo ratsniffer' shortcut will stay the same. This can also downgrade. Rules, backups and captures all remain regardless.


Be careful when enabling firewall over SSH. If no SSH rule exists, you can - and likely will - lock yourself out. Ratsniffer does warn you, but it's worth double-checking with 'fwc -a 22' first.


'sniff <port> -s' saves .pcap files to captures/, which can be easily accessed through Wireshark or read with 'readcap'.

'fwc --backup' saves your firewall rules to /var/backups/ratsniffer_backups (root-only), and 'fwc --restore' lists or restores them.

Use 'help' for the command list, and 'syntax_h <command>' for a command's full options.

Until I can be bothered to implement some kind of 'mousetrap' command, uninstalling ratsniffer is generally pretty easy. You delete the main ratt folder, then delete the copies it makes of itself using the commands below. It's also worth noting that uninstalling ratsniffer does NOT uninstall any sort of configuration you've done using the tools.


sudo rm /usr/local/bin/ratsniffer


sudo rm -r /var/backups/ratsniffer_backups # optional: your firewall backups, can keep these if you want


rm -r ~/ratsniffer_captures        # optional: your captures


## LICENSE


This GitHub project is licensed under GPL-3.0, see LICENSE. To tl;dr, use and modify the project if you want, but credit me. Any version you share must stay open source under GPL-3.0. It isn't exactly fair if Mousesmeller is closed source, is it?

A link back to Ratsniffer is also appreciated, too.







