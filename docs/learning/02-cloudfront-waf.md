# Module 2: CloudFront and WAF

## Theory

### CloudFront (CDN)
- Caches content at edge locations close to users. Reduces latency and origin load.
- **Distribution**: has one or more **origins** (S3 bucket, ALB, any HTTP server) and **behaviors** (path pattern > origin + cache policy).
- **Origin Access Control (OAC)**: lets CloudFront read a private S3 bucket. The bucket stays non-public and the bucket policy allows only that distribution.
- **Cache policy** controls what forms the cache key (headers, cookies, query strings, TTL). **Origin request policy** controls what is forwarded to the origin. Forwarding fewer things gives a higher cache hit ratio.
- Invalidations (`/*`) remove cached objects. Better: use hashed file names (Angular builds do this) and a short TTL for `index.html`.
- SPA routing: Angular uses client-side routes, so map 403/404 from S3 to `/index.html` with status 200 (custom error responses).
- HTTPS: certificate must be in **us-east-1** (ACM). Add the domain as an alternate domain name (CNAME) and an Alias record in Route 53.
- Typical architecture: `/` and static files from S3, `/api/*` from the ALB with caching disabled.

### WAF
- Web Application Firewall at Layer 7. Attaches to CloudFront, ALB, API Gateway.
- **Web ACL** > ordered **rules** > action (Allow, Block, Count, CAPTCHA). Default action when no rule matches.
- **Managed rule groups**: `AWSManagedRulesCommonRuleSet`, `SQLiRuleSet`, `KnownBadInputsRuleSet`, `AmazonIpReputationList`.
- **Rate-based rule**: block an IP exceeding N requests per 5 minutes.
- Always start new rules in **Count** mode, check the logs, then switch to Block.
- WAF scope for CloudFront is `CLOUDFRONT` and must be created in us-east-1. For ALB the scope is `REGIONAL`.
- Logging: send to CloudWatch Logs, S3 or Firehose. Log group name must start with `aws-waf-logs-`.
- WAF does not replace secure code (parameterized queries, input validation, authz).

## Labs

### Lab 2.1 Static frontend on S3 + CloudFront
1. In `frontend/`, run `npm ci && npm run build`. Note the output folder in `dist/`.
2. Create a private S3 bucket. Upload the build output.
3. Create a CloudFront distribution with the bucket as origin using OAC. Set default root object `index.html`. Apply the generated bucket policy.
4. Add custom error responses for 403 and 404 to `/index.html` (200).
5. Open the distribution domain. Refresh on a deep link such as `/login` and confirm it works.

### Lab 2.2 Cache behavior
1. Run `curl -I https://<dist>.cloudfront.net/main.js` twice. Compare the `X-Cache` header (`Miss from cloudfront` then `Hit from cloudfront`) and `Age`.
2. Update `index.html` in S3. See stale content. Run an invalidation for `/index.html`. Confirm the update.
3. Change the cache policy TTL and observe.

### Lab 2.3 API behind CloudFront
Add the ALB from Module 1 as a second origin. Add a behavior `/api/*` using the `CachingDisabled` policy and `AllViewer` origin request policy. Update the frontend `environment.ts` to call `/api` on the same domain. This also removes CORS issues.

### Lab 2.4 Custom domain
Request an ACM cert in us-east-1 for `app.yourdomain.com`, add it to the distribution, create a Route 53 Alias record.

### Lab 2.5 WAF
1. Create a Web ACL (scope CloudFront) with Common rule set, SQLi rule set and a rate-based rule of 100 requests per 5 minutes. Associate it with the distribution.
2. Enable logging to a CloudWatch log group `aws-waf-logs-neo`.
3. Test: `curl "https://app.yourdomain.com/api/users?id=1' OR '1'='1"` and check the log for a block or count.
4. Loop 200 quick requests (`for i in {1..200}; do curl -s -o /dev/null -w "%{http_code}\n" URL; done`) and observe 403 after the limit.
5. Set one rule to Count, generate traffic, then query logs to find false positives.

## Checklist
- [ ] I can explain cache key vs origin request policy.
- [ ] I can explain why S3 stays private with OAC.
- [ ] I know why the ACM cert region differs for CloudFront.
- [ ] I can explain Count vs Block and why to start with Count.
- [ ] I can read a WAF log entry and find which rule matched.
