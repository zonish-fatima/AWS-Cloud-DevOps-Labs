# AWS Cross-Account & Cross-Region VPC Peering

## Project objective
Establish private IP connectivity between two VPCs in different AWS accounts and regions using one VPC peering connection.

## Lab environment

| Component | Account A — Singapore | Account B — London |
|---|---|---|
| AWS Region | Asia Pacific (Singapore), `ap-southeast-1` | Europe (London), `eu-west-2` |
| VPC CIDR | `172.168.16.0/22` | `192.168.16.0/22` |
| Public subnet A | `172.168.16.0/24` — Apache | `192.168.16.0/24` — Apache |
| Public subnet B | `172.168.17.0/24` — Nginx | `192.168.17.0/24` — Nginx |
| Private subnet | `172.168.18.0/24` — private EC2 | `192.168.18.0/24` — private EC2 |

Each VPC contains two public subnets and one private subnet. The lab manual describes three EC2 instances per VPC (six total).

> **CIDR planning warning:** `172.168.16.0/22` is not within the RFC1918 private IPv4 range `172.16.0.0/12`. It is preserved here to document the lab as performed. For a new or production deployment, select an RFC1918 range (for example `172.16.16.0/22`) and verify that both VPC CIDRs and all connected networks do not overlap. If changing the CIDR, update every subnet, route, security-group source and test reference consistently.

## Architecture
See [`architecture/cross-account-cross-region-vpc-peering.png`](architecture/cross-account-cross-region-vpc-peering.png).

## High-level implementation
1. Create the Singapore VPC and its three subnets.
2. Create the London VPC and its three subnets.
3. Create and attach an Internet Gateway on a side only if its public instances need internet connectivity. Configure public route tables with `0.0.0.0/0 → IGW`.
4. Associate each private subnet with its private route table.
5. Launch Apache, Nginx and private EC2 instances in each VPC. Do not assign public IPv4 addresses to the private EC2 instances.
6. Create one VPC peering request from the Singapore account, specifying the London account ID, London region and London VPC ID.
7. Accept that request in the London account. Verify the connection status is `Active`.
8. Add the remote VPC CIDR route to the private route table on **both** sides, targeting the same peering connection.
9. Configure security groups and NACLs to permit the intended test traffic.
10. Connect to each private EC2 through its regional public bastion host and run the tests below.

## Route table configuration

| VPC | Route table | Destination | Target |
|---|---|---|---|
| Singapore | Public | `172.168.16.0/22` | local |
| Singapore | Public | `0.0.0.0/0` | Singapore IGW, if used |
| Singapore | Private | `172.168.16.0/22` | local |
| Singapore | Private | `192.168.16.0/22` | active VPC peering connection |
| London | Public | `192.168.16.0/22` | local |
| London | Public | `0.0.0.0/0` | London IGW, if used |
| London | Private | `192.168.16.0/22` | local |
| London | Private | `172.168.16.0/22` | same active VPC peering connection |

Add remote routes to public route tables only if public instances need cross-VPC access. For the private-to-private objective, the private route tables are essential.

## Security group intent
- Bastion SG: inbound SSH TCP/22 only from your trusted public IP (`YOUR_PUBLIC_IP/32`); outbound as required.
- Private EC2 SG: inbound SSH TCP/22 from its own bastion SG (or the bastion's private IP); allow ICMP from the remote VPC CIDR for ping tests.
- Web-server SG: inbound HTTP TCP/80 from the source private subnet/VPC CIDR or a suitably scoped source security group where supported by the topology. For cross-region peering, use CIDR-based rules rather than assuming cross-region security-group references work.
- Keep SSH restricted. Do not leave `0.0.0.0/0` as a permanent SSH source.

Example JSON rule fragments are in `configurations/security-groups/`. Replace placeholders and review least privilege before applying.

## User data
Example Amazon Linux 2 user-data scripts:
- [`configurations/user-data/apache-user-data.sh`](configurations/user-data/apache-user-data.sh)
- [`configurations/user-data/nginx-user-data.sh`](configurations/user-data/nginx-user-data.sh)

## Testing and expected results

### 1. Verify peering state and routes
In the VPC console, confirm the peering connection is `Active`. Confirm each private route table has the other VPC's CIDR routed to that peering connection.

### 2. Bastion SSH access
From your workstation, connect to the public bastion, then use it as the SSH gateway to reach the private instance. In MobaXterm, configure the private EC2 as the target and the public EC2 as the SSH gateway. Use the correct key pair for each host.

### 3. Singapore → London ping
From the Singapore private EC2:
```bash
ping -c 4 <LONDON_PRIVATE_IP>
```
Expected: 4 packets received and 0% packet loss, provided ICMP is allowed by both sides' security controls and OS firewall.

### 4. London → Singapore ping
From the London private EC2:
```bash
ping -c 4 <SINGAPORE_PRIVATE_IP>
```
Expected: 4 packets received and 0% packet loss.

### 5. HTTP test across the peering connection
From Singapore private EC2 to a London web server:
```bash
curl -i http://<LONDON_APACHE_OR_NGINX_PRIVATE_IP>
```
From London private EC2 to a Singapore web server:
```bash
curl -i http://<SINGAPORE_APACHE_OR_NGINX_PRIVATE_IP>
```
Expected: HTTP response and the HTML body configured in the Apache/Nginx user-data script. A successful `curl` proves TCP/80 application reachability; a successful ping proves ICMP reachability. They test different protocols.

### 6. Record evidence
Capture:
- Peering connection status `Active`.
- Both private route tables showing the remote CIDR → peering target.
- Security-group inbound rules (hide account IDs and unrelated details).
- Bastion-to-private SSH session.
- Successful ping output in both directions.
- Successful `curl` output in both directions.

Use the checklist in [`testing/verification-checklist.md`](testing/verification-checklist.md) to record actual outcomes. Do not mark a test successful until you have run it.

## Troubleshooting lesson from this lab
The lab manual records a one-way ping failure caused by a route typo: `191.168.16.0/22` was entered instead of the correct London VPC CIDR `192.168.16.0/22`. Correcting the Singapore private route table fixed the return-direction test. Verify every CIDR digit on both sides before changing security rules.

## Important limitations and safety
- VPC peering is not transitive.
- Peering does not create routes automatically.
- Peering does not require an Internet Gateway.
- Peering does not itself provide internet access.
- Use non-overlapping VPC CIDRs.
- Never commit `.pem` private keys, AWS access keys, passwords, account IDs, or unredacted sensitive screenshots.
- These files are documentation examples, not a ready-to-run deployment. Review placeholders, region, resource IDs and security rules before use.

## Repository contents
- `architecture/` — topology diagram
- `configurations/user-data/` — Apache and Nginx bootstrap scripts
- `configurations/security-groups/` — example ingress rule fragments
- `testing/` — test commands and evidence checklist
- `screenshots/` — add your own redacted AWS console and terminal evidence
