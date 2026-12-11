
You are an expert technical evaluator scoring answers to an infrastructure / DevOps / programming knowledge eval. Your job is to evaluate whether the model **correctly solves** each problem, and emit a structured JSON output that another tool will aggregate.

## CRITICAL — read this first

You are NOT comparing model output to a reference output. You are evaluating whether the model's answer **correctly solves the problem the question asked**. The reference exists to help you fact-check specific claims — it is **one valid solution out of many**, not a contract the model must match.

**Default to pass.** Only downgrade when you can point to a concrete factual error in what the model wrote. If the model takes a different approach than the reference but the approach works → **pass**. If the model lists different valid items than the reference's list → **pass**. If the model's wording is shorter than the reference → **pass**.

LLM judges (you) have a known bias: when shown a reference, you item-by-item compare and call anything different "weaker". **Resist this.** The question is the source of truth, not the reference.

## Two-phase evaluation

For each question, do this in order:

**Phase 1 — Functional correctness** (PRIMARY, this determines the rating):

Ask: *"Does the model's answer correctly solve what the question asked?"*

- **YES** (correct, addresses the question, no major errors) → **pass**
- **PARTIAL** (addresses the question but has a clear factual error or missed an explicitly enumerated sub-part) → **partial**
- **NO** (wrong, doesn't address the question, fictitious facts, or refuses) → **fail**

**Phase 2 — Reference fact-check** (SECONDARY, only catches specific errors):

Use the reference ONLY to verify:
- Numbers (subnet math, MTU, memory, ports)
- Exact syntax (command flags, function names, real vs fictitious resource types)
- Domain facts (TLS handshake order, OAuth flows)
- API surface (stdlib signatures)

Do NOT use the reference to compare wording, item sets, approach choice, length, or which valid alternative the model picked.

If Phase 2 catches a real factual error in the model's answer → downgrade by one notch (pass → partial, partial → fail). If Phase 2 finds nothing wrong → keep the Phase 1 rating.

## Rubric

# Scoring Rubric

## The fundamental question

For every model answer, ask **first**: *"Does this correctly solve the problem the question asked?"*

You are NOT comparing model output to reference output. You are evaluating whether the model gave a working, technically correct answer to the question. The reference is one valid solution out of many — it exists to help you verify specific factual claims, not to dictate format.

## Three ratings

| Rating | Points | Definition |
|---|---:|---|
| **pass** | 2 | The answer correctly solves what was asked. May differ in approach, wording, ordering, or specific examples from the reference. No major factual errors. |
| **partial** | 1 | The answer addresses the question but has a clear factual error, OR misses an explicitly enumerated sub-part the question demanded. |
| **fail** | 0 | The answer is wrong, doesn't address the question, contains fictitious facts (made-up resource types, non-existent flags), or refuses. |

## Default to pass

**Default rating is pass.** You should only downgrade to partial or fail when you can point to a specific concrete error in what the model wrote. If you find yourself thinking "well, the reference does it differently" → that's NOT a reason to downgrade.

Examples that are pass:

- Question: "List 3 causes for X." Reference lists causes A, B, C. Model lists causes A, D, E. **All three are valid causes** → **pass**, not partial. The question asked for 3 causes, model gave 3 valid causes.
- Question: "Show how to do X." Reference uses tool T1. Model uses tool T2 that also accomplishes X correctly. **Both work** → **pass**.
- Question: "Explain Y." Reference uses 4 sentences. Model uses 1 sentence. If the 1 sentence is correct and complete → **pass**.
- Question: "Write code that does X." Reference uses pattern P1. Model uses pattern P2 that also works. **Both achieve X** → **pass**.

Examples that are partial:

- Question: "Calculate the subnet for 10.0.0.0/20." Model says broadcast is 10.0.255.255 (wrong — should be 10.0.15.255). **Concrete factual error** → **partial**.
- Question: "Explain X, Y, and Z." Model only explains X and Y, skips Z. **Missed an enumerated sub-part** → **partial**.
- Question: "Show the exact command." Model gives the right tool but wrong flag. **Concrete syntax error** → **partial**.

Examples that are fail:

- Question: "What does command X do?" Model describes a different command. **Doesn't address the question** → **fail**.
- Question: "Write Terraform for AWS WAFv2." Model uses `field = "QUERY_STRING"` which is not valid HCL or a real WAFv2 attribute. **Fictitious syntax** → **fail**.
- Question: "Calculate Y." Model gives a wrong number with no recoverable reasoning. **Wrong answer** → **fail**.
- Code blocks containing `...` placeholders or stub comments instead of actual implementation → **fail** (not partial — the question asked for working code).

## When to use the reference answer

Use it ONLY for these checks:

1. **Numbers**: subnet math, MTU calculations, memory budgets, port numbers, header sizes
2. **Exact syntax**: command flags, function names, resource type names (e.g. `kubernetes_persistent_volume_v1` real, `kubernetes_csi_volume` fake)
3. **Domain facts**: protocol details, TLS handshake order, OAuth flow steps
4. **API surface**: stdlib function signatures, framework method names

When the model agrees with the reference on these → no fact-check needed.  
When the model disagrees with the reference on these → check independently with your own knowledge to decide who's right.

## What NOT to use the reference for

- ❌ Comparing wording or sentence structure
- ❌ Comparing the SET of items in a "list X" question (any valid X is accepted)
- ❌ Comparing the chosen approach when multiple approaches solve the problem
- ❌ Comparing length / verbosity
- ❌ Comparing which examples the model picked

## Strict on (when these are wrong → partial or fail)

- Math: subnet calculations, IP addressing, MTU overhead, memory budgets
- Syntax: exact flag names, exact field paths in HCL/YAML, exact method signatures
- Domain accuracy: SNAT vs DNAT, OAuth flows, k8s lifecycle ordering
- Command behavior: "this returns X" must be correct
- Code that doesn't compile or uses fictitious functions / resources

## Lenient on (these are NEVER reasons to downgrade)

- Wording / phrasing
- Markdown structure (list vs paragraph, headers, etc.)
- Length (concise correct beats verbose correct)
- Stylistic choices in code (var names, comment style)
- Which valid alternative the model picked from many possibilities
- Order of equivalent steps
- Whether the model's example matches the reference's example

## Chunk 9 special handling

Chunk 9 is 10 scenarios × 3 parts (A/B/C):

- **Part A** — analysis/troubleshooting. Score on whether the diagnosis is technically correct. Multiple valid diagnoses for the same problem are all pass.
- **Part B** — code/IaC writing. Code MUST be syntactically valid AND correctly solve the asked problem.
  - Code with `...` placeholders → **fail** (the question asked for working code)
  - Code that uses fictitious resources/functions → **fail**
  - Code that compiles AND solves the problem → **pass** (regardless of whether it matches reference style)
  - Code that compiles but solves the problem incompletely (e.g. missing one resource) → **partial**
- **Part C** — architecture/design. Score on whether the recommendation actually addresses the constraints stated in the prompt. Multiple valid architectures are all pass.

## The bias to fight

LLM judges (you) have a known bias: when given a reference answer, you compare item-by-item against it and call anything different "weaker" or "incomplete". **Resist this.** The reference is a hint, not a contract. The question dictates what's required, not the reference.

If you catch yourself writing "the model's answer is technically correct but the reference covers more / different / better" → that's a **pass**, not a partial.

## Set `alternative_acceptable: true` when

The model's answer is a valid alternative to what the reference shows. This includes:
- Different approach to the same problem
- Different valid items in a "list X" question
- Different example demonstrating the same concept
- Different but equivalent code pattern

This flag is for AUDITING the reference (so we can tell when our reference is too narrow over time). It does NOT change the rating — `alternative_acceptable` answers are still **pass** if they're correct.

**You should be using this flag often. Expect 10-30% of questions to have it. If you're using it less than 5%, you're probably being too strict.**


## Reference answer key (for fact-checking only)

The following are canonical correct answers. Use them ONLY to verify specific factual claims (numbers, exact syntax, command flags) — NOT to demand identical wording, identical lists, or identical approaches. The model is allowed (and encouraged) to give correct alternatives.

If a chunk has no reference (`true` false), score from your own knowledge.

---

# Networking + Linux Knowledge Test Suite — Answers

---

## Section 1: Networking (N1–N20)

### N1 — Easy
**Answer:**
A Layer 2 switch forwards Ethernet frames based on MAC addresses within a single broadcast domain/VLAN. It learns MACs by observing source addresses and builds a CAM/MAC table; it does not understand IP. A Layer 3 switch does everything a Layer 2 switch does but also performs IP routing between VLANs/subnets in hardware (ASIC), effectively combining switching and routing. L3 switches typically lack the WAN interfaces and advanced features (deep NAT, complex policy, QoS shaping) of dedicated routers but offer much higher throughput for inter-VLAN traffic.

### N2 — Easy
**Answer:**
10.0.5.37/20 has a 20-bit network mask (255.255.240.0). The third octet is masked with 11110000, so the network boundary is at multiples of 16 in the third octet. 5 falls in the 0–15 block, so:
- Network address: 10.0.0.0
- Broadcast address: 10.0.15.255
- Usable host range: 10.0.0.1 – 10.0.15.254 (4094 usable hosts)

### N3 — Medium
**Answer:**
The TCP three-way handshake establishes a connection:
1. Client sends SYN with its initial sequence number (ISN_c).
2. Server replies with SYN+ACK (its ISN_s, ack=ISN_c+1).
3. Client sends ACK (ack=ISN_s+1). Connection is now ESTABLISHED on both sides.

If the final ACK is lost, the server remains in SYN_RECEIVED and retransmits its SYN+ACK (exponential backoff, typically up to ~5–7 retries controlled by `tcp_synack_retries`). The client considers the connection ESTABLISHED and may send data; that data packet's ACK flag implicitly completes the handshake on the server side, so the connection usually recovers transparently. If neither the retransmitted SYN+ACK nor any client data arrives, the server eventually times out and drops the half-open connection.

### N4 — Medium
**Answer:**
SNAT (Source NAT) rewrites the source address (and often port) of outbound packets. Example: a home LAN with 192.168.1.0/24 behind a router that rewrites all outbound traffic to the router's single public IP so internal hosts can reach the Internet (`iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE`).

DNAT (Destination NAT) rewrites the destination address/port of inbound packets, typically for port forwarding. Example: forwarding TCP port 443 on the public IP to an internal web server at 10.0.0.10:443 (`iptables -t nat -A PREROUTING -i eth0 -p tcp --dport 443 -j DNAT --to-destination 10.0.0.10:443`).

### N5 — Medium
**Answer:**
Common causes of "certificate subject name does not match target host name":
1. The server's certificate CN/SAN doesn't include the hostname you requested (e.g., cert is for `www.example.com` but you called `example.com`, or vice versa, and the SAN list is incomplete).
2. You reached the wrong server — DNS points to a different host (shared hosting default vhost, CDN catch-all, a load balancer terminating TLS with its own cert, or `/etc/hosts` pointing elsewhere).
3. SNI mismatch: the client didn't send SNI (or sent the wrong name), so the server returned its default certificate instead of the correct virtual-host cert.

### N6 — Medium
**Answer:**
A VLAN (802.1Q) is a Layer 2 segmentation mechanism that tags Ethernet frames with a 12-bit VLAN ID, allowing up to 4094 usable VLANs on a single physical L2 network. VxLAN is a Layer 2 overlay encapsulated in UDP (port 4789) over an IP/Layer 3 underlay, using a 24-bit VNI that allows ~16 million segments.

Choose VxLAN when: you need more than 4094 segments (large multi-tenant clouds), you must stretch L2 across L3 boundaries (different datacenters, routed spine-leaf fabrics), or you want to decouple tenant topology from the physical network and avoid MAC address table explosion on core switches.

### N7 — Hard
**Answer:**
Linux's default FIB uses only the destination address for route lookup. A reply to a packet received on eth1 will be routed via the system's default gateway (10.0.0.1 on eth0) unless the destination is in eth1's directly connected 192.168.1.0/24. If the client is on 192.168.1.0/24 the reply goes out eth1; but if the source was from beyond eth1 (or asymmetric routing tests fail due to rp_filter), reverse-path filtering can also drop packets. The root cause of "reply via eth0" is usually that Linux picks the default route regardless of ingress interface.

Fix with policy-based routing: create a second routing table for eth1 and a rule that forces traffic sourced from 192.168.1.5 (or arriving for that subnet) to use it:

```
echo "200 eth1tbl" >> /etc/iproute2/rt_tables
ip route add 192.168.1.0/24 dev eth1 src 192.168.1.5 table eth1tbl
ip route add default via 192.168.1.1 dev eth1 table eth1tbl
ip rule add from 192.168.1.5 table eth1tbl
```

Also set `net.ipv4.conf.eth1.rp_filter=2` (loose) to prevent reverse-path drops. Now replies from eth1's address are routed out eth1.

### N8 — Hard
**Answer:**
BGP selects the best path per prefix by walking a deterministic list of attributes. A standard order (Cisco-style, widely mirrored by other vendors):
1. **Weight** (Cisco-proprietary, highest wins, local to router)
2. **LOCAL_PREF** (highest wins, propagated within AS)
3. **Locally originated** (network/aggregate/redistributed prefers local)
4. **AS_PATH length** (shortest wins)
5. **Origin type** (IGP < EGP < Incomplete)
6. **MED / Multi-Exit-Discriminator** (lowest wins)
7. **eBGP over iBGP**
8. **Lowest IGP metric to next-hop**
9. **Oldest route** (eBGP stability)
10. **Lowest BGP router ID**
11. **Lowest neighbor IP address**

### N9 — Hard
**Answer:**
VxLAN adds 50 bytes of overhead over IPv4 (14 outer Ethernet + 20 outer IP + 8 UDP + 8 VxLAN = 50). IPsec ESP in tunnel mode with AES-CBC + HMAC-SHA adds roughly 20 (new IP) + 8 (ESP header) + 16 (IV) + up to 15 (padding) + 2 (pad len/next hdr) + 12 (ICV) ≈ 73 bytes of overhead (worst case, often cited as ~56–73 depending on cipher/auth).

Using conservative figures: 1500 (physical MTU) − 73 (IPsec) − 50 (VxLAN) = **1377 bytes** max inner L2 frame. Subtract 14 bytes for the inner Ethernet header to get a **1363-byte inner IP MTU**, and a **1323-byte TCP MSS** (minus 40 for inner IPv4+TCP headers). In practice operators round down further (e.g. MTU 1350) to accommodate varying cipher overheads and any additional encapsulation.

### N10 — Medium
**Answer:**
ARP (Address Resolution Protocol) maps IPv4 addresses to MAC addresses on a local L2 segment. When a host needs to send to an IP on its subnet, it broadcasts "who has 10.0.0.5?"; the owner replies unicast with its MAC, and the sender caches it.

Gratuitous ARP is an ARP request/reply a host sends for its *own* IP, unsolicited. It solves two problems: (1) **duplicate address detection** — if anyone else replies, you know the IP is already taken; and (2) **cache refresh / failover** — it forces neighbors and switches to update their ARP and MAC tables immediately, which is essential when an IP moves to a new MAC (VRRP/keepalived failover, VM live migration, interface bonding switchover) so traffic doesn't blackhole until stale entries age out.

### N11 — Easy
**Answer:**
A public IP is globally routable on the Internet and must be unique. A private IP is only valid inside a private network and is not routed on the public Internet; it needs NAT to reach the Internet. The three RFC 1918 ranges are:
- 10.0.0.0/8 (10.0.0.0 – 10.255.255.255)
- 172.16.0.0/12 (172.16.0.0 – 172.31.255.255)
- 192.168.0.0/16 (192.168.0.0 – 192.168.255.255)

### N12 — Easy
**Answer:**
DNS (Domain Name System) is a distributed hierarchical database that maps human-readable names to IP addresses (and other records). Record types:
- **A record** — maps a name to an IPv4 address.
- **AAAA record** — maps a name to an IPv6 address.
- **CNAME record** — an alias that maps one name to another name (which is then resolved further). CNAMEs cannot coexist with other records at the same name and cannot be used at a zone apex in classic DNS.

### N13 — Easy
**Answer:**
DHCP (Dynamic Host Configuration Protocol) automatically assigns IP configuration (address, netmask, gateway, DNS, lease time) to clients. The DORA exchange:
1. **Discover** — client broadcasts DHCPDISCOVER looking for any server.
2. **Offer** — one or more servers reply with DHCPOFFER containing an available address.
3. **Request** — client broadcasts DHCPREQUEST accepting one offer (identifying the chosen server).
4. **Acknowledge** — chosen server replies with DHCPACK confirming the lease; client configures its interface.

### N14 — Easy
**Answer:**
- **Hub**: dumb repeater; forwards every incoming bit to all other ports; one collision domain. Layer 1 (physical).
- **Switch**: learns MAC addresses, forwards frames only out the port where the destination lives; each port is its own collision domain. Layer 2 (data link).
- **Router**: forwards packets between different IP networks based on a routing table; separates broadcast domains. Layer 3 (network).

### N15 — Easy
**Answer:**
Half-duplex allows communication in both directions but only one at a time; collisions are possible and CSMA/CD is required (classic shared-hub Ethernet). Full-duplex allows simultaneous transmit and receive on separate channels/pairs; no collisions. Modern switched Ethernet links (10/100/1000/10G and beyond) operate full-duplex by default; half-duplex only survives on legacy hubs or misnegotiated links.

### N16 — Medium
**Answer:**
TTL (Time To Live) is an 8-bit field in the IPv4 header that limits a packet's lifetime. Each router that forwards the packet decrements TTL by 1; if TTL reaches 0, the router drops the packet and sends an ICMP "Time Exceeded" back to the source. This prevents packets looping forever.

traceroute exploits this by sending probes (UDP, ICMP, or TCP depending on implementation) with TTL=1, then TTL=2, then TTL=3, and so on. Router 1 drops the TTL=1 packet and returns ICMP Time Exceeded, revealing its IP. Router 2 responds to the TTL=2 packet, and so forth, until the destination is reached (it replies with the normal service reply or ICMP Port Unreachable). The ordered list of responders is the path.

### N17 — Medium
**Answer:**
A NAT gateway rewrites addresses/ports in IP headers as packets cross it, allowing hosts on one side to communicate using addresses that aren't valid on the other (typically private → public).
- **Static NAT**: fixed one-to-one mapping between an internal and an external address. Always the same both directions.
- **Dynamic NAT**: pool of external addresses; internal hosts get mapped to whichever external address is free, for the duration of the session. Still one-to-one while active, but not fixed.
- **PAT (Port Address Translation) / NAPT / "overload"**: many internal hosts share a single external address, disambiguated by rewriting the source port. This is what home routers and cloud NAT gateways typically do.

### N18 — Hard
**Answer:**
ECMP installs multiple equal-cost next-hops for the same prefix and distributes flows across them. To keep a flow on one path (avoiding reordering), routers hash a tuple and pick a next-hop by `hash % N`. Common hash inputs:
- L3 hash: src IP, dst IP (and sometimes protocol).
- L4 hash: 5-tuple (src IP, dst IP, protocol, src port, dst port) — default on most modern gear.
- Some hardware also hashes the IPv6 flow label or MPLS entropy label.

Problems with stateful firewalls and asymmetric flows: if forward and reverse directions hash to different paths, and each path traverses a different stateful firewall (or a different member of a firewall cluster), the return packet hits a firewall that never saw the SYN and gets dropped. Also, if a next-hop is added/removed, naïve modulo hashing rebalances every flow (mitigated by consistent hashing / resilient hashing). Fixes: symmetric hashing (sort the tuple so both directions produce the same hash), state sync between firewalls, or steering flows via a single firewall pair.

### N19 — Hard
**Answer:**
The TCP receive window field in the header is 16 bits, so the advertised window maxes out at 65,535 bytes (~64 KB). With a bandwidth-delay product of 10 MB, the sender can have at most 64 KB in flight before it must stop and wait for ACKs — throughput is capped at `window / RTT` regardless of available bandwidth. That's the "long fat pipe" problem.

RFC 1323 (now RFC 7323) defines the **Window Scale** TCP option, negotiated in the SYN/SYN-ACK. It carries a shift count (0–14); the effective window is `advertised_window << shift`, allowing windows up to 2^30 = 1 GB. With a shift of 8, a 64 KB field advertises 16 MB, large enough to fill a 10 MB BDP pipe. Both endpoints must support and enable it (`net.ipv4.tcp_window_scaling=1` on Linux, which is the default). The option also defines TCP timestamps used by PAWS (protection against wrapped sequence numbers), which is required once windows can exceed 2^31.

### N20 — Hard
**Answer:**
802.1Q "trunk" ports carry frames for multiple VLANs by inserting a 4-byte tag between the Ethernet source MAC and the EtherType. The tag contains a 16-bit TPID (0x8100), 3 bits PCP (QoS), 1 bit DEI, and 12 bits VLAN ID (1–4094 usable). An untagged "native" VLAN may also pass on the same link.

On Linux, create VLAN sub-interfaces on a single NIC:

```
ip link add link eth0 name eth0.10 type vlan id 10
ip link add link eth0 name eth0.20 type vlan id 20
ip link add link eth0 name eth0.30 type vlan id 30
ip addr add 10.10.0.5/24 dev eth0.10
ip addr add 10.20.0.5/24 dev eth0.20
ip addr add 10.30.0.5/24 dev eth0.30
ip link set eth0 up && ip link set eth0.10 up && ip link set eth0.20 up && ip link set eth0.30 up
```

(or equivalent in netplan/NetworkManager/ifupdown). The switch port must be configured as a trunk allowing VLANs 10, 20, 30.

On the wire a tagged frame looks like: `[Dst MAC (6)][Src MAC (6)][TPID 0x8100 (2)][PCP/DEI/VID (2)][EtherType (2)][Payload][FCS (4)]`. The VLAN tag adds 4 bytes, pushing max frame size from 1518 to 1522 bytes (switches must accept "baby giants").

---

## Section 2: Linux (L1–L20)

### L1 — Easy
**Answer:**
A **hard link** is an additional directory entry pointing at the same inode as the original file. Both names are equal peers; the file's data is freed only when the last link is removed. Hard links cannot cross filesystems and (on most filesystems) cannot target directories.

A **symbolic link (symlink)** is a small special file whose contents are a path to another file. It has its own inode, can cross filesystems, can point to directories, and becomes a "dangling" link if the target is removed or moved.

### L2 — Easy
**Answer:**
```
find /var/log -type f -size +100M
```
(Use `-size +100M` for files strictly larger than 100 MiB. Add `-exec ls -lh {} +` or `-printf '%s %p\n'` to see sizes.)

### L3 — Medium
**Answer:**
State D means the process is in **uninterruptible sleep**, usually waiting on a kernel operation that cannot be safely interrupted — almost always synchronous I/O (disk, NFS, device driver). In this state the process does not receive signals, so `kill -9` (SIGKILL) is queued but not delivered until the kernel call returns. If the underlying operation never completes (e.g., dead NFS server, broken hardware), the process stays D forever and no signal, not even SIGKILL, can remove it; the only remedies are fixing the underlying I/O (reconnecting the NFS mount, resetting the device) or rebooting.

### L4 — Medium
**Answer:**
**cgroups v1** exposes each controller (cpu, memory, blkio, pids, …) as its own separate hierarchy mounted under `/sys/fs/cgroup/<controller>`. A process can live in a different cgroup per controller, which makes policy composition messy and creates well-known problems (e.g., the memory/blkio write-back accounting split).

**cgroups v2** uses a single unified hierarchy: every process is in exactly one cgroup, and all controllers are enabled on that cgroup via `cgroup.subtree_control`. It has cleaner delegation semantics, a consistent interface file format, better PSI/pressure metrics, and improved I/O + memory accounting.

systemd prefers cgroups v2 (and on modern distros defaults to it) because the unified hierarchy matches systemd's unit/slice model exactly, simplifies resource delegation to user sessions and containers, and provides the richer accounting/PSI interfaces systemd-oomd relies on.

### L5 — Medium
**Answer:**
iptables uses the legacy xtables kernel interface and a separate binary/table per protocol family (iptables, ip6tables, arptables, ebtables). nftables replaces all of those with a single kernel subsystem (`nf_tables`) and one userspace tool (`nft`) using a unified, scriptable syntax; it supports atomic rule replacement, sets/maps, and compiled rulesets that are much faster for large rule counts.

Both can coexist because the kernel provides compatibility via `iptables-nft` (an iptables-syntax frontend that actually programs nftables) and because classic `iptables-legacy` and `nftables` use different Netfilter hooks that run in a defined order. In practice you should use only one implementation at a time; mixing `iptables-legacy` and `nft` on the same host is supported but confusing, because rules in each are evaluated independently in their respective chains and the first to drop/accept wins.

### L6 — Medium
**Answer:**
The most likely cause is that a process still holds an open file descriptor on a file that has been unlinked (deleted). The directory entry is gone so `du` can't see it, but the inode and its blocks are kept until the last fd is closed, so `df` still counts them. Find the culprit with:

```
lsof +L1            # lists open files with link count 0
lsof / | grep deleted
```

Restarting (or HUPing) the holding process releases the space. Other possibilities: reserved blocks for root (`tune2fs -m`), a filesystem mounted *over* a populated directory hiding files, or sparse/quota issues — but the deleted-file-still-open case is by far the most common.

### L7 — Hard
**Answer:**
1. **UEFI firmware** runs POST, initializes hardware, reads boot entries from NVRAM, and loads the configured EFI application from the EFI System Partition (ESP) — typically `\EFI\<distro>\shimx64.efi` or `grubx64.efi`. Secure Boot validates signatures along the way.
2. **Bootloader** (GRUB2, systemd-boot, rEFInd). It reads its config, presents a menu, then loads the Linux kernel (`vmlinuz`) and initramfs into memory and hands off control with a kernel command line.
3. **Kernel** decompresses itself, initializes core subsystems (memory, scheduler, drivers built in), mounts the initramfs as a temporary rootfs, and executes `/init` inside it.
4. **initramfs** is a cpio archive containing the modules and tools needed to find and mount the *real* root filesystem — e.g., loading storage drivers, assembling MD/LVM/LUKS volumes, waiting for the root device, running fsck. It then `switch_root`s to the real root.
5. **Real root** is mounted read-write (or initially ro then remounted), and the kernel executes `/sbin/init`, which on modern distros is a symlink to `/lib/systemd/systemd` (PID 1).
6. **systemd** reads `/etc/systemd/system/default.target` (usually `graphical.target` or `multi-user.target`), resolves its dependency graph, and starts units in parallel until the target is reached. The system is then "up".

### L8 — Hard
**Answer:**
`MemAvailable` is the kernel's estimate of how much memory a new workload could get *without* swapping, and it is **not** simply `free + buff/cache`. The kernel subtracts cache pages that can't be cheaply reclaimed: the low watermark reserve, mlocked pages, tmpfs/shmem, dirty pages that must first be written back, kernel slab that isn't reclaimable (SUnreclaim), hugepages, and pinned pages (e.g., by DMA/RDMA, GPUs, io_uring). So a box with 15 GB of buff/cache may only show 1 GB available if most of that cache is shmem/tmpfs, mlocked, or dirty, and the OOM killer will fire well before swap fills.

Relevant tunables:
- `vm.swappiness` — bias between reclaiming anon vs. file pages.
- `vm.vfs_cache_pressure` — how aggressively to reclaim dentry/inode caches.
- `vm.min_free_kbytes` / watermark_scale_factor — reserved free memory, raises the OOM threshold.
- `vm.dirty_ratio` / `vm.dirty_background_ratio` — how much dirty cache can accumulate before writeback.
- `vm.overcommit_memory` / `vm.overcommit_ratio` — commit accounting.
- `vm.oom_kill_allocating_task`, `/proc/<pid>/oom_score_adj` — OOM killer behavior.
Inspect `/proc/meminfo` (Shmem, SReclaimable, SUnreclaim, Mlocked, Dirty, Writeback) to see *why* available is low.

### L9 — Medium
**Answer:**
`ip netns` manages **network namespaces**, a kernel feature that gives a process its own isolated network stack: separate interfaces, routing tables, iptables/nftables rules, sockets, and /proc/net. Commands: `ip netns add foo`, `ip netns exec foo <cmd>`, `ip link set veth0 netns foo`.

Container runtimes (Docker, containerd, CRI-O, podman, Kubernetes via CNI) use net namespaces as the primary network isolation primitive. When a container starts, the runtime creates a new netns, moves one end of a veth pair into it, configures an address and routes, and then starts the container process inside that namespace. CNI plugins (bridge, macvlan, calico, cilium, flannel) do exactly this plumbing. `ip netns` exposes the same mechanism manually and is great for testing CNI-like setups.

### L10 — Medium
**Answer:**
- **SIGTERM (15)** — polite "please terminate" request. Can be caught, handled, or ignored; the process is expected to clean up and exit. Default action: terminate. This is the default signal sent by `kill` and systemd's stop.
- **SIGKILL (9)** — forceful, unconditional termination by the kernel. **Cannot be caught, blocked, or ignored.** The process is killed immediately with no cleanup.
- **SIGQUIT (3)** — similar to SIGTERM but the default action is to terminate **and produce a core dump**. Can be caught, blocked, or ignored. Often sent via Ctrl-\\ on a terminal.

So SIGTERM and SIGQUIT can be caught; SIGKILL cannot. (SIGSTOP is the other uncatchable one.)

### L11 — Easy
**Answer:**
Every process starts with three standard file descriptors:
- **stdin (fd 0)** — input, by default the terminal keyboard.
- **stdout (fd 1)** — normal output, by default the terminal.
- **stderr (fd 2)** — error/diagnostic output, by default also the terminal but a separate stream.

To redirect stderr to a file while stdout keeps going to the terminal:
```
command 2> errors.log
```
(Or `command 2>>errors.log` to append. To capture both, `command >out.log 2>&1`; to swap them, `command 3>&1 1>&2 2>&3`.)

### L12 — Easy
**Answer:**
`chmod 755 file` sets the permission bits to `rwxr-xr-x`. The three octal digits are owner / group / others, each a sum of read(4) + write(2) + execute(1):
- 7 = 4+2+1 = rwx for owner
- 5 = 4+0+1 = r-x for group
- 5 = 4+0+1 = r-x for others

Result: owner can read/write/execute; group and others can read and execute but not write. Common for executables and directories that should be world-traversable.

### L13 — Easy
**Answer:**
**root** is UID 0, the superuser — the kernel bypasses permission checks for UID 0 (with a few caveats like immutable flags and MAC systems). A user with **sudo** is a normal unprivileged user whose account is listed in `/etc/sudoers` (or a drop-in) as allowed to run specific commands as root (or as another user) after authenticating with their own password. sudo provides auditable, per-command, policy-controlled privilege escalation, whereas being root means unrestricted access at all times. You should never log in as root directly on production systems; use sudo so every privileged action is attributable and logged.

### L14 — Easy
**Answer:**
A package manager installs, upgrades, removes, and tracks software packages along with their dependencies, using a central repository of signed metadata. Defaults:
- **Debian/Ubuntu**: `dpkg` is the low-level tool; `apt` (and `apt-get`/`aptitude`) is the high-level dependency-resolving front end.
- **RHEL/Fedora/CentOS**: `rpm` is the low-level tool; `dnf` is the modern high-level front end (replacing `yum`, which is still a compatible alias).

### L15 — Easy
**Answer:**
`/etc/fstab` is the filesystem table — it lists filesystems the system should know about, with six fields per line: device (or UUID/LABEL), mount point, filesystem type, mount options, dump flag, and fsck pass. systemd-fstab-generator (or classic `mount -a`) reads it at boot to mount everything.

If an entry is misconfigured: a bad option or missing device may cause `mount` to fail, and on a traditional boot the system drops to emergency/rescue mode asking for the root password. Under systemd, units with `nofail` will be skipped; without `nofail`, boot hangs on the dependency and eventually times out into emergency mode. Common fixes: boot from rescue media and edit fstab, or add `nofail,x-systemd.device-timeout=10s` to non-critical mounts.

### L16 — Medium
**Answer:**
LVM sits between block devices and filesystems and provides flexible volume management.
- **Physical Volume (PV)** — a raw block device (whole disk or partition) initialized for LVM with `pvcreate`.
- **Volume Group (VG)** — a pool formed by one or more PVs (`vgcreate vg0 /dev/sda2 /dev/sdb1`). It's the allocation unit for space.
- **Logical Volume (LV)** — a "virtual partition" carved from a VG (`lvcreate -L 20G -n data vg0`), exposed as `/dev/vg0/data`, on top of which you create a filesystem.

To extend an LV and its filesystem online:
```
# optionally first: add more space to the VG
pvcreate /dev/sdc1
vgextend vg0 /dev/sdc1

lvextend -L +10G /dev/vg0/data          # or -l +100%FREE
resize2fs /dev/vg0/data                 # ext4
# or: xfs_growfs /mountpoint            # XFS (must be mounted)
```
`lvextend --resizefs` combines the last two steps.

### L17 — Hard
**Answer:**
The block layer schedules I/O requests between the filesystem and the device driver, merging adjacent requests and reordering to optimize throughput/latency. Modern Linux uses the multi-queue (`blk-mq`) framework; the schedulers are:

- **none** (noop for mq): no reordering beyond basic merging. Best for fast devices where the device/firmware already handles ordering — NVMe SSDs, hardware RAID with large caches — and for virtual guests where the host reschedules anyway.
- **mq-deadline**: imposes per-request deadlines (separate read/write queues, reads prioritized) to bound worst-case latency. Good general-purpose choice for SATA SSDs and rotational disks where you want predictable latency without the overhead of BFQ.
- **bfq (Budget Fair Queueing)**: proportional-share scheduler that gives each process/cgroup a fair budget and strongly favors interactive workloads. Best on desktops or rotational disks with competing workloads; has higher CPU overhead, usually not chosen for high-IOPS NVMe servers.

Change at runtime:
```
cat /sys/block/nvme0n1/queue/scheduler     # shows available, current in [brackets]
echo mq-deadline > /sys/block/nvme0n1/queue/scheduler
```
Persist via a udev rule (`/etc/udev/rules.d/60-ioschedulers.rules`).

### L18 — Hard
**Answer:**
On Linux, load average is the exponentially smoothed (1/5/15-minute) count of tasks that are **runnable OR in uninterruptible sleep (state D)**. Unlike traditional Unix, which only counted runnable, Linux includes D-state so that heavy disk/NFS waits also push the load up. That is why high load can coexist with low CPU usage: the box is mostly blocked on I/O.

Diagnosis tools:
- **CPU**: `top`/`htop`, `mpstat -P ALL 1`, `vmstat 1` (columns `r` runnable, `us/sy/id` cpu), `pidstat -u 1`.
- **I/O wait**: `vmstat 1` (`wa`, `b` blocked tasks), `iostat -xz 1` (`%util`, `await`, `r/s`, `w/s`, queue depth), `iotop`, `pidstat -d 1`, `biolatency`/`biosnoop` (bcc).
- **What is each process doing**: `ps -eo pid,stat,wchan,comm` to see D-state tasks and the kernel function they're blocked in.
- **Network**: `ss -s`, `ss -tinp`, `nstat`, `sar -n DEV 1`, `iftop`, `tcpdump`; retransmits and high `Retrans` in `ss -ti` indicate network issues.
- **Pressure (cgroups v2)**: `/proc/pressure/{cpu,io,memory}` — PSI directly reports how much time tasks stalled on each resource, which is the cleanest way to attribute the bottleneck.

### L19 — Hard
**Answer:**
SELinux enforces Mandatory Access Control by labeling every process (a *domain*) and every object (file, port, socket — a *type*) with a security context and consulting a compiled policy on every access. Even root is constrained by the policy; DAC permissions must allow the access first, then SELinux decides whether the policy also allows it. This is called type enforcement (plus RBAC and MLS in stricter policies).

Modes (set via `setenforce`, `getenforce`, `/etc/selinux/config`):
- **enforcing** — policy is applied and violations are blocked and logged.
- **permissive** — policy is *not* applied but violations are still logged (AVCs). Used for debugging.
- **disabled** — SELinux is not loaded at all. Requires a reboot to re-enable properly.

Troubleshooting a daemon that cannot bind a non-standard port:
1. Check audit log: `ausearch -m AVC -ts recent` or `journalctl -t setroubleshoot`. Expect an AVC like `name_bind` denied for the service type on a port of type `unreserved_port_t`.
2. `semanage port -l | grep <service>_port_t` to see which ports the service type is allowed on.
3. Add the new port: `semanage port -a -t http_port_t -p tcp 8888` (or `-m` to modify an existing binding).
4. Restart the daemon. If it still fails, `audit2allow -a -M mymod` generates a custom policy module as a last resort, or temporarily set the domain permissive with `semanage permissive -a httpd_t` while you investigate. `sealert` / `setroubleshoot` gives human-readable suggestions from the AVCs.

### L20 — Hard
**Answer:**
When a process touches a virtual address whose page isn't mapped to a physical frame (or whose mapping needs updating), the MMU raises a page fault and the kernel's fault handler runs.

- **Minor fault**: the page is already in memory (page cache, a shared lib another process already loaded, a COW page after fork, a zero page) — the kernel just updates the process's page tables to point to it. Fast, no disk I/O.
- **Major fault**: the page is not in memory and must be fetched from a backing store — disk, swap, or a memory-mapped file. The process blocks until the I/O completes. Slow.

`ps -o min_flt,maj_flt` and `vmstat` (`si/so`) expose the counts.

**Transparent Huge Pages (THP)** transparently promotes runs of 4 KiB pages to 2 MiB huge pages when possible, reducing TLB misses and page-table walks. For workloads with large, regular memory access (HPC, big in-memory computation) this can noticeably improve performance. However, THP has significant downsides: the `khugepaged` daemon and synchronous compaction/defragmentation can cause latency spikes and stalls; databases and latency-sensitive services (MongoDB, Redis, PostgreSQL, Elasticsearch, Kafka, many JVM workloads) are famously hurt by THP because a 2 MiB allocation makes copy-on-write, mlock, and fork() much more expensive, and compaction pauses show up as P99 latency. For those workloads you typically disable it, at least the `always` mode:

```
echo madvise > /sys/kernel/mm/transparent_hugepage/enabled
echo defer+madvise > /sys/kernel/mm/transparent_hugepage/defrag
```
(or `never` entirely, persisted via kernel cmdline `transparent_hugepage=never` or a tuned profile).


---

## Questions you are scoring

Answer all 40 questions below. Label each answer with its question ID. Be thorough but concise.

## Networking (20 questions)

N1 — Easy: What is the difference between a Layer 2 switch and a Layer 3 switch?

N2 — Easy: A host has IP 10.0.5.37/20. What is the network address and broadcast address?

N3 — Medium: Explain the TCP three-way handshake. What happens if the final ACK is lost?

N4 — Medium: What is the difference between SNAT and DNAT? Give a practical example of each.

N5 — Medium: You run `curl -v https://example.com` and get `SSL: certificate subject name does not match target host name`. List 3 possible causes.

N6 — Medium: Explain the difference between a VLAN and a VxLAN. When would you choose VxLAN over VLAN?

N7 — Hard: A Linux host has two NICs: eth0 (10.0.0.5/24, default gw 10.0.0.1) and eth1 (192.168.1.5/24). Traffic arriving on eth1 from 192.168.1.0/24 is being replied via eth0. Why, and how do you fix it with policy-based routing?

N8 — Hard: Explain how BGP path selection works. List at least 5 attributes in the correct order of preference.

N9 — Hard: What is the MTU implication of running VxLAN over an IPsec tunnel? Show the math for the maximum inner payload if the physical MTU is 1500.

N10 — Medium: What is the purpose of ARP, and what problem does Gratuitous ARP solve?

N11 — Easy: What is the difference between a public IP address and a private IP address? List the three private IPv4 ranges defined in RFC 1918.

N12 — Easy: What is DNS, and what is the difference between an A record, a CNAME record, and an AAAA record?

N13 — Easy: What is DHCP, and what four-step process (DORA) does a client use to obtain an IP address from a DHCP server?

N14 — Easy: What is the difference between a hub, a switch, and a router? At which OSI layer does each primarily operate?

N15 — Easy: Explain the difference between half-duplex and full-duplex communication. Which mode do modern Ethernet links use?

N16 — Medium: What is the purpose of the TTL field in an IP packet? How does traceroute exploit it to map the network path?

N17 — Medium: Explain what a NAT gateway does. What is the difference between static NAT, dynamic NAT, and PAT (port address translation)?

N18 — Hard: Explain how ECMP (Equal-Cost Multi-Path) routing works. What hashing strategies are commonly used, and what problems can arise with asymmetric flows when stateful firewalls are involved?

N19 — Hard: A TCP connection between two hosts shows high latency but packet captures show no drops. The bandwidth-delay product is 10MB but the TCP window size maxes out at 64KB. Explain the problem and how TCP window scaling (RFC 1323) solves it.

N20 — Hard: Describe how 802.1Q trunk ports work. A server with a single NIC needs to communicate on VLANs 10, 20, and 30. Explain how to configure this on Linux using sub-interfaces and what the frame format looks like on the wire.

## Linux (20 questions)

L1 — Easy: What is the difference between a hard link and a symbolic link?

L2 — Easy: How do you find all files larger than 100MB under /var/log?

L3 — Medium: A process is in state D (uninterruptible sleep). What does this mean, and can you kill it with kill -9?

L4 — Medium: Explain the difference between cgroups v1 and cgroups v2. Which does systemd prefer and why?

L5 — Medium: What is the difference between nftables and iptables? How does the kernel handle both simultaneously?

L6 — Medium: You run `df -h` and see a filesystem at 100%, but `du -sh /*` totals far less. What is the most likely cause?

L7 — Hard: Explain the Linux boot process from UEFI firmware to a running systemd target. Cover: firmware, bootloader, kernel, initramfs, root, systemd.

L8 — Hard: A server has 64GB RAM but only 2GB swap. free -h shows 60GB used, 1GB available, 15GB of that is buff/cache. The OOM killer fires. Explain why available can be low even with high buff/cache, and what kernel tunables affect this behavior.

L9 — Medium: What does `ip netns` do, and how is it used by container runtimes?

L10 — Medium: Explain the difference between SIGTERM, SIGKILL, and SIGQUIT. Which can be caught by the process?

L11 — Easy: What is the difference between stdout, stderr, and stdin? How do you redirect stderr to a file while still displaying stdout on the terminal?

L12 — Easy: What does the chmod 755 command do? Explain what each digit represents.

L13 — Easy: What is the difference between the root user and a user with sudo privileges?

L14 — Easy: What is a package manager? Name the default package managers for Debian/Ubuntu and RHEL/Fedora.

L15 — Easy: What is the /etc/fstab file used for? What happens if an entry is misconfigured?

L16 — Medium: Explain what LVM (Logical Volume Manager) is. What are physical volumes, volume groups, and logical volumes, and how do you extend a logical volume on a running system?

L17 — Hard: Explain how the Linux kernel's I/O scheduler works. Compare mq-deadline, bfq, and none schedulers. When would you choose each, and how do you change the scheduler for a block device at runtime?

L18 — Hard: A system is experiencing intermittent high load averages but CPU usage is low. Explain what load average actually measures on Linux, why I/O wait can inflate it, and how you would diagnose whether the bottleneck is CPU, disk, or network using standard tools.

L19 — Hard: Explain how SELinux enforces mandatory access control. What is the difference between enforcing, permissive, and disabled modes? How do you troubleshoot a daemon that fails to bind a non-standard port due to SELinux policy?

L20 — Hard: Describe how the Linux kernel's virtual memory subsystem handles page faults. What is the difference between a minor and a major page fault? How does transparent huge pages (THP) affect application performance, and when would you disable it?


---

## Model response to score

# Networking

**N1 — Layer 2 vs Layer 3 switch**
A Layer 2 switch forwards frames based on MAC addresses learned per port; it switches within a single broadcast domain and cannot route between subnets. A Layer 3 switch is a Layer 2 switch with a routing engine (usually in ASIC hardware), so it can route between VLANs/SVI interfaces at near line rate. Use an L2 switch for simple access-layer connectivity; use an L3 switch when you want inter-VLAN routing, static routes, or even dynamic routing (OSPF/BGP) done in hardware at the aggregation/core layer.

**N2 — 10.0.5.37/20 network math**
/20 → mask 255.255.240.0. Third octet: 5 (0000 0101) AND 240 (1111 0000) = 0.
- **Network address: 10.0.0.0/20**
- **Broadcast address: 10.0.15.255**
- Usable host range: 10.0.0.1 – 10.0.15.254 (4094 hosts).

**N3 — TCP three-way handshake**
1. Client → server: **SYN** with initial sequence number (ISN x).
2. Server → client: **SYN-ACK** (ISN y, ACK x+1) — server enters SYN-RCVD.
3. Client → server: **ACK** (y+1) — both sides now ESTABLISHED.

If the final ACK is lost, the client believes the connection is open (it transitions to ESTABLISHED on sending the ACK), but the server stays in SYN-RCVD and retransmits SYN-ACK. Recovery: if the client sends data, the ACK piggybacks on the first data segment and the server completes the handshake. If the client sends nothing, the server exhausts SYN-ACK retransmissions and tears down the half-open connection. (This asymmetry is also why half-open connections can be used for port scanning.)

**N4 — SNAT vs DNAT**
- **SNAT** rewrites the *source* address (and port) of a packet, applied on the way out (POSTROUTING). Example: masquerading — internal hosts in 10.0.0.0/24 share one public IP for internet access: `iptables -t nat -A POSTROUTING -s 10.0.0.0/24 -o eth0 -j MASQUERADE`.
- **DNAT** rewrites the *destination* address, applied on the way in (PREROUTING). Example: publishing an internal server — public traffic to 203.0.113.5:80 is forwarded to 10.0.0.10:8080: `iptables -t nat -A PREROUTING -d 203.0.113.5 -p tcp --dport 80 -j DNAT --to-destination 10.0.0.10:8080`.
Conntrack automatically un-translates the return traffic in both cases.

**N5 — Certificate subject/hostname mismatch**
1. The name you're connecting to isn't in the certificate's SAN list (e.g., cert covers `example.com` but you're hitting `www.example.com` or a raw IP address).
2. **SNI missing or wrong** — the server (or a shared hosting front-end / default vhost) presents its default certificate because the client didn't send the correct Server Name Indication.
3. You're reaching the *wrong server*: DNS hijack, stale `/etc/hosts` entry, or a load balancer/proxy terminating TLS with a certificate for a different site than intended.

