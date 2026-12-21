# Module 1: VPC, Load Balancer, Route 53

## Theory

### VPC
A VPC is your private network in one AWS region, defined by a CIDR block (for example `10.0.0.0/16`).

- **Subnet**: a slice of the VPC CIDR in one Availability Zone (AZ). A subnet is "public" only because its route table sends `0.0.0.0/0` to an Internet Gateway.
- **Internet Gateway (IGW)**: allows two-way internet traffic for resources with public IPs.
- **NAT Gateway**: lives in a public subnet and lets private subnets make outbound-only connections. It costs money per hour and per GB.
- **Route table**: rules that decide where traffic goes. Each subnet has exactly one.
- **Security Group (SG)**: stateful firewall attached to an ENI (instance, ALB, RDS). Allow rules only. Can reference other SGs as sources.
- **NACL**: stateless firewall at subnet level. Allow and deny rules, evaluated in order. Rarely changed.
- **VPC endpoints**: private access to AWS services (S3 gateway endpoint is free) without going through NAT.
- Standard layout: 2 AZs x (1 public + 1 private app + 1 private data subnet).

CIDR quick math: `/16` = 65,536 addresses, `/24` = 256 (AWS reserves 5 per subnet).

### Load balancers
- **ALB** (Layer 7, HTTP/HTTPS): path and host routing, TLS termination, WAF support. Use for web apps and APIs.
- **NLB** (Layer 4, TCP/UDP): very high throughput, static IPs.
- Parts: listener (port/protocol) > rules > target group > targets (EC2, IP, Lambda) with health checks.
- HTTPS needs a certificate from ACM (free). Redirect HTTP 80 to HTTPS 443.
- Common failure: targets "unhealthy" because the health check path returns non-200 or the target SG does not allow the ALB SG.

### Route 53
- **Hosted zone**: container for DNS records of a domain.
- Records: A, AAAA, CNAME, MX, TXT. **Alias record**: Route 53-specific A record pointing to ALB, CloudFront or S3, free and works at the zone apex.
- Routing policies: simple, weighted, latency, failover, geolocation.
- Health checks drive failover.
- TTL: how long resolvers cache. Lower it before a migration.

## Labs

### Lab 1.1 Build a VPC by hand (console)
1. Create VPC `10.0.0.0/16`.
2. Create 2 public subnets and 2 private subnets in two AZs.
3. Create and attach an IGW. Public route table: `0.0.0.0/0 -> IGW`.
4. Create a NAT Gateway in a public subnet. Private route table: `0.0.0.0/0 -> NAT`.
5. Launch a t3.micro in a private subnet with no public IP. Use SSM Session Manager to connect (give the instance role `AmazonSSMManagedInstanceCore`).
6. From that instance run `curl ifconfig.me`. The output should be the NAT's Elastic IP.

### Lab 1.2 Backend behind an ALB
1. Launch 2 EC2 instances in private subnets. Install Node and run this repo's backend (see `deploy/bootstrap-ec2.sh` and `deploy/ecosystem.config.js`).
2. Add a `/health` endpoint to the backend if it does not exist.
3. Create a target group (health check `/health`) and an internet-facing ALB in public subnets.
4. SG rules: ALB SG allows 80/443 from anywhere. Instance SG allows the app port only from the ALB SG.
5. Hit the ALB DNS name. Refresh and confirm both instances answer (log the hostname).

### Lab 1.3 Domain and HTTPS
1. Register or use an existing domain. Create a hosted zone and set the registrar's name servers to the zone's NS records.
2. Request an ACM certificate for `api.yourdomain.com` using DNS validation.
3. Add an HTTPS listener (443) to the ALB with that certificate. HTTP listener redirects to HTTPS.
4. Create an Alias A record `api.yourdomain.com` to the ALB.
5. Verify: `dig api.yourdomain.com`, `curl -I https://api.yourdomain.com/health`.

### Lab 1.4 Break it
- Remove the ALB SG from the instance SG. Observe targets turn unhealthy. Fix it using the target health reason text.
- Delete the NAT route. Show that `yum update` or `npm install` hangs on the private instance. Restore it.
- Stop one instance. Confirm the ALB keeps serving.
- Change the health check path to a wrong path and read the failure reason.

### Lab 1.5 Route 53 policies
Create two records for the same name with weighted routing (90/10) pointing at two different ALBs or targets. Test with `dig` repeatedly. Then try failover routing with a health check.

## Checklist
- [ ] I can explain what makes a subnet public.
- [ ] I can draw the path of a request from the browser to a private instance and back.
- [ ] I know why the instance SG references the ALB SG, not an IP range.
- [ ] I can explain Alias vs CNAME.
- [ ] I can debug an unhealthy target.
