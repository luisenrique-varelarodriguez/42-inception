# 📖 User Documentation

This document explains how to use the Inception project from an end-user perspective.

## 📦 Provided Services

The infrastructure provides mandatory and bonus services:

### Mandatory Services

### 1. NGINX Web Server
- **Purpose:** Web server and reverse proxy
- **Port:** 443 (HTTPS only)
- **Features:** 
  - TLSv1.2/TLSv1.3 encryption
  - Self-signed SSL certificate
  - Serves static files and proxies PHP requests to WordPress

### 2. WordPress CMS
- **Purpose:** Content management system
- **Port:** 9000 (internal, PHP-FPM)
- **Features:**
  - Complete WordPress installation
  - Two user accounts (admin + author)
  - Automated setup and configuration
  - Persistent data storage
  - Redis object caching when Redis is available during first setup

### 3. MariaDB Database
- **Purpose:** Relational database
- **Port:** 3306 (internal only)
- **Features:**
  - WordPress database storage
  - Automated initialization
  - Persistent data storage
  - Secure user configuration

### Bonus Services

### 4. Adminer
- **Purpose:** Database management tool
- **Port:** 8080 (HTTP)
- **URL:** http://localhost:8080
- **Features:**
  - Web interface for MariaDB
  - Execute SQL queries
  - Import/export data
  - View and edit tables

### 5. Redis Cache
- **Purpose:** Object cache for WordPress
- **Port:** 6379 (internal)
- **Features:**
  - In-memory caching
  - Accelerates WordPress
  - Reduces database load

### 6. Docker Secrets
- **Purpose:** Secure credential management
- **Location:** `/run/secrets/` in containers
- **Features:**
  - Read-only files mounted into the services that need them
  - Credentials stored outside the container environment

### 7. Portainer
- **Purpose:** Docker management interface
- **Port:** 9443 (HTTPS)
- **URL:** https://localhost:9443
- **Features:**
  - Visual container management
  - Real-time monitoring
  - Image and network administration
  - Web-based dashboard

### 8. FTP Server
- **Purpose:** File transfer to WordPress
- **Port:** 21, 21100-21110
- **Features:**
  - Upload/download WordPress files
  - Direct volume access
  - Secure authentication

## 🚀 Starting the Project

### First-Time Setup

1. Copy `srcs/.env.example` to `srcs/.env` and set your domain, 42 login, and author email. Create the files under `srcs/.secrets/` using the [README setup commands](README.md#installation).
2. Map `DOMAIN_NAME` to the Docker host's IP address in `/etc/hosts` on the machine that will open the site. Use `127.0.0.1` if you browse from the same machine that runs Docker.
3. Run `make` from the repository root to create the data directories and HTTPS certificate, then build and start the services.
4. Run `make ps` to check the services. The first build and initialization can take several minutes.

## 🛑 Stopping the Project

### Stop Services (Keep Data)
```bash
make down
```
Or:
```bash
docker compose -f srcs/docker-compose.yml down
```

This stops and removes containers but preserves your data in `~/data/`.

### Stop Without Removing Containers
```bash
make stop
```

This simply stops the containers without removing them.

## 🌐 Accessing the Website

### Main Website
Open your browser and navigate to:
```
https://lvarela.42.fr
```
(Replace `lvarela` with your login)

**Note:** You'll see a security warning because the SSL certificate is self-signed. This is expected. Click "Advanced" → "Proceed to site" (or equivalent in your browser).

### WordPress Admin Panel
Access the administration interface at:
```
https://lvarela.42.fr/wp-admin
```

Log in with the username from `srcs/.secrets/wp_admin_user.txt` and the password from `srcs/.secrets/wp_admin_pass.txt`.

## 🔐 Managing Credentials

### Where Credentials Are Stored
Compose reads settings from `srcs/.env` and credentials from `srcs/.secrets/`. Both paths are ignored by Git.

### Available Credentials

| Account | Username | Password file under `srcs/.secrets/` |
|---------|----------|---------------------------------------|
| WordPress administrator | `wp_admin_user.txt` | `wp_admin_pass.txt` |
| WordPress author | `wordpress_user.txt` | `wordpress_user_password.txt` |
| MariaDB root | `root` | `mysql_root_password.txt` |
| MariaDB user for WordPress and Adminer | `mysql_user.txt` | `mysql_user_password.txt` |
| FTP | `ftp_user.txt` | `ftp_pass.txt` |
| Portainer administrator | `admin` | `portainer_admin_pass.txt` |

The WordPress author can create and edit their own posts. Set the author's email and the database name in `srcs/.env` using `WORDPRESS_USER_EMAIL` and `MYSQL_DATABASE`.

### Changing Credentials

Use the application's account settings to change an existing password. WordPress stores its account passwords in MariaDB, so the secret files supply the initial passwords. For a database account used by WordPress, coordinate the database password change with updates to the secret file and WordPress's database configuration.

If you used a password that was committed to Git, rotate it in the affected service and anywhere else you reused it.

## 📊 Checking Service Status

### View All Services
```bash
make ps
```
Or:
```bash
docker compose -f srcs/docker-compose.yml ps
```

**Healthy output example:**
```
NAME        IMAGE         STATUS                    PORTS
mariadb     mariadb       Up 2 minutes (healthy)
wordpress   wordpress     Up 2 minutes (healthy)
nginx       nginx         Up 2 minutes (healthy)    0.0.0.0:443->443/tcp
```

All services should show `(healthy)` status.

### View Service Logs

**All services:**
```bash
make logs
```

**Specific service:**
```bash
docker compose -f srcs/docker-compose.yml logs -f [service_name]
```

Examples:
```bash
docker compose -f srcs/docker-compose.yml logs -f nginx
docker compose -f srcs/docker-compose.yml logs -f wordpress
docker compose -f srcs/docker-compose.yml logs -f mariadb
```

**Tip:** Press `Ctrl+C` to stop following logs.

### Check Health Status

```bash
docker inspect mariadb --format='{{.State.Health.Status}}'
docker inspect wordpress --format='{{.State.Health.Status}}'
docker inspect nginx --format='{{.State.Health.Status}}'
```

Should all return: `healthy`

## 🔧 Common Operations

### Restart All Services
```bash
make restart
```

### Restart Specific Service
```bash
docker compose -f srcs/docker-compose.yml restart [service_name]
```

### Execute Command in Container
```bash
docker exec -it [container_name] bash
```

Examples:
```bash
docker exec -it nginx bash
docker exec -it wordpress bash
docker exec -it mariadb bash
```

### View WordPress Files
```bash
ls -la ~/data/wordpress/
```

### View Database Files
```bash
ls -la ~/data/mariadb/
```

## 🆘 Troubleshooting

### Can't Access Website (502 Bad Gateway)

**Cause:** WordPress or MariaDB not fully started.

**Solution:**
```bash
# Check logs
docker compose -f srcs/docker-compose.yml logs wordpress
docker compose -f srcs/docker-compose.yml logs mariadb

# Wait 30-60 seconds for initialization
# Check health status
make ps
```

### Can't Access Website (403 Forbidden)

**Cause:** WordPress files not properly initialized.

**Solution:**
```bash
# Check WordPress container logs
docker compose -f srcs/docker-compose.yml logs wordpress

# Verify WordPress files exist
docker exec wordpress ls -la /var/www/html/

# Restart if needed
make restart
```

### Port 443 Already in Use

**Cause:** Another service using port 443.

**Solution:**
```bash
# Find the process
sudo lsof -i :443

# Stop it or change its port
# Then restart Inception
make down
make
```

### Service Unhealthy

**Cause:** Health check failing.

**Solution:**
```bash
# Check specific service logs
docker compose -f srcs/docker-compose.yml logs [service_name]

# Try restarting
docker compose -f srcs/docker-compose.yml restart [service_name]

# If persistent, rebuild with the existing data
make
```

### Lost Admin Password

Use the password reset link on the WordPress login page if email delivery is configured. You can also reset the account with WP-CLI inside the WordPress container.

### Permission Denied Errors

Check that your account can create directories under the configured data root. On Linux, `make clean` and `make fclean` can prompt for `sudo` to delete project files owned by container users.

## 📋 Quick Reference

| Command | Action |
|---------|--------|
| `make` | Build and start all services |
| `make down` | Stop and remove containers |
| `make stop` | Stop containers without removing |
| `make restart` | Restart all services |
| `make logs` | View logs (follow mode) |
| `make ps` | Show service status |
| `make clean` | Remove project containers, volumes, and data directories, keeping images |
| `make fclean` | Also remove project images |
| `make destroy` | Same as `make fclean` |

| URL | Purpose |
|-----|---------|
| `https://lvarela.42.fr` | Main website |
| `https://lvarela.42.fr/wp-admin` | Admin panel |
| `http://localhost:8080` | Adminer (database) |
| `https://localhost:9443` | Portainer (Docker management) |
| `ftp://localhost:21` | FTP server |

| Location | Content |
|----------|---------|
| `srcs/.env` | Domain and application settings |
| `srcs/.secrets/` | Local username and password files |
| `~/data/wordpress/` | WordPress files |
| `~/data/mariadb/` | Database files |
| `~/data/portainer/` | Portainer configuration |

## 🎁 Using Bonus Services

### Adminer - Database Management

**Access:** http://localhost:8080

**Login:**
- System: MySQL
- Server: mariadb
- Username from `srcs/.secrets/mysql_user.txt`
- Password from `srcs/.secrets/mysql_user_password.txt`
- Database: (your `MYSQL_DATABASE`)

**What you can do:**
- Browse all database tables
- Execute SQL queries directly
- View WordPress data structure
- Export database backups
- Import data

### Redis Cache - Performance Monitoring

**Check Redis status:**
```bash
# Verify Redis is running
docker exec redis redis-cli ping
# Should return: PONG

# View cache statistics
docker exec redis redis-cli INFO stats

# See cached keys
docker exec redis redis-cli KEYS *
```

**In WordPress:**
1. Go to WordPress Admin
2. Settings → Redis
3. View connection status and cache statistics
4. See cache hits/misses ratio

### Docker Secrets - Credential Security

Compose mounts the plain-text files from `srcs/.secrets/` read-only under `/run/secrets/` in the services that declare them. To confirm where the files are mounted, list them inside the relevant container.

```bash
docker exec mariadb ls -la /run/secrets/
```

### Portainer - Docker Management

**Access:** https://localhost:9443

**First-time setup:**
1. Open browser to https://localhost:9443
2. Accept self-signed certificate warning
3. Sign in as `admin` with the initial password from `srcs/.secrets/portainer_admin_pass.txt`
4. Select "Get Started" → "Local"
5. You'll see the Docker environment

**Main features:**

**Container Management:**
- View all running containers
- Start/stop/restart containers
- View real-time logs
- Execute commands in containers
- View resource usage (CPU, memory)

**Image Management:**
- List all Docker images
- Pull new images
- Remove unused images
- Build new images

**Network Management:**
- View Docker networks
- Create/remove networks
- Inspect network connections

**Volume Management:**
- List all volumes
- Browse volume contents
- Create/remove volumes

**Useful operations:**

```bash
# View WordPress logs through Portainer:
Containers → wordpress → Logs

# Restart NGINX:
Containers → nginx → Quick Actions → Restart

# Check resource usage:
Containers → View all → See CPU/Memory stats
```

### FTP Server - File Management

**Connect with terminal:**
```bash
# Basic FTP
ftp localhost
# Enter the values from srcs/.secrets/ftp_user.txt and srcs/.secrets/ftp_pass.txt.

# Or with lftp (better)
lftp -u ftpuser localhost
ls
cd wp-content/uploads
put myfile.jpg
get existingfile.jpg
quit
```

**Connect with FileZilla:**
1. Open FileZilla
2. Host: localhost
3. Enter the username from `srcs/.secrets/ftp_user.txt`
4. Enter the password from `srcs/.secrets/ftp_pass.txt`
5. Port: 21
6. Connect

**What you can do:**
- Upload media files to WordPress
- Download backups
- Edit theme files (be careful!)
- Manage plugins
- Access all WordPress directories

**FTP Directory Structure:**
```
/ (WordPress root)
├── wp-admin/
├── wp-content/
│   ├── themes/
│   ├── plugins/
│   └── uploads/
├── wp-includes/
└── wp-config.php
```

## 💡 Tips

- Always check `make ps` to verify all services are healthy
- Use `make logs` to troubleshoot any issues
- Keep `srcs/.secrets/` private and outside version control
- The self-signed SSL certificate warning is expected and safe to bypass for local development
