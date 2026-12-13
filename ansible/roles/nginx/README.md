# nginx

Ansible role to install, harden and configure **nginx**.

- Distro packages **or** official nginx.org packages (stable / mainline)
- Hardened defaults: TLS 1.2/1.3 with Mozilla-intermediate ciphers, no `server_tokens`, security headers, HSTS, sane timeouts, catch-all server for unknown hosts
- One file per vhost in `conf.d/`, upstreams, reverse proxy + WebSocket, basic auth, rate-limit zones, `stub_status`
- `nginx -t` gates every full run **before** the reload handler fires
- FQCN modules, argument-spec validation, Molecule tests

Supported: Debian 13. TLS vhosts need nginx >= 1.25.1 (`http2 on;`).
Debian/Ubuntu and RHEL-family code paths exist, but older distro packages cannot serve TLS vhosts.

## Requirements

- ansible-core >= 2.15, collection `ansible.posix` (`ansible-galaxy collection install -r meta/requirements.yml`)
- Facts must be gathered. Run with `become: true`.
- Official repo on Debian family needs `python3-debian` (installed by the role).

## Quick start

```yaml
- hosts: web
  become: true
  roles:
    - role: nginx
      vars:
        nginx_upstreams:
          - name: app
            keepalive: 32
            servers: ["10.0.0.11:8080", "10.0.0.12:8080"]
        nginx_vhosts:
          - name: example.com
            server_name: [example.com, www.example.com]
            ssl:
              certificate: /etc/ssl/example.com/fullchain.pem
              certificate_key: /etc/ssl/example.com/privkey.pem
              acme_webroot: /var/www/acme
            locations:
              - { path: /, proxy_pass: "http://app", websocket: true }
              - { path: /static/, alias: /srv/app/static/ }
```

## Vhost schema (`nginx_vhosts` items)

| key                                               | description                                                                           |
| ------------------------------------------------- | ------------------------------------------------------------------------------------- |
| `name`                                            | **required**. File name (`conf.d/<name>.conf`) and default `server_name`              |
| `state`                                           | `present` (default) / `absent`                                                        |
| `server_name`                                     | list, default `[name]`                                                                |
| `root`, `index`                                   | passed through                                                                        |
| `default_server`                                  | bool; set `nginx_default_server: false` when using it                                 |
| `ssl.certificate`, `ssl.certificate_key`          | enables HTTPS, both required with `ssl`. Certificates are **not** issued by this role |
| `ssl.redirect`                                    | default `true`: port 80 redirects to HTTPS                                            |
| `ssl.acme_webroot`                                | serves `/.well-known/acme-challenge/` on port 80                                      |
| `ssl.hsts`                                        | override `nginx_hsts_enabled`                                                         |
| `ssl.trusted_certificate`                         | enables OCSP stapling (set `nginx_resolver`)                                          |
| `security_headers`                                | dict replacing `nginx_security_headers` for this vhost                                |
| `client_max_body_size`, `access_log`, `error_log` | per-vhost overrides                                                                   |
| `extra_directives`                                | raw lines at server level                                                             |
| `locations`                                       | list (below). Default: `/` with `try_files $uri $uri/ =404`                           |

Location keys: `path`, `modifier` (`=`, `~`, `~*`, `^~`), `proxy_pass`, `websocket`, `proxy_read_timeout`, `root`, `alias`, `try_files`, `return`, `allow`, `deny`, `auth_basic` + `auth_basic_user_file`, `directives` (raw lines).

## Notable variables

See `defaults/main.yml` (fully commented). Highlights: `nginx_install_method`, `nginx_official_channel`, `nginx_manage_service` (set `false` in containers), `nginx_log_formats` (JSON supported), `nginx_limit_req_zones`, `nginx_http_extra`, `nginx_htpasswd_files` (keep in Vault), `nginx_status_enabled`, `nginx_purge_unmanaged_confd`, `nginx_selinux_booleans`.

## Design notes and caveats

- **Header inheritance:** nginx drops server-level `add_header` in any block that defines its own `add_header`. Repeat headers there.
- **Debian layout:** the role writes its own `nginx.conf` and only includes `conf.d/*.conf`; `sites-available/enabled` is not used.
- **No DH params:** the cipher list is ECDHE-only, so `ssl_dhparam` is unnecessary.
- **Failure mode:** there is no rollback. If `nginx -t` fails, the running nginx keeps the old config, but the bad files stay on disk (a restart or reboot would fail), so fix forward. `.reload_pending` makes the next successful run reload.
- **Listen address changes** may need a manual `systemctl restart nginx`; a reload can fail to rebind and only log it.
- **Not in scope:** firewall rules, certificate issuance, `semanage port` for non-standard ports, `stream {}` blocks. Use `nginx_main_extra` / separate roles.
- **EL8 module streams:** the nginx.org repo is configured with `module_hotfixes` so it wins over the AppStream module.

## Testing

```bash
yamllint . && ansible-lint
molecule test
```

Tags: `nginx`, `nginx_install`, `nginx_configure`, `nginx_vhosts`, `nginx_service`.