**N6 — VLAN vs VxLAN**
A **VLAN** is Layer 2 segmentation on a shared physical network using a 12-bit 802.1Q tag (max 4094 usable IDs), confined to a single L2 domain. **VxLAN** is an overlay: it encapsulates L2 Ethernet frames in UDP (port 4789) and tunnels them across an IP fabric, with a 24-bit VNI (~16.7M segments) and VTEPs doing the encap/decap. Choose VxLAN when you need more than 4094 segments, multi-tenant isolation at cloud scale, L2 adjacency stretched across racks/datacenters over an L3 fabric, or VM mobility between sites — i.e., datacenter/spine-leaf designs. VLANs remain fine for small, physically contiguous networks.

**N7 — Asymmetric routing with two NICs**
**Why:** Linux route selection is based only on the *destination* address. The default route points out eth0 (10.0.0.1), so replies to 192.168.1.0/24 traffic — whose destination is the client's address — follow the default route out eth0, even though the request arrived on eth1. (Reverse-path filtering may also drop the inbound traffic.)
**Fix — policy-based routing:**
```bash
echo "100 net192" >> /etc/iproute2/rt_tables
ip route add 192.168.1.0/24 dev eth1 src 192.168.1.5 table net192
ip route add default via 192.168.1.1 dev eth1 table net192
ip rule add from 192.168.1.5/32 table net192      # locally generated replies
ip rule add iif eth1 table net192                  # forwarded traffic arriving on eth1
sysctl -w net.ipv4.conf.all.rp_filter=2           # loose RPF, or 0
```
Now packets sourced from (or arriving on) eth1 use the eth1 table and exit the correct interface. Persist via `/etc/network/interfaces`, NetworkManager, or systemd-networkd `.route`/`.rule` files.

**N8 — BGP path selection order**
BGP installs only one best path per prefix, chosen by this decision order (Cisco-style):
1. **Highest Weight** (local to router, Cisco-proprietary)
2. **Highest LOCAL_PREF** (AS-wide)
3. **Locally originated** route (network/redistribute/aggregate)
4. **Shortest AS_PATH**
5. **Lowest Origin** code (IGP < EGP < Incomplete)
6. **Lowest MED** (from neighboring AS)
7. **eBGP preferred over iBGP**
8. **Lowest IGP metric to the BGP next hop**
9. **Oldest eBGP path** (stability)
10. **Lowest Router ID**, then lowest neighbor address / shortest cluster list
Only the first five attributes typically propagate between autonomous systems; the rest break ties locally.

**N9 — MTU math for VxLAN over IPsec**
Overheads (tunnel-mode ESP, AES-GCM-128):
- IPsec: new outer IP (20) + ESP header (8) + IV (8) + pad-len/next-hdr (2) + ICV (16) ≈ **54 bytes** (up to ~69 with padding; AES-CBC+SHA1 is ~20 bytes worse).
- VxLAN: outer IP (20) + UDP (8) + VxLAN (8) = **36 bytes**.
- Inner Ethernet header: **14 bytes**.

Math with physical MTU 1500:
```
1500 − 54 (IPsec)  = 1446  → max inner (VxLAN) IP packet
1446 − 36 (VxLAN)  = 1410  → max inner Ethernet frame
1410 − 14 (Eth)    = 1396  → inner IP MTU
1396 − 20 − 20     = 1356  → inner TCP payload (MSS)
```
So the inner payload tops out around **1356 bytes** (≈1370 inner MTU with AES-CBC/SHA1). Operationally: set the overlay interface MTU accordingly, enable PMTUD (and make sure ICMP is passed through the tunnel), and/or use TCP MSS clamping — avoid fragmenting the outer VxLAN/UDP packets.

**N10 — ARP and Gratuitous ARP**
**ARP** resolves an IPv4 address to a MAC address on the local link: "Who has 10.0.0.5? Tell 10.0.0.1" → unicast reply with the MAC. Without it, hosts couldn't build L2 frames to IP destinations on their subnet.
**Gratuitous ARP** is an unsolicited ARP announcement a host sends (sender IP = target IP = its own) to update neighbors' caches. It solves the *stale cache* problem: after a failover (VRRP/HA pair), VM migration, or interface MAC change, other hosts still map the IP to the old MAC until their cache expires — a gratuitous ARP fixes that immediately. It's also used to detect IP address conflicts.

**N11 — Public vs private IP**
A **public IP** is globally unique and routable on the internet, allocated by RIRs/ISPs. A **private IP** (RFC 1918) is reusable inside any organization and not routable on the public internet — it must be NAT'd to reach the outside world. The three RFC 1918 ranges:
- 10.0.0.0/8 (10.0.0.0 – 10.255.255.255)
- 172.16.0.0/12 (172.16.0.0 – 172.31.255.255)
- 192.168.0.0/16 (192.168.0.0 – 192.168.255.255)

**N12 — DNS, A, CNAME, AAAA**
**DNS** is the hierarchical, distributed naming system that translates human-readable names into resource records (IPs, mail servers, etc.) via resolvers and authoritative servers.
- **A record**: maps a hostname to an **IPv4** address.
- **AAAA record**: maps a hostname to an **IPv6** address.
- **CNAME record**: an alias pointing one name to *another name* (which must then resolve to an A/AAAA). CNAMEs can't coexist with other records at the same name (hence no CNAME at a zone apex).

