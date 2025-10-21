# 🚀 Automated Deployment Script

**DevOps Intern Stage 1 Task — Automated Deployment Bash Script**

## 📋 Project Overview

This project contains a robust, production-grade Bash script (`deploy.sh`) that automates the complete setup, deployment, and configuration of a Dockerized application on a remote Linux server. The script demonstrates real-world DevOps workflows including automation, deployment orchestration, and reliability engineering.

## 🎯 Objective

Develop an automated deployment solution that can:
- Clone and deploy applications from Git repositories
- Configure remote servers with Docker and Nginx
- Set up reverse proxy configurations
- Ensure deployment reliability with proper error handling and logging

## 🛠️ Features

### Core Functionality
- **Interactive Parameter Collection**: Prompts for and validates user inputs
- **Git Integration**: Authenticates and clones repositories using Personal Access Tokens
- **Remote Server Management**: SSH-based remote operations with connectivity checks
- **Docker Deployment**: Automated container building and deployment
- **Nginx Configuration**: Dynamic reverse proxy setup with SSL readiness
- **Comprehensive Validation**: End-to-end deployment verification
- **Production-Ready Logging**: Timestamped logs with detailed success/failure tracking
- **Idempotent Operations**: Safe re-runs without breaking existing setups

### Technical Requirements
- POSIX-compliant Bash scripting
- Comprehensive error handling with meaningful exit codes
- Trap functions for unexpected errors
- Support for cleanup operations
- No dependency on configuration management tools (Ansible, Terraform)

## 🏗️ Script Workflow

### 1. Parameter Collection
- Git Repository URL
- Personal Access Token (PAT) for authentication
- Branch name (defaults to `main`)
- Remote server SSH credentials (username, IP, SSH key path)
- Application port configuration

### 2. Repository Management
- Authenticate and clone repository using PAT
- Handle existing repositories with pull operations
- Branch switching and validation
- Dockerfile/docker-compose.yml verification

### 3. Remote Server Setup
- SSH connectivity validation
- System package updates
- Docker, Docker Compose, and Nginx installation
- Service configuration and startup
- User permissions management

### 4. Application Deployment
- Secure file transfer (scp/rsync)
- Container building and orchestration
- Health checks and log validation
- Port accessibility confirmation

### 5. Nginx Configuration
- Dynamic reverse proxy configuration
- HTTP to container port forwarding
- SSL readiness preparation
- Configuration testing and service reload

### 6. Deployment Validation
- Docker service verification
- Container health monitoring
- Nginx proxy functionality testing
- Local and remote endpoint testing

## 📁 Project Structure

```
.
├── deploy.sh           # Main deployment script
├── README.md          # Project documentation
└── logs/              # Deployment logs (generated)
    └── deploy_YYYYMMDD.log
```

## 🚀 Usage

1. Make the script executable:
   ```bash
   chmod +x deploy.sh
   ```

2. Run the deployment script:
   ```bash
   ./deploy.sh
   ```

3. Follow the interactive prompts to provide:
   - Repository details
   - Server credentials
   - Configuration preferences

### Optional Cleanup
```bash
./deploy.sh --cleanup
```

## 📝 Requirements

### Local Environment
- Bash shell (POSIX-compliant)
- SSH client
- Git (for repository operations)
- Network connectivity to target server

### Remote Server
- Linux-based operating system
- SSH access with key-based authentication
- Sudo privileges for package installation
- Internet connectivity for package downloads

## 🔧 Configuration

The script dynamically configures:
- Docker environment and networking
- Nginx virtual hosts and proxy settings
- Firewall rules (if applicable)
- Service startup and monitoring

## 📊 Logging and Monitoring

- **Comprehensive Logging**: All operations logged with timestamps
- **Error Tracking**: Detailed error messages and stack traces
- **Success Validation**: Confirmation of each deployment stage
- **Performance Metrics**: Deployment timing and resource usage

## 🛡️ Error Handling

- **Graceful Failures**: Proper cleanup on script interruption
- **Meaningful Exit Codes**: Stage-specific error identification
- **Rollback Capability**: Safe restoration of previous states
- **Validation Checks**: Pre-deployment environment verification

## 🔄 Idempotency

The script ensures:
- Safe re-execution without conflicts
- Graceful handling of existing configurations
- Container replacement without service disruption
- Network and resource conflict resolution

## 🎯 DevOps Best Practices

This project demonstrates:
- **Infrastructure as Code**: Automated server configuration
- **Continuous Deployment**: Streamlined application updates
- **Monitoring and Logging**: Comprehensive operation tracking
- **Security**: SSH key-based authentication and secure transfers
- **Reliability**: Error handling and validation at every step

## 📚 Learning Outcomes

- Bash scripting for production environments
- Docker containerization and orchestration
- Nginx configuration and reverse proxy setup
- SSH-based remote server management
- Git integration with token-based authentication
- DevOps automation and deployment strategies

## 🎓 Task Context

This project is part of the HNG DevOps Internship Stage 1 assessment, designed to evaluate practical DevOps skills including automation, deployment, and reliability engineering in real-world scenarios.

---

*Built with ❤️ for the HNG DevOps Internship Program*