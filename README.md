# 🐳 Inception

*This project has been created as part of the 42 curriculum by lvarela*

## Description

A Docker infrastructure project that sets up a complete web stack with NGINX, WordPress, and MariaDB. This project demonstrates containerization, orchestration, and system administration skills by building a multi-service infrastructure from scratch using Docker Compose.

## 📋 Overview

This project creates a small infrastructure using Docker Compose with the following services:

### Mandatory Services

- **NGINX** - Web server with TLSv1.2/TLSv1.3 support
- **WordPress** - CMS with PHP-FPM 8.2
- **MariaDB** - Database server

### Bonus Services

- **Adminer** - Web-based database management tool
- **Redis** - Object cache for WordPress acceleration
- **Portainer** - Docker container management interface
- **FTP Server** - File transfer for WordPress volume

**Additional Feature:**
- **Docker Secrets** - Secure credential management system

Each service runs in its own container built from custom Dockerfiles using Debian 12 Bookworm.
Each image uses its service name and a project-specific tag, for example `nginx:inception-srcs` in the default project.

## 🚀 Quick Start

### Prerequisites

- Docker Engine with a Compose plugin that supports `docker compose config --environment`
- Make, Bash, and OpenSSL

### Installation

Run the setup commands from the root of your checkout.

1. Copy the Compose settings and edit `DOMAIN_NAME`, `LOGIN`, and `WORDPRESS_USER_EMAIL` in `srcs/.env`.

   ```bash
   cp srcs/.env.example srcs/.env
   vim srcs/.env
   ```

2. Create the secret files. Run this block once in a clean checkout. Each file holds one username or password, and the block protects existing files from being overwritten.

   ```bash
   (
       set -eC
       umask 077
       mkdir -p srcs/.secrets

       printf '%s\n' wordpress_user > srcs/.secrets/mysql_user.txt
       openssl rand -hex 24 > srcs/.secrets/mysql_user_password.txt
       openssl rand -hex 24 > srcs/.secrets/mysql_root_password.txt

       printf '%s\n' site-owner > srcs/.secrets/wp_admin_user.txt
       openssl rand -hex 24 > srcs/.secrets/wp_admin_pass.txt
       printf '%s\n' site-author > srcs/.secrets/wordpress_user.txt
       openssl rand -hex 24 > srcs/.secrets/wordpress_user_password.txt

       # Credentials for the FTP and Portainer bonus services
       printf '%s\n' ftpuser > srcs/.secrets/ftp_user.txt
       openssl rand -hex 24 > srcs/.secrets/ftp_pass.txt
       openssl rand -hex 24 > srcs/.secrets/portainer_admin_pass.txt
   )
   ```

   If you choose a different WordPress administrator username, avoid `admin` or `administrator` anywhere in the name, regardless of case. Choose a different username for the author. Git ignores `srcs/.env` and `srcs/.secrets/`.

3. Add the configured domain to `/etc/hosts` on the machine that will open the site. Replace `your-login.42.fr` with your `DOMAIN_NAME` and use the VM's IP if browsing from outside the VM.

   ```text
   127.0.0.1 your-login.42.fr
   ```

4. Build and start the services. Make creates the data directories and generates the self-signed HTTPS certificate for `DOMAIN_NAME`.

   ```bash
   make
   make ps
   ```

5. Open `https://your-login.42.fr` with your configured domain. Use the username and password from `wp_admin_user.txt` and `wp_admin_pass.txt` to sign in at `/wp-admin/`. Use `wordpress_user.txt` and `wordpress_user_password.txt` for the author account.

## ⚙️ Configuration

Use `srcs/.env` for the domain, login, database name and host, site title, and author email. Set `DB_HOST=mariadb` to use the database service on the Compose network. Use `srcs/.secrets/` for account names and passwords.

## 🎯 Usage

### Makefile Commands

```bash
make        # Build and start all services
make cert   # Prepare the HTTPS certificate
make down   # Stop and remove containers
make stop   # Stop services
make restart # Restart services
make logs   # View logs
make ps     # Show container status
make clean  # Remove project containers, volumes, and data directories
make fclean # Also remove project images
make destroy # Same as make fclean
```