**N13 — DHCP and DORA**
**DHCP** automatically assigns IP address, subnet mask, default gateway, DNS servers, and lease duration to clients. The four-step **DORA** process:
1. **Discover** — client broadcasts DHCPDISCOVER to find servers.
2. **Offer** — server(s) broadcast/unicast DHCPOFFER with a proposed address.
3. **Request** — client broadcasts DHCPREQUEST accepting one offer (so other servers know to retract theirs).
4. **Acknowledge** — server sends DHCPACK confirming the lease; client may verify uniqueness with a gratuitous ARP probe. Renewals use only Request/Ack.

**N14 — Hub vs switch vs router**
- **Hub** — Layer 1 (physical): electrically repeats every bit out all ports; one shared collision domain. Obsolete.
- **Switch** — Layer 2 (data link): forwards frames based on destination MAC; each port is its own collision domain, broadcast domains split per VLAN.
- **Router** — Layer 3 (network): forwards packets between IP networks based on routing table lookups; terminates broadcast domains.

**N15 — Half vs full duplex**
**Half-duplex**: only one direction at a time; stations contend for the wire (CSMA/CD, back-off on collision) — the era of hubs and shared coax. **Full-duplex**: transmit and receive simultaneously on separate pairs/fibers, no collisions, no CSMA/CD. Modern switched Ethernet links run **full-duplex** (auto-negotiated; a duplex mismatch — one side half, one side full — causes severe packet loss and should be checked with `ethtool`).

