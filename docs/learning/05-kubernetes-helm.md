# Module 5: Docker, Kubernetes, Helm

## Theory

### Docker
- Image = layered, immutable filesystem + metadata. Container = running instance.
- Dockerfile instructions: `FROM`, `WORKDIR`, `COPY`, `RUN`, `ENV`, `EXPOSE`, `CMD`/`ENTRYPOINT`. Copy `package*.json` first and run `npm ci` before copying source to reuse the layer cache.
- **Multi-stage builds**: build in a Node image, serve the Angular output from a small nginx image. Run as non-root. Add `.dockerignore`.
- Tags: avoid `latest` in deployments. Use the git SHA.

### Kubernetes core objects
- **Cluster**: control plane (API server, etcd, scheduler, controllers) + worker nodes (kubelet, container runtime, kube-proxy).
- **Pod**: smallest unit, one or more containers sharing network and storage.
- **Deployment** > **ReplicaSet** > Pods. Handles rolling updates and rollback.
- **Service**: stable virtual IP and DNS name. Types: ClusterIP (internal), NodePort, LoadBalancer.
- **Ingress** + ingress controller (nginx or AWS Load Balancer Controller): HTTP routing into the cluster.
- **ConfigMap / Secret**: config and sensitive data (Secrets are only base64, so use external secrets or encryption at rest).
- **Probes**: liveness (restart), readiness (receive traffic), startup.
- **Resources**: `requests` (scheduling) and `limits` (cap). Missing requests cause noisy neighbors.
- **HPA**: scales replicas on CPU or custom metrics. **StatefulSet**, **DaemonSet**, **Job/CronJob** for other workloads.
- **Namespaces**, **RBAC** (Role, RoleBinding, ServiceAccount), **NetworkPolicy**.
- **PV/PVC/StorageClass** for storage.
- Debug loop: `kubectl get`, `describe`, `logs`, `exec`, `get events`. Common states: `ImagePullBackOff`, `CrashLoopBackOff`, `Pending`, `OOMKilled`.

### Helm
- Package manager for Kubernetes. **Chart** = templates + `values.yaml` + `Chart.yaml`. **Release** = installed chart instance with revision history.
- Templating (Go templates): `{{ .Values.image.tag }}`, `include`, `_helpers.tpl`, `if`, `range`, `toYaml | nindent`.
- Commands: `helm create`, `lint`, `template`, `install`, `upgrade --install`, `rollback`, `history`, `uninstall`, `dependency update`.
- Per-environment values files: `values-dev.yaml`, `values-prod.yaml`.
- Hooks (pre-install, pre-upgrade jobs) for migrations.

### EKS (after local practice)
Managed control plane. Node groups or Fargate. IAM Roles for Service Accounts (IRSA) or Pod Identity for AWS access. AWS Load Balancer Controller creates ALBs from Ingress. The control plane costs about USD 0.10 per hour, so destroy it after labs.

## Labs

### Lab 5.1 Dockerize this project
1. `backend/Dockerfile` (Node, `npm ci --omit=dev`, non-root user, `CMD ["node", "dist/index.js"]` or per `package.json`).
2. `frontend/Dockerfile` multi-stage: build with Node, copy output to `nginx:alpine`, add an nginx config with SPA fallback.
3. `docker compose` with frontend, backend and a database container. Environment from `.env` (git-ignored).
4. Compare image sizes. Run `docker history` and `trivy image` to scan.

### Lab 5.2 Local cluster
1. `kind create cluster --name lab`.
2. Load images: `kind load docker-image backend:dev --name lab`.
3. Write raw manifests: Namespace, Deployment (2 replicas, probes, resources), Service, ConfigMap, Secret.
4. `kubectl port-forward svc/backend 8080:80` and test.

### Lab 5.3 Operate it
- Rolling update: change the image tag, watch `kubectl rollout status`. Roll back with `kubectl rollout undo`.
- Scale: `kubectl scale`, then add an HPA and generate load.
- Delete a pod and watch it be recreated.
- Install ingress-nginx and expose the app on a hostname.

### Lab 5.4 Break it
- Wrong image name > `ImagePullBackOff`. Fix it.
- Bad readiness probe path > pods never Ready, Service has no endpoints (`kubectl get endpoints`).
- Memory limit too low with a leak > `OOMKilled`.
- Request 100 CPUs > `Pending`. Read `describe pod`.
- A Service selector label typo > no traffic.

### Lab 5.5 Build the Helm chart
1. `helm create neo` then trim templates to: deployment, service, ingress, configmap, secret reference, hpa.
2. Make image repo/tag, replicas, env vars, resources and ingress host configurable in `values.yaml`.
3. `helm lint`, `helm template . | kubectl apply --dry-run=client -f -`.
4. `helm upgrade --install neo ./helm/neo -n dev --create-namespace -f values-dev.yaml`.
5. Change the replica count with `--set`, view `helm history`, roll back.
6. Add a subchart dependency (Bitnami PostgreSQL) and wire the connection env.

### Lab 5.6 Security basics
Add a ServiceAccount with a minimal Role, `securityContext` (non-root, read-only root filesystem), a default-deny NetworkPolicy plus allow rules (kind needs a CNI that supports it, such as Calico or Cilium).

### Lab 5.7 EKS (optional, costs money)
Create an EKS cluster with Terraform (`terraform-aws-modules/eks/aws`), install the AWS Load Balancer Controller via Helm, deploy your chart with an ALB Ingress, then `terraform destroy`.

## Checklist
- [ ] I can explain Pod vs Deployment vs Service vs Ingress.
- [ ] I can debug CrashLoopBackOff and Pending using `describe` and `logs`.
- [ ] I can write a Helm template with values and a helper.
- [ ] I can explain requests vs limits, liveness vs readiness.
- [ ] I can roll back a bad release in kubectl and Helm.
