# gatus role

[Gatus](https://github.com/TwiN/gatus) status page and health checks on Debian, extracted from the
official upstream container image on the control node and deployed as a standalone, unprivileged,
sandboxed systemd service with a SQLite store (no container runtime is installed on the target host).
Built to be exposed publicly: every endpoint is forced to hide its hostname, URL, conditions and
error text.

Disabled by default (`gatus_enabled: false`); with `false` the role stops and disables an existing
service. Tested on Debian 13 (trixie).

## Binary sourcing & verification

Upstream Gatus publishes no standalone release binaries (only source archives and multi-arch
container images). When `roles/gatus/files/gatus-<version>-linux-<arch>` is not already cached on
the control node, `tasks/install.yml` extracts `/gatus` from `ghcr.io/twin/gatus:v<version>` using
`docker` or `podman` on `localhost`, caches it in `roles/gatus/files/` (gitignored), and verifies its
SHA-256 against `gatus_binary_sha256` before copying it to `/opt/gatus/<version>/gatus`.

To compute the hash when bumping `gatus_version` (or adding `arm64`):

```bash
cid=$(docker create --platform linux/amd64 ghcr.io/twin/gatus:v5.38.0)
docker cp "$cid:/gatus" /tmp/gatus && docker rm "$cid" >/dev/null
sha256sum /tmp/gatus && rm /tmp/gatus   # -> gatus_binary_sha256.amd64
```

Use `GOARCH=arm64` and the `gatus-<version>-linux-arm64` name for arm64 hosts. Keeping the
binary out of git (ignored path or release artifact) is fine; the role only needs it on the
control machine at run time.

## Settings

| Variable                      | Default                   | Notes                                                                    |
| ----------------------------- | ------------------------- | ------------------------------------------------------------------------ |
| `gatus_enabled`               | `false`                   | `false` stops and disables an existing service.                          |
| `gatus_version`               | `5.38.0`                  | Selects `files/gatus-<version>-linux-<arch>` and `/opt/gatus/<version>`. |
| `gatus_arch`                  | `auto`                    | `auto`, `amd64` or `arm64`.                                              |
| `gatus_binary_sha256`         | amd64 entry               | Per-architecture sha256 of the upstream binary. Required.                |
| `gatus_keep_versions`         | `2`                       | Active version plus N-1 kept for rollback.                               |
| `gatus_listen_ip`             | `ansible_host`            | Specific IPv4; `0.0.0.0` is refused.                                     |
| `gatus_port`                  | `8080`                    |                                                                          |
| `gatus_gomemlimit`            | `64MiB`                   | Soft Go heap target.                                                     |
| `gatus_memory_max`            | `128M`                    | Hard cgroup ceiling.                                                     |
| `gatus_metrics_enabled`       | `true`                    | Prometheus metrics on `/metrics` (see "Public exposure").                |
| `gatus_default_interval`      | `60s`                     | Used by endpoints that set no `interval`.                                |
| `gatus_endpoints`             | core + monitoring checks  | Raw Gatus endpoint syntax. Override the whole list in host_vars.         |
| `gatus_endpoint_ui`           | all four `hide-*` true    | Enforced on every endpoint; cannot be overridden per endpoint.           |
| `gatus_allow_visible_details` | `false`                   | Only for internal instances; lifts the `hide-*` requirement.             |
| `gatus_ui`                    | `{title: Homelab Status}` | Top-level page settings (`title`, `header`, `logo`, `link`, `buttons`).  |

`meta/argument_specs.yml` lists every option. All inputs are validated before the host is touched.

### Endpoints

```yaml
gatus_endpoints:
  - name: Website
    group: public
    url: https://example.org/
    interval: 30s
    conditions:
      - "[STATUS] == 200"
      - "[RESPONSE_TIME] < 800"
  - name: DNS
    group: core
    url: 10.10.10.2
    dns: { query-name: debian.org, query-type: A }
    conditions: ["[DNS_RCODE] == NOERROR"]
```

`name`, `url` and a non-empty `conditions` list are required; names must be unique. The role adds
`interval` (if missing) and the enforced `ui` flags when it renders `/etc/gatus/config.yaml`.
Hiding the URL does not hide the name and group, so only list what you are happy to publish. ICMP
(`icmp://`) checks do not work because the unit has no capabilities; use HTTP, TCP or DNS checks.

## Public exposure

1. **Traefik** (edge host), using the `traefik` role so its validation applies:

   ```yaml
   traefik_rate_limit_enabled: true
   traefik_inflight_enabled: true
   traefik_services:
     - name: status
       upstream: "http://10.10.10.10:8080"
       public: true
       allow_public_unauthenticated: true
       middlewares: [rate-limit, in-flight]
   ```

2. **Cloudflare Tunnel:** add a public hostname `status.<domain>` -> `http://127.0.0.1:8081` (the
   loopback `tunnel` entrypoint, not 443 and not a wildcard).
3. **Block `/metrics` publicly.** `metrics: true` is served on the same listener, so the path would
   list your endpoint names. Prometheus scrapes `mon:8080` directly and does not need the public
   route: add a Cloudflare WAF custom rule that blocks `status.<domain>/metrics`, or set
   `gatus_metrics_enabled: false` and remove the Prometheus job.
4. **Rate limit per visitor in Cloudflare.** Behind the tunnel every request reaches Traefik from
   127.0.0.1, so the Traefik limit is one shared bucket and only a backstop.
5. **Firewall:** on the Gatus host allow TCP 8080 only from the edge host (and from Prometheus if it
   runs elsewhere). Leave the other monitoring ports (Loki 3100 etc.) as they are.
6. **Dependency to be aware of:** the page is unreachable when edge, Traefik or the tunnel is down,
   so it cannot show that outage to the public. Add an independent external check if that matters.

Verify from outside the network:

```bash
curl -s https://status.<domain>/api/v1/endpoints/statuses | grep -E '10\.10\.' || echo clean
curl -si https://status.<domain>/metrics | head -1      # blocked
curl -m 3 http://<gatus-ip>:8080                         # from an unauthorised host: times out
```

On the Gatus host: `grep -c 'hide-url: true' /etc/gatus/config.yaml` equals the endpoint count.

## Operations

- **Upgrade / rollback:** update `gatus_version` and `gatus_binary_sha256`, then run the role.
  The new binary is extracted from `ghcr.io/twin/gatus:v<version>` on the control node, the
  symlink `/usr/local/bin/gatus` moves to the new version, and the service restarts. To roll back,
  set the old version again (kept on the host while within `gatus_keep_versions`).
- **Refreshed binary, same version:** delete `roles/gatus/files/gatus-<version>-linux-<arch>`,
  update `gatus_binary_sha256` if needed, and re-run the role.
- **Check mode:** on a fresh clone without a cached binary, `--check` skips extraction and fails
  the local binary assertion; run once without `--check` (or extract the binary first).

## Troubleshooting

| Symptom                                 | Check                                                                                            |
| --------------------------------------- | ------------------------------------------------------------------------------------------------ |
| "Neither docker nor podman was found"   | Install `docker` or `podman` on the Ansible control node (or pre-populate `roles/gatus/files/`). |
| "does not match gatus_binary_sha256"    | Stale cached file or wrong hash; remove `files/gatus-*` to re-extract and verify `sha256sum`.    |
| Role refuses the `hide-*` settings      | `gatus_endpoint_ui` must keep all four flags true (public instances).                            |
| Service fails right after start         | `journalctl -u gatus`; usually a bad endpoint (Gatus validates on start).                        |
| SQLite or syscall errors in the journal | A syscall blocked by the filter; relax `SystemCallFilter` and re-run `systemd-analyze security`. |
| Health probe times out                  | `gatus_listen_ip` must be an address of this host; check the port is free.                       |
| Prometheus has no `gatus` job           | `gatus_enabled` must be true in the inventory seen by the prometheus role.                       |