`make clean` and `make fclean` delete this project's persistent data. Use `make down` to stop the stack and keep its data. On Linux, cleanup may prompt for `sudo` if container ownership prevents deletion.

### Docker Compose Commands

```bash
make cert
data_dir="${INCEPTION_DATA_DIR:-$HOME/data}"
mkdir -p "$data_dir/mariadb" "$data_dir/wordpress" "$data_dir/portainer"
docker compose -f srcs/docker-compose.yml up -d --build
docker compose -f srcs/docker-compose.yml down
docker compose -f srcs/docker-compose.yml logs -f
```

## 📁 Project Structure

```
inception/
├── Makefile
├── README.md
├── USER_DOC.md
├── DEV_DOC.md
├── DEFENSE_CHECKLIST.md
└── srcs/
    ├── docker-compose.yml
    ├── .env.example
    ├── ssl/
    └── requirements/
        ├── mariadb/
        │   ├── Dockerfile
        │   ├── conf/50-server.cnf
        │   └── tools/script.sh
        ├── nginx/
        │   ├── Dockerfile
        │   ├── conf/default.conf
        │   └── tools/script.sh
        ├── wordpress/
        │   ├── Dockerfile
        │   └── tools/script.sh
        └── bonus/
            ├── adminer/
            │   ├── Dockerfile
            │   └── tools/script.sh
            ├── redis/
            │   ├── Dockerfile
            │   └── tools/script.sh
            └── ftp/
                ├── Dockerfile
                └── tools/script.sh
```

## 🏗️ Architecture

### Mandatory Services
```
┌─────────────────────┐
│       NGINX         │  Port: 443 (TLS)
│   (Web Server)      │
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│     WordPress       │  Port: 9000
│     (PHP-FPM)       │
└──────────┬──────────┘
           │
┌──────────▼──────────┐
│      MariaDB        │  Port: 3306
│     (Database)      │
└─────────────────────┘
```

### Complete Architecture with Bonus
```
Port 443  → NGINX (WordPress)
Port 8080 → Adminer (DB Management)
Port 9443 → Portainer (Docker Management)
Port 21   → FTP Server → WordPress Volume

WordPress ←→ Redis (Cache)
WordPress ←→ MariaDB (Database)
Adminer   ←→ MariaDB
FTP       ←→ WordPress Files
Portainer ←→ Docker Socket (manages all containers)

🔐 Docker Secrets → Secure credential storage for all services
```

## 🎁 Bonus Services

### Adminer - Database Management
**Access:** http://localhost:8080

Web-based interface for managing MariaDB. Lightweight alternative to phpMyAdmin.

**Features:**
- View and edit database tables
- Execute SQL queries
- Import/export data
- User-friendly interface

Use `mysql_user.txt` and `mysql_user_password.txt` in `srcs/.secrets/` to sign in.

### Redis - Object Cache
**Purpose:** Accelerates WordPress by caching database queries in memory

**Benefits:**
- Faster page load times
- Reduced database load
- Improved scalability

**Verification:**
- WordPress Admin → Settings → Redis
- Or: `docker exec redis redis-cli ping` → should return PONG

### Docker Secrets - Secure Credential Management
Compose mounts the secret files from `srcs/.secrets/` in `/run/secrets/` for each service that needs them. These are plain-text files on the host. The setup commands create them with access limited to your account.

**Secrets used:**
- `mysql_root_password` - MariaDB root password
- `mysql_user`, `mysql_user_password` - WordPress database credentials
- `wp_admin_user`, `wp_admin_pass` - WordPress admin credentials
- `wordpress_user`, `wordpress_user_password` - Additional user credentials
- `ftp_user`, `ftp_pass` - FTP server credentials
- `portainer_admin_pass` - Initial Portainer administrator password

### Portainer - Docker Management Interface
**Access:** https://localhost:9443

Web-based interface for managing Docker containers, images, networks, and volumes.

**Features:**
- Visual container management (start, stop, restart, logs)
- Image management (pull, remove, build)
- Network and volume administration
- Real-time container statistics
- User-friendly dashboard

**First-time setup:**
1. Access https://localhost:9443
2. Sign in as `admin` with the initial password from `srcs/.secrets/portainer_admin_pass.txt`
3. Select "Local" environment
4. Manage all Inception containers from the interface

**Use cases:**
- Monitor container health and resource usage
- View logs without terminal commands
- Quick container restart/stop
- Visual network topology

### FTP Server
**Access:** ftp://localhost:21

Allows file transfer to/from WordPress volume.

Use `ftp_user.txt` and `ftp_pass.txt` in `srcs/.secrets/` to sign in.

**Usage:**
```bash
ftp localhost
# Or with lftp:
lftp -u ftpuser localhost
```

## 🔍 Technical Details

### Volumes
Data persists in bind mounts:
- `~/data/mariadb` → MariaDB data
- `~/data/wordpress` → WordPress files
- `~/data/portainer` → Portainer configuration

To use a different data root, export `INCEPTION_DATA_DIR` as an absolute directory before starting or cleaning the project.

### Network
- Bridge network named `inception`
- Services communicate via service names
- Only port 443 exposed to host

### Security
- SSL/TLS with self-signed certificates
- Network isolation
- Health checks for proper service orchestration
- Restart policy: `unless-stopped`
- Domain-based configuration

## 🐛 Troubleshooting

### Port 443 Already in Use
```bash
sudo lsof -i :443  # Find process using the port
```

### View Logs
```bash
docker compose -f srcs/docker-compose.yml logs -f [service_name]
```

### Reset the Project's Data and Images
```bash
make fclean
make
```

## 📚 Resources

### Documentation
- [Docker Documentation](https://docs.docker.com/)
- [Docker Compose](https://docs.docker.com/compose/)
- [NGINX Docs](https://nginx.org/en/docs/)
- [WordPress](https://wordpress.org/support/)
- [MariaDB](https://mariadb.org/documentation/)

### AI Usage
This project was developed with assistance from AI tools (GitHub Copilot) for:
- Optimizing Dockerfile best practices
- Debugging shell scripts and Docker Compose configurations
- Generating documentation structure
- Understanding Docker networking and volume management

All AI-generated code was reviewed, tested, and understood before integration.

## 🔬 Technical Concepts

### Virtual Machines vs Docker

**Virtual Machines (VMs):**
- Full OS virtualization with hypervisor
- Each VM includes complete guest OS
- Higher resource overhead (GB of RAM, disk)
- Slower startup times (minutes)
- Strong isolation at hardware level

**Docker Containers:**
- OS-level virtualization, shares host kernel
- Only application and dependencies packaged
- Minimal resource overhead (MB of RAM, disk)
- Fast startup times (seconds)
- Process-level isolation with namespaces/cgroups

**Why Docker for this project:**
- Lightweight and efficient for web services
- Fast iteration and development
- Easy reproducibility across environments
- Better resource utilization

### Secrets vs Environment Variables

- Compose interpolates settings such as the domain and database name from `srcs/.env` into the service configuration.
- Compose mounts credentials as read-only files only in the services that declare those secrets. `docker inspect` can show the mounts. The container environment holds only the settings passed as environment variables.

### Docker Network vs Host Network

**Docker Network (bridge):**
- Isolated network for containers
- Service discovery via container names
- Port mapping required for external access
- Better security through isolation
- Used in this project (`inception` bridge network)

**Host Network:**
- Container shares host's network stack
- No network isolation
- No port mapping needed
- Performance benefit (no NAT overhead)
- Security risk - not recommended
- **Forbidden in subject requirements**

### Docker Volumes vs Bind Mounts

**Docker Volumes:**
- Managed by Docker in `/var/lib/docker/volumes/`
- Created and destroyed with `docker volume` commands
- Portable across hosts
- Better performance on some systems
- Docker handles permissions

**Bind Mounts:**
- Mount host directory directly into container
- Full path specified (`/home/user/data`)
- Changes immediately visible on host
- User controls permissions and location
- Used in this project for easy access and subject compliance

**Why Bind Mounts here:**
- Subject requires volumes at `/home/login/data`
- Easy inspection and backup from host
- Direct access for troubleshooting
- Meets project requirements explicitly

## 📝 License

MIT License - see [LICENSE](LICENSE) file for details.

---

Made with ❤️ for 42 School

