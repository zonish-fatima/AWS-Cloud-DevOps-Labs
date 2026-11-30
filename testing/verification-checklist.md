# Testing Plan & Evidence Checklist

Record actual results; do not assume success from configuration alone.

## A. Control-plane checks
- [ ] Peering connection is `Active` in the accepter/requester view.
- [ ] Singapore private route table has `192.168.16.0/22` → active peering connection.
- [ ] London private route table has `172.168.16.0/22` → same peering connection.
- [ ] Both private subnet associations point to the intended private route tables.
- [ ] Security groups and NACLs permit the required traffic.

## B. Bastion access
- [ ] SSH from trusted workstation IP to Singapore bastion on TCP/22.
- [ ] SSH gateway from Singapore bastion to Singapore private EC2.
- [ ] SSH from trusted workstation IP to London bastion on TCP/22.
- [ ] SSH gateway from London bastion to London private EC2.
- [ ] Correct private key selected for each host; no private key committed to Git.

## C. Data-plane connectivity
Run from the Singapore private EC2:
```bash
ping -c 4 <LONDON_PRIVATE_IP>
curl -i --connect-timeout 5 http://<LONDON_APACHE_OR_NGINX_PRIVATE_IP>
```

Run from the London private EC2:
```bash
ping -c 4 <SINGAPORE_PRIVATE_IP>
curl -i --connect-timeout 5 http://<SINGAPORE_APACHE_OR_NGINX_PRIVATE_IP>
```

Expected:
- Ping: 4 replies, 0% packet loss, if ICMP is allowed.
- Curl: HTTP response and the configured HTML body, if TCP/80 is allowed and the web service is running.

## D. Troubleshooting sequence
If ping fails:
1. Check the exact private IP and VPC CIDR.
2. Confirm peering state is `Active`.
3. Confirm remote-CIDR routes in both private route tables.
4. Confirm the private subnet is associated with the expected route table.
5. Check inbound ICMP in the destination security group.
6. Check network ACL inbound/outbound rules and host firewall.

If curl fails:
1. Check `sudo systemctl status httpd` or `sudo systemctl status nginx`.
2. Check destination security group TCP/80 source.
3. Check NACL rules and host firewall.
4. Test the correct private IP and port.

## E. Lab-specific troubleshooting record
Documented issue: one direction initially failed because a route destination was mistyped as `191.168.16.0/22`; the intended London CIDR was `192.168.16.0/22`. Correct the route destination and retest. Do not change unrelated rules without evidence.

## Evidence filenames (suggested)
- `01-peering-active.png`
- `02-singapore-private-route.png`
- `03-london-private-route.png`
- `04-bastion-ssh-session.png`
- `05-singapore-to-london-ping.png`
- `06-london-to-singapore-ping.png`
- `07-singapore-to-london-curl.png`
- `08-london-to-singapore-curl.png`

Redact account IDs, public IPs if you do not want them public, key names and other sensitive details before committing screenshots.
