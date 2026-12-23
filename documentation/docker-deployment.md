# Docker deployment

Docker runs in the container docker01. It needs the features `nesting=1` and `keyctl=1`,
which `04-containers.sh` sets. Proxmox recommends a virtual machine for Docker in
production; here a VM would be too slow without KVM.

`05-services.sh` installs Docker from the official Docker repository and starts
`configurations/docker/compose.yaml`:

- `nginx:stable`, published on port 8080 of docker01 and 8081 of the Proxmox host
- website files mounted read-only
- a named volume, `lab_nginx-logs`
- a health check, and `restart: unless-stopped`, so it returns after a reboot

```bash
pct enter 103
cd /opt/lab
docker compose ps
docker compose logs --tail 20
docker compose restart
docker volume ls
```

![Docker](../screenshots/docker/01-containers.png)