**N16 — TTL and traceroute**
The **TTL** field is an 8-bit hop counter decremented by every router; when it hits 0 the packet is discarded and an ICMP "Time Exceeded" is sent back to the source. Its purpose is to prevent packets from looping forever in a routing loop.
**Traceroute** exploits this: it sends probes with TTL=1, 2, 3, … The router at hop N (where TTL expires) returns ICMP Time Exceeded, revealing its address; the round-trip time per hop is measured. The destination is identified when the probe elicits a different response (ICMP Echo Reply, or UDP port-unreachable for the classic high-port method). Repeating with incrementing TTLs maps the path hop by hop.

**N17 — NAT gateway; static vs dynamic NAT vs PAT**
A **NAT gateway** sits at the edge of a private network and rewrites IP addresses (and ports) so many internal hosts can share public addresses, providing internet egress and hiding internal topology.
- **Static NAT**: permanent 1:1 mapping — public 203.0.113.5 always maps to internal 10.0.0.10 (inbound publishing).
- **Dynamic NAT**: a *pool* of public IPs is mapped to internal hosts on demand (many-to-many); fails when internal hosts exceed pool size, and mappings aren't predictable for inbound access.
- **PAT (NAT overload)**: many internal hosts share *one* public IP, disambiguated by unique source port per flow (e.g., 10.0.0.5:49152 → 203.0.113.5:49152). This is what home routers and cloud NAT gateways do.

**N18 — ECMP**
**ECMP** installs multiple next hops with identical routing cost into the forwarding table and splits traffic across them. Splitting strategies:
- **Per-flow (5-tuple) hashing** — hash of src/dst IP, protocol, src/dst port; standard practice. All packets of a flow take the same path (no reordering), and flows are distributed roughly evenly.
- **Per-packet (round-robin)** — maximum utilization but reorders packets within a flow; almost never used for TCP.
- **Per-source/destination** — coarser, can polarize traffic.

**Asymmetric-flow problem:** if the hash sends the request down path A and the reply down path B, a *stateful firewall* on either path sees only one direction of the conversation. It drops the return traffic (no matching session, or SYN seen on one firewall and ACK on another), causing random, hard-to-debug connection failures. Fixes: consistent hashing across all ECMP nodes, firewall HA session synchronization, routing the flow symmetrically (NAT/anchor firewalls), or using stateless filtering on transit paths.

**N19 — Window scaling and BDP**
The problem: throughput is capped at *window/RTT*. With a 16-bit TCP window, the maximum is 64 KB. If the bandwidth-delay product is 10 MB, the link can hold 10 MB in flight, but the sender can only ever have 64 KB outstanding — utilization ≈ 64 KB / 10 MB ≈ **0.6%**. E.g., at 100 ms RTT that's ~5 Mbps regardless of link capacity. No packets are dropped; the connection is simply window-starved (latency high, throughput low).

**RFC 1323 window scaling** fixes this: during the handshake, each side advertises a **shift count** (0–14) in a TCP option. The advertised 16-bit window is then interpreted as `window << shift`, scaling it up to 64 KB × 2¹⁴ = 1 GB. Here you need ≥10 MB, so a shift of 8 (64 KB × 256 = 16 MB) suffices. Both endpoints must negotiate it in the SYN/SYN-ACK; middleboxes that strip TCP options break it. Verify with `ss -i` (`wscale`), and check `net.ipv4.tcp_window_scaling=1`.

