# Wisecow on Kubernetes

Containerised deployment of [Wisecow](https://github.com/nyrahul/wisecow) with TLS and CI/CD.

## Architecture
Client -- HTTPS --> Traefik Ingress (TLS termination) -- HTTP --> Service --> 3 Wisecow pods

Pipeline: lint -> build and push to GHCR -> deploy and HTTPS test on kind -> deploy to k3s

## Layout
| Path | Purpose |
|---|---|
| `wisecow.sh` | Application, unchanged from upstream |
| `Dockerfile` | Non-root Debian slim image |
| `k8s/` | Namespace, Deployment, Service, Ingress, certificates |
| `scripts/deploy.sh` | Deployment logic shared by local runs and CI |
| `scripts/health_checker.sh` | Problem 2: application health checker |
| `scripts/log_analyzer.py` | Problem 2: web server log analyser |
| `.github/workflows/ci-cd.yaml` | CI/CD pipeline |

## Run locally (kind)
```bash
docker build -t wisecow:dev .
kind create cluster
kind load docker-image wisecow:dev
helm install traefik traefik --repo https://traefik.github.io/charts --version 43.2.0 \
  -n traefik --create-namespace --set service.spec.type=ClusterIP --wait
bash scripts/deploy.sh wisecow:dev
kubectl -n traefik port-forward svc/traefik 8443:443
```
In a second terminal:
```bash
kubectl -n wisecow get secret wisecow-tls -o jsonpath='{.data.ca\.crt}' | base64 -d > ca.crt
curl --cacert ca.crt --resolve wisecow.local:8443:127.0.0.1 https://wisecow.local:8443/
```

## Continuous deployment to k3s (for example on EC2)
1. On an Ubuntu VM: `curl -sfL https://get.k3s.io | sh -s - --tls-san <PUBLIC_IP>` (includes Traefik).
2. Open ports 443 and 6443 in the security group.
3. Run `sudo sed 's/127.0.0.1/<PUBLIC_IP>/' /etc/rancher/k3s/k3s.yaml | base64 -w0`.
4. In GitHub, create the environment `production` with the secret `KUBE_CONFIG` (that output).
5. Add the repository variable `DEPLOY_ENABLED=true`.
6. Make the GHCR package public so the cluster can pull it.
7. Test: `curl -k --resolve wisecow.local:443:<PUBLIC_IP> https://wisecow.local/`

## Scripts
```bash
bash scripts/health_checker.sh https://example.com
python3 scripts/log_analyzer.py samples/access.log --top 3
```

## Design decisions and limitations
- TLS terminates at the Ingress because the application only speaks plain HTTP. Ingress to pod traffic is unencrypted.
- The certificate comes from a private CA. A public deployment would use a real domain with Let's Encrypt.
- Wisecow handles one connection per pod at a time, so it is not suited to high traffic.
- Traefik is used because the community ingress-nginx project has been retired.
- The CD kubeconfig is cluster-admin and port 6443 is reachable from GitHub runners. This is acceptable for a short-lived demo only; production would use a scoped ServiceAccount or a pull-based tool such as Argo CD.

## Screenshots
### CI/CD pipeline
![Pipeline](screenshots/pipeline.png)
### Kubernetes resources
![Resources](screenshots/resources.png)
### TLS verification
![TLS](screenshots/tls.png)
![Cow](screenshots/cow.png)
### Scripts
![Scripts](screenshots/scripts.png)
