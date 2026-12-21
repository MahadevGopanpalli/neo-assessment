# Module 3: RDS

## Theory

- **RDS** is managed relational DB (MySQL, PostgreSQL, MariaDB, Oracle, SQL Server, Aurora). AWS handles patching, backups and failover. You cannot SSH to the host.
- **DB subnet group**: set of private subnets (at least 2 AZs) where RDS can place instances.
- **Security group**: allow the DB port (3306 MySQL, 5432 PostgreSQL) only from the app's SG. Set "Publicly accessible" to No.
- **Multi-AZ**: synchronous standby in another AZ for automatic failover (availability). Not for read scaling.
- **Read replicas**: asynchronous copies for read scaling. Can be promoted.
- **Backups**: automated daily snapshot + transaction logs give point-in-time restore (retention 1-35 days). Manual snapshots stay until deleted. A restore always creates a new instance.
- **Parameter group**: DB engine settings. Some changes need a reboot.
- **Storage**: gp3 is the default choice. Storage autoscaling avoids running out of space.
- **Encryption**: enable at creation (KMS). Cannot be enabled later without a snapshot copy. Use TLS in transit.
- **Credentials**: use Secrets Manager (managed master password with rotation). Do not keep passwords in code. `backend/.env` is only for local dev and must be git-ignored.
- **RDS Proxy**: pools connections, useful for Lambda or many short-lived connections.
- **Monitoring**: CloudWatch metrics (CPU, FreeStorageSpace, DatabaseConnections), Performance Insights, enhanced monitoring.
- Cost: instance hours + storage + backups beyond free allocation. Stop is temporary (auto-starts after 7 days).

## Check which database this app uses
Open `backend/src/config/db.js` and `backend/src/models/user.js`. Note the driver (for example Mongoose means MongoDB, which is not RDS; Sequelize or `mysql2`/`pg` means RDS). If the app uses MongoDB, do the labs with a small sample app, or use DocumentDB/Atlas for the app and RDS for the practice labs.

## Labs

### Lab 3.1 Create RDS in private subnets
1. Create a DB subnet group from the 2 private data subnets from Module 1.
2. Create a PostgreSQL or MySQL `db.t3.micro` or `db.t4g.micro`, single-AZ, not public, encrypted, with a new SG.
3. SG inbound: DB port from the backend instance SG only.
4. Let RDS manage the master password in Secrets Manager.

### Lab 3.2 Connect from the app
1. On a private EC2 (via SSM), install the client (`dnf install postgresql15` or `mariadb105`).
2. Fetch the secret: `aws secretsmanager get-secret-value --secret-id <arn> --query SecretString --output text | jq`.
3. Connect with `psql` or `mysql`, create a database and a table, insert rows.
4. Point the backend at RDS through environment variables, never hardcoded. Give the instance role `secretsmanager:GetSecretValue` for that secret only.

### Lab 3.3 Backups and recovery
1. Insert data, note the time, then delete a table.
2. Restore to a point in time just before the delete (creates a new instance).
3. Connect to the restored instance and recover the table data.
4. Take a manual snapshot, delete the instance, restore from the snapshot.

### Lab 3.4 High availability
1. Modify the instance to Multi-AZ.
2. Reboot with failover. Measure the downtime with a loop: `while true; do date; psql -c 'select 1'; sleep 1; done`.
3. Note the endpoint stays the same (DNS flips).

### Lab 3.5 Read replica and monitoring
Create a read replica, write on the primary and read on the replica, check `ReplicaLag` in CloudWatch. Open Performance Insights and run a slow query (`select pg_sleep(5)`) to find it. Create a CloudWatch alarm for `FreeStorageSpace` and `CPUUtilization`.

### Lab 3.6 Break it
Remove the SG rule and watch the connection time out. Change the password and see the app fail. Fill in what the error looks like for timeout (network) vs authentication failed (credentials).

## Checklist
- [ ] I can explain Multi-AZ vs read replica.
- [ ] I can restore a database to a point in time.
- [ ] I know why the DB is in a private subnet and how the app reaches it.
- [ ] I can explain where credentials live and who can read them.