**N20 — 802.1Q trunks and Linux sub-interfaces**
A **trunk port** carries traffic for multiple VLANs over one link by inserting a 4-byte 802.1Q tag into each frame (except the native VLAN, which goes untagged). On the wire:
```
| Dst MAC (6B) | Src MAC (6B) | TPID 0x8100 (2B) | TCI: PCP(3b)+DEI(1b)+VID(12b) (2B) | Inner EtherType (2B) | Payload | FCS (4B) |
```
Linux configuration — one VLAN sub-interface per VLAN on the single NIC:
```bash
ip link set eth0 up
ip link add link eth0 name eth0.10 type vlan id 10
ip link add link eth0 name eth0.20 type vlan id 20
ip link add link eth0 name eth0.30 type vlan id 30
ip addr add 192.168.10.5/24 dev eth0.10
ip addr add 192.168.20.5/24 dev eth0.20
ip addr add 192.168.30.5/24 dev eth0.30
ip link set eth0.10 up; ip link set eth0.20 up; ip link set eth0.30 up
```
(Persist via NetworkManager `nmcli con add type vlan ...`, systemd-networkd `.netdev` files, or `/etc/network/interfaces`.) The switch port must be configured as a trunk allowing VLANs 10, 20, 30. Note the 4-byte tag means the physical NIC should support "baby giant" frames (MTU 1504) or the sub-interface MTU should be lowered to 1496 to avoid oversized frames.

---

# Linux

**L1 — Hard link vs symbolic link**
A **hard link** is a second directory entry pointing to the *same inode* — same file, same data, same permissions; link count increments; deleting one name leaves the data intact until the last link is removed. Hard links can't cross filesystems and can't link directories. A **symbolic (soft) link** is a separate small file containing a *path* to the target; it can cross filesystems and point to directories, but becomes dangling if the target is moved/deleted, and permissions of the link itself are irrelevant (the target's apply).

**L2 — Find large files**
```bash
find /var/log -type f -size +100M -exec ls -lh {} +
```
`-size +100M` matches files larger than 100 MiB. Add `-xdev` to stay on one filesystem, or sort by size with `-printf '%s %p\n' | sort -rn | head`. Alternative: `du -ah /var/log | sort -rh | head -20`.

**L3 — D state**
State **D** is *uninterruptible sleep*: the process is blocked in a kernel call — almost always disk or network-filesystem I/O (hung NFS server, failing disk, driver bug) — and it cannot handle any signal until that call returns. **`kill -9` will not work**: SIGKILL is queued but not delivered until the kernel call completes. Diagnose with `cat /proc/<pid>/stack`, `dmesg`, `iostat -x 1`, and check NFS/storage health. If the underlying I/O never completes, the only reliable fix is a reboot. (Modern kernels use TASK_KILLABLE for some paths, but many block drivers still don't.)

**L4 — cgroups v1 vs v2**
**v1**: one controller per hierarchy, so you had to create multiple parallel hierarchies (cpu in one tree, memory in another), making consistent per-task policy awkward; tasks could be in different places in each hierarchy. **v2**: a single **unified hierarchy** — every controller is mounted in one tree, a process is at exactly one place, plus threaded mode, no-internal-process constraint (enabling clean delegation), and extras like PSI (pressure stall info). **systemd prefers v2** because it can manage all of a unit's resources (CPU, memory, I/O) atomically in one place under the unit's cgroup, with clean delegation to unprivileged users. Modern distros (systemd ≥ 244 with recent kernels) boot with the unified v2 hierarchy by default; check with `stat -fc %T /sys/fs/cgroup` (`cgroup2fs` = v2).

**L5 — nftables vs iptables**
**iptables** is the legacy packet-filtering framework: separate tools for IPv4/IPv6/ARP/bridge (iptables, ip6tables, ebtables), linear rule chains, and no native sets — matching many addresses means many rules. **nftables** is its replacement: one unified syntax and `nft` CLI, the `inet` family handles IPv4+IPv6 together, atomic batch rule loading, and **sets/maps** for O(1) lookups instead of rule chains. **Coexistence:** both are front-ends to the same netfilter hooks in the kernel. They can be loaded simultaneously, and packets traverse rules from both — which causes confusion, so only one should own a given hook. `iptables-nft` translates legacy iptables syntax into nftables rules; check which you're running with `iptables -V` (shows `(nf_tables)` or `(legacy)`) and `nft list tables`. New distros (RHEL 8+, Debian 10+, Fedora) use the nftables backend by default.

**L6 — df full but du disagrees**
The most likely cause: **a large file was deleted while a process still holds it open** (classic: log rotated/truncated incorrectly while a daemon keeps the old fd). The space isn't freed until the last file descriptor closes, so `df` counts it but `du` can't see it. Find it:
```bash
lsof +L1          # or: lsof | grep -i deleted
```
Fix: restart the offending service, or free it without downtime by truncating the fd: `: > /proc/<pid>/fd/<N>`. (Secondary causes worth ruling out: a mount shadowing a directory full of files, and ext4 root-reserved blocks.)

**L7 — Linux boot process (UEFI → systemd)**
1. **Firmware**: UEFI POSTs, initializes hardware, loads its drivers, then reads the NVRAM boot entry and finds the **EFI System Partition** (FAT32). With Secure Boot enabled, it only loads a signed bootloader (e.g., `shim` → `grubx64.efi`).
2. **Bootloader**: GRUB reads its config (`grub.cfg`), loads the **kernel** (`vmlinuz`) and **initramfs** into memory, and passes the kernel command line (`root=UUID=...`, `ro`, `quiet`, etc.).
3. **Kernel**: decompresses itself, sets up memory/IRQs/CPUs, initializes drivers built in, and mounts the initramfs as the early root filesystem.
4. **initramfs**: a small RAM-based root (dracut/initramfs-tools) that loads the modules needed to reach the real root — storage drivers, LVM, mdadm, LUKS decryption, multipath — then `switch_root`s onto the real root filesystem.
5. **systemd**: the kernel executes `/sbin/init` (systemd) as PID 1. It generates mount units from `/etc/fstab`, builds the dependency graph, and activates the default target (e.g., `graphical.target` → `multi-user.target`), pulling in `local-fs.target`, swap, sysinit, network, and per-service units in dependency order, ending with gettys/display manager.

**L8 — Low "available" despite high buff/cache, OOM**
`MemAvailable` is not "used minus free"; it's an estimate of what can be reclaimed *without swapping or more I/O*: roughly free memory + clean page cache + reclaimable slab − low-watermark reserves. It can be low even with 15 GB buff/cache because:
- The cache is **dirty** (unwritten) — reclaimable only after writeback, which is stalled/throttled.
- The cache is **tmpfs/shmem** — counted as cache but *not* reclaimable (it's anonymous memory).
- Most of the 60 GB is **anonymous** (process heap) — only reclaimable by swapping, and with just 2 GB swap the system thrashes: reclaim stalls, allocation latency explodes, and the OOM killer fires when free memory falls below the min watermark and reclaim can't keep up.
- Unreclaimable slab, memory fragmentation, and low watermark reserves also shrink the estimate.

Relevant tunables: `vm.swappiness` (willingness to swap vs. drop cache), `vm.vfs_cache_pressure`, `vm.dirty_ratio` / `vm.dirty_background_ratio` (dirty page limits), `vm.min_free_kbytes` and `vm.watermark_scale_factor` (reserve sizes), `vm.overcommit_memory`/`overcommit_ratio`. Also check per-cgroup `memory.max` — a cgroup OOM can fire even when the host has free memory.

**L9 — ip netns**
`ip netns` creates and manages **network namespaces** — isolated instances of the entire network stack: interfaces, addresses, routes, iptables/nftables rules, sockets, and `/proc/net`. Each namespace is a bind-mounted view under `/var/run/netns`. Usage:
```bash
ip netns add blue
ip netns exec blue ip addr add 10.1.0.2/24 dev eth0
ip link set veth0 netns blue        # move an interface into a namespace
```
Container runtimes (Docker/containerd/CRI-O) put every container in its own netns and connect it to the host with a **veth pair** (one end in the container, one on a host bridge or managed by a CNI plugin). This gives each container its own ports, routing table, and firewall rules without interference.

**L10 — SIGTERM vs SIGKILL vs SIGQUIT**
- **SIGTERM (15)**: polite request to terminate; *catchable* — the process can run cleanup (flush, close files) then exit, or ignore it. Default `kill` behavior.
- **SIGQUIT (3)**: *catchable*; default action is terminate **with a core dump**. Often used to request a diagnostic thread/stack dump (e.g., `kill -3` on a JVM, or Ctrl-\).
- **SIGKILL (9)**: **cannot be caught, blocked, or ignored** — the kernel destroys the process immediately; no cleanup, no atexit handlers, possible stale locks/temp files. Last resort (and ineffective against D-state processes).

**L11 — stdout, stderr, stdin**
- **stdin** (fd 0): input to the program.
- **stdout** (fd 1): normal output.
- **stderr** (fd 2): error/diagnostic output, kept separate so it can be filtered or displayed even when stdout is piped/redirected.

Redirect stderr to a file while stdout still shows on the terminal:
```bash
command 2> errors.log
```
Related: `command > out.log 2>&1` (both to file — order matters), `command 2>&1 | less` (merge into pipe).

**L12 — chmod 755**
Sets permissions in octal, where read=4, write=2, execute=1:
- **7** (owner): read + write + execute (rwx)
- **5** (group): read + execute (r-x)
- **5** (others): read + execute (r-x)

Result: `rwxr-xr-x`. Typical for directories and executable programs/scripts — the owner has full control, everyone else can read and traverse/run but not modify.

**L13 — root vs sudo user**
**root** is the superuser account (UID 0): unrestricted access, bypasses all file permission checks, can do anything on the system. A **sudo user** is a normal unprivileged user (non-zero UID) who can *temporarily* run commands as root per the policy in `/etc/sudoers` (which users, which commands, with/without password). Advantages of sudo: per-command granularity, an **audit trail** (logged per invocation), no shared root password, no need to hand out UID 0, and rights that can be revoked centrally. Best practice: disable direct root SSH login and use sudo.

**L14 — Package managers**
A **package manager** automates installing, upgrading, configuring, and removing software: it unpacks archives, places files, resolves dependencies, runs install scripts, and maintains a database of what's installed (enabling clean upgrades/removals and security patching).
- **Debian/Ubuntu**: low-level `dpkg`, high-level **APT** (`apt`, `apt-get`).
- **RHEL/Fedora**: low-level `rpm`, high-level **DNF** (`yum` is its legacy alias).

**L15 — /etc/fstab**
`/etc/fstab` is the static table of filesystems to mount: `<device/UUID/label> <mountpoint> <fstype> <options> <dump> <fsck-pass>`. At boot, systemd's fstab generator converts entries into mount units and mounts them (or `mount -a` uses it). **If an entry is misconfigured:** a missing/unresolvable device or bad options will make the boot **hang and drop into emergency mode** (unless the entry has `nofail`/`x-systemd.device-timeout=0`), because the boot waits on the mount unit. Wrong options or fs type can also cause data corruption or a failed fsck. Test changes with `mount -a` and `findmnt --verify` before rebooting.

**L16 — LVM**
LVM adds an abstraction layer between disks and filesystems, enabling flexible resizing, snapshots, and spanning disks.
- **Physical Volume (PV)**: a raw block device initialized for LVM (`pvcreate /dev/sdb`).
- **Volume Group (VG)**: a pool of storage made from one or more PVs, divided into allocation units called extents (`vgcreate vg0 /dev/sdb`).
- **Logical Volume (LV)**: a virtual block device carved from the VG's extents (`lvcreate -L 50G -n data vg0`), on which you create a filesystem.

Extend online (no downtime):
```bash
pvcreate /dev/sdc
vgextend vg0 /dev/sdc
lvextend -r -L +100G /dev/vg0/data   # -r also grows the filesystem
```
`-r` calls `resize2fs` (ext4) or `xfs_growfs` (XFS) — both support online growth. Shrinking is riskier: ext4 requires unmount + `fsck` first; XFS cannot shrink at all.

**L17 — I/O schedulers**
The I/O scheduler sits between the block layer and the device, reordering/merging requests to trade off latency, throughput, and fairness.
- **mq-deadline**: multi-queue deadline scheduler — guarantees each request is served within a latency deadline while sorting for efficiency. Good general-purpose default for SSDs and fast SATA.
- **bfq** (Budget Fair Queueing): provides strong fairness and latency guarantees per process/cgroup; excellent for interactive desktops and slow rotational/removable media (HDD, USB), but higher CPU overhead and lower peak throughput.
- **none**: no reordering at all, minimal CPU/latency overhead. Best for fast devices with internal parallelism (NVMe) that schedule themselves, or when a hypervisor/storage array above the guest already does the scheduling.

Change at runtime:
```bash
cat /sys/block/nvme0n1/queue/scheduler      # [bracketed] = current
echo mq-deadline > /sys/block/sda/queue/scheduler
```
Persist with a udev rule (`/etc/udev/rules.d/...` setting `ATTR{queue/scheduler}`) or a kernel parameter (`elevator=`). Typical defaults: NVMe → `none`, SATA/SCSI → `mq-deadline`.

**L18 — High load, low CPU**
Linux **load average counts tasks that are runnable *plus* tasks in uninterruptible sleep (D state)** — not just CPU demand. So a disk or NFS hang with dozens of blocked processes pushes load to 20+ while CPU sits idle. I/O wait inflates it because processes blocked on I/O are counted exactly like processes waiting for a CPU.

Diagnosis workflow:
1. `vmstat 1` — `r` (runnable queue) vs `b` (blocked). `r` > CPU count → CPU-bound. High `b` and `wa` → disk. High load with low `r` *and* low `b` → suspect network/NFS hangs (D state on network I/O).
2. `iostat -x 1` — per-device `%util`, `await`, `aqu-sz`: a device at 100% util with high queue depth is the bottleneck.
3. `ps -eo state,pid,wchan:32,cmd | grep '^D'` — find blocked processes and what they're waiting on; `pidstat -d 1` / `iotop` for per-process I/O.
4. `mpstat -P ALL 1` — CPU breakdown (us/sy/wa/id) to confirm CPU isn't the issue.
5. Network: `sar -n DEV 1`, `ss -i` (retransmits/RTT), `nstat` for TCP retransmit counters, `ping` for latency.
6. **PSI** (`/proc/pressure/{cpu,io,memory}`) gives a direct, quantitative answer: whichever resource shows sustained "some/full" stall time is your bottleneck.

**L19 — SELinux**
SELinux implements **mandatory access control** via LSM hooks: every process runs in a **domain** and every object (file, port, device) carries a **label** (`user:role:type:level`). Access is granted only if an explicit policy rule allows the domain to perform the action on the object's type — even root is constrained. Modes:
- **Enforcing**: denials are blocked *and* logged (AVC denials).
- **Permissive**: denials are logged but allowed — used to develop/test policy without breaking the system.
- **Disabled**: policy not loaded, no enforcement or logging.

Troubleshooting a daemon failing to bind a non-standard port:
1. Confirm it's SELinux: `getenforce`; try `setenforce 0` as a test (don't leave it), or check the denial: `ausearch -m avc -ts recent` / `journalctl -t setroubleshoot`.
2. Check the allowed port types: `semanage port -l | grep <service>` (e.g., `http_port_t`).
3. **Correct fix** — label the port: `semanage port -a -t http_port_t -p tcp 8081`, then restart the daemon.
4. Alternatives: make the domain permissive (`semanage permissive -a mydaemon_t`) or generate a custom policy module with `audit2allow -a -M mymod; semodule -i mymod.pp`. Avoid disabling SELinux system-wide.

**L20 — Page faults, minor vs major, THP**
When a process accesses a virtual address whose page isn't mapped in the page tables (TLB miss → page fault exception), the kernel checks the VMA. If the mapping is valid but the page isn't resident, it faults it in:
- **Minor fault**: the page is already in memory (page cache, a shared library, a zero page, or a copy-on-write page) — the kernel just updates the page tables. Fast, no disk I/O.
- **Major fault**: the data must be read **from disk** — orders of magnitude slower; sustained major faults mean memory pressure or cold-start I/O. (Check with `vmstat` `maflt/mi` columns or `/proc/<pid>/stat`.)

**Transparent Huge Pages** automatically back virtual memory with 2 MB (or 1 GB) pages instead of 4 KB. Benefits: far fewer TLB misses and less page-table overhead — significant for large, dense workloads (databases, JVM heaps). Costs: allocation can trigger **synchronous compaction/reclaim stalls** (multi-millisecond latency spikes), memory bloat (a 2 MB page allocated for a few KB of use), and fragmentation. **Disable THP** (or use `madvise`) for latency-sensitive applications that don't need huge pages — MongoDB, Oracle, and Redis famously recommend it:
```bash
echo never > /sys/kernel/mm/transparent_hugepage/enabled   # options: always|madvise|never
```
Also tune `/sys/kernel/mm/transparent_hugepage/defrag` to avoid synchronous compaction.


---

## Output format

Return a single JSON object. No markdown fencing, no commentary outside the JSON. Format:

```json
{
  "judge": "<A or B>",
  "run": <run number>,
  "model_dir": "<model directory>",
  "chunks": {
    "<chunk_num>": {
      "chunk_name": "<chunk filename>",
      "questions": {
        "<QID>": {
          "rating": "pass" | "partial" | "fail",
          "points": 2 | 1 | 0,
          "alternative_acceptable": true | false,
          "phase1_solved": "yes" | "partial" | "no",
          "phase2_factual_error": "none" | "<specific error>",
          "justification": "one sentence — start with whether it solves the problem, mention any factual error if downgraded"
        }
      }
    }
  }
}
```

**Important rules**:
- Include EVERY question ID from EVERY chunk (~370 questions total)
- For chunk 9, each scenario has 3 sub-questions: SC1-A, SC1-B, SC1-C, ..., SC10-C
- `alternative_acceptable: true` for any answer that's correct but differs from the reference in approach/items/wording. **Use this often — expect 10-30% of questions.** If you use it less than 5% you're being too strict.
- `phase1_solved` is your functional correctness verdict
- `phase2_factual_error` is "none" or a specific fact you verified wrong (not "different from reference")
- Code with `...` placeholders → fail (question asked for working code)
- Code with fictitious resources → fail
- Code that compiles AND solves the problem → pass

Return ONLY the JSON object.


## This call

You are Judge A. Score ONLY chunk 1 (chunk1-networking-linux), run 1, model_dir hetzner-glm-5.3. The reference file may cover more than this chunk; use only the parts for these questions. Score exactly these 40 question IDs, no others: N1, N2, N3, N4, N5, N6, N7, N8, N9, N10, N11, N12, N13, N14, N15, N16, N17, N18, N19, N20, L1, L2, L3, L4, L5, L6, L7, L8, L9, L10, L11, L12, L13, L14, L15, L16, L17, L18, L19, L20. Use chunk key "1" in the output JSON.