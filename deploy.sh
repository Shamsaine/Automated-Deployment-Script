#!/bin/bash

# =============================================================================
# Automated Deployment Script
# DevOps Intern Stage 1 Task - HNG Internship
# =============================================================================
# Description: Automates setup, deployment, and configuration of Dockerized 
#              applications on remote Linux servers
# Author: HNG DevOps Intern
# Date: October 2025
# =============================================================================

#set -euo pipefail  # Exit on error, undefined vars, pipe failures

# Global Variables
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${SCRIPT_DIR}/logs"
LOG_FILE="${LOG_DIR}/deploy_$(date +%Y%m%d_%H%M%S).log"
CLEANUP_MODE=false

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# =============================================================================
# Utility Functions
# =============================================================================

# Logging function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    
    echo -e "${timestamp} [${level}] ${message}" | tee -a "${LOG_FILE}"
    
    case "${level}" in
        "ERROR")   echo -e "${RED}[ERROR]${NC} ${message}" >&2 ;;
        "SUCCESS") echo -e "${GREEN}[SUCCESS]${NC} ${message}" ;;
        "WARNING") echo -e "${YELLOW}[WARNING]${NC} ${message}" ;;
        "INFO")    echo -e "${BLUE}[INFO]${NC} ${message}" ;;
    esac
}

# Error handling with cleanup
error_exit() {
    local exit_code=${1:-1}
    local message=${2:-"An error occurred"}
    log "ERROR" "${message}"
    log "ERROR" "Script exiting with code ${exit_code}"
    exit "${exit_code}"
}

# Trap function for unexpected errors
trap_error() {
    local exit_code=$?
    local line_number=$1
    log "ERROR" "Unexpected error on line ${line_number}. Exit code: ${exit_code}"
    cleanup_on_error
    exit "${exit_code}"
}

# Set up error trapping
trap 'trap_error ${LINENO}' ERR

# Initialize logging
initialize_logging() {
    mkdir -p "${LOG_DIR}"
    touch "${LOG_FILE}"
    log "INFO" "=== Deployment Script Started ==="
    log "INFO" "Log file: ${LOG_FILE}"
}

# Cleanup function
cleanup_on_error() {
    log "WARNING" "Performing cleanup due to error..."
    # Add any cleanup logic here
}

# Validate input function
validate_input() {
    local input="$1"
    local field_name="$2"
    local pattern="${3:-.*}"
    
    if [[ -z "${input}" ]]; then
        error_exit 2 "${field_name} cannot be empty"
    fi
    
    if [[ ! "${input}" =~ ${pattern} ]]; then
        error_exit 2 "${field_name} format is invalid"
    fi
}

# =============================================================================
# Parameter Collection Functions
# =============================================================================

collect_git_parameters() {
    log "INFO" "Collecting Git repository parameters..."
    
    echo -e "${BLUE}=== Git Repository Configuration ===${NC}"
    
    # Git Repository URL
    read -p "Enter Git Repository URL: " REPO_URL
    validate_input "${REPO_URL}" "Repository URL" "^https?://.*\.git$|^git@.*\.git$"
    
    # Personal Access Token
    read -s -p "Enter Personal Access Token (PAT): " PAT
    echo  # New line after password input
    validate_input "${PAT}" "Personal Access Token"
    
    # Branch name (optional)
    read -p "Enter branch name (default: main): " BRANCH
    BRANCH="${BRANCH:-main}"
    
    log "SUCCESS" "Git parameters collected successfully"
}

collect_ssh_parameters() {
    log "INFO" "Collecting SSH connection parameters..."
    
    echo -e "${BLUE}=== Remote Server Configuration ===${NC}"
    
    # SSH Username
    read -p "Enter SSH username: " SSH_USER
    validate_input "${SSH_USER}" "SSH Username"
    
    # Server IP
    read -p "Enter server IP address: " SERVER_IP
    validate_input "${SERVER_IP}" "Server IP" "^([0-9]{1,3}\.){3}[0-9]{1,3}$|^[a-zA-Z0-9.-]+$"
    
    # SSH Key Path
    read -p "Enter SSH private key path: " SSH_KEY_PATH
    validate_input "${SSH_KEY_PATH}" "SSH Key Path"
    
    if [[ ! -f "${SSH_KEY_PATH}" ]]; then
        error_exit 2 "SSH key file not found: ${SSH_KEY_PATH}"
    fi
    
    # Application Port
    read -p "Enter application port (internal container port): " APP_PORT
    validate_input "${APP_PORT}" "Application Port" "^[0-9]+$"
    
    log "SUCCESS" "SSH parameters collected successfully"
}

# =============================================================================
# Repository Management Functions
# =============================================================================

clone_repository() {
    log "INFO" "Starting repository operations..."
    
    # Extract repository name from URL
    REPO_NAME=$(basename "${REPO_URL}" .git)
    REPO_DIR="${SCRIPT_DIR}/${REPO_NAME}"
    
    # Check if repository already exists
    if [[ -d "${REPO_DIR}" ]]; then
        log "WARNING" "Repository directory exists. Pulling latest changes..."
        cd "${REPO_DIR}"
        
        # Configure git with PAT for existing repo
        git remote set-url origin "https://${PAT}@${REPO_URL#https://}"
        
        # Pull latest changes
        if git pull origin "${BRANCH}"; then
            log "SUCCESS" "Repository updated successfully"
        else
            error_exit 3 "Failed to pull latest changes"
        fi
    else
        log "INFO" "Cloning repository..."
        
        # Clone with PAT authentication
        AUTHENTICATED_URL="https://${PAT}@${REPO_URL#https://}"
        
        if git clone -b "${BRANCH}" "${AUTHENTICATED_URL}" "${REPO_DIR}"; then
            log "SUCCESS" "Repository cloned successfully"
            cd "${REPO_DIR}"
        else
            error_exit 3 "Failed to clone repository"
        fi
    fi
    
    # Verify Dockerfile or docker-compose.yml exists
    if [[ -f "Dockerfile" ]] || [[ -f "docker-compose.yml" ]] || [[ -f "docker-compose.yaml" ]]; then
        log "SUCCESS" "Docker configuration files found"
    else
        error_exit 3 "No Dockerfile or docker-compose.yml found in repository"
    fi
}

# =============================================================================
# SSH and Remote Server Functions
# =============================================================================

test_ssh_connection() {
    log "INFO" "Testing SSH connection to ${SERVER_IP}..."
    
    # Test SSH connection
    if ssh -i "${SSH_KEY_PATH}" -o ConnectTimeout=10 -o StrictHostKeyChecking=no \
           "${SSH_USER}@${SERVER_IP}" "echo 'SSH connection successful'" &>/dev/null; then
        log "SUCCESS" "SSH connection established successfully"
    else
        error_exit 4 "Failed to establish SSH connection to ${SERVER_IP}"
    fi
    
    # Test connectivity (ping)
    if ping -c 3 "${SERVER_IP}" &>/dev/null; then
        log "SUCCESS" "Server is reachable via ping"
    else
        log "WARNING" "Server ping failed, but SSH connection works"
    fi
}

execute_remote_command() {
    local command="$1"
    local description="$2"
    
    log "INFO" "${description}"
    
    if ssh -i "${SSH_KEY_PATH}" -o StrictHostKeyChecking=no \
           "${SSH_USER}@${SERVER_IP}" "${command}"; then
        log "SUCCESS" "${description} completed successfully"
        return 0
    else
        log "ERROR" "${description} failed"
        return 1
    fi
}

# =============================================================================
# Remote Environment Setup Functions
# =============================================================================

setup_remote_environment() {
    log "INFO" "Setting up remote environment..."
    
    # Update system packages
    execute_remote_command "sudo apt-get update -y" "Updating system packages"
    
    # Install required packages
    local install_cmd="sudo apt-get install -y curl wget git apt-transport-https ca-certificates gnupg lsb-release"
    execute_remote_command "${install_cmd}" "Installing basic packages"
    
    # Install Docker
    install_docker
    
    # Install Docker Compose
    install_docker_compose
    
    # Install Nginx
    install_nginx
    
    # Configure user permissions
    execute_remote_command "sudo usermod -aG docker ${SSH_USER}" "Adding user to Docker group"
    
    # Start and enable services
    execute_remote_command "sudo systemctl enable docker nginx" "Enabling services"
    execute_remote_command "sudo systemctl start docker nginx" "Starting services"
    
    log "SUCCESS" "Remote environment setup completed"
}

install_docker() {
    log "INFO" "Installing Docker..."
    
    # Check if Docker is already installed
    if execute_remote_command "docker --version" "Checking Docker installation" 2>/dev/null; then
        log "INFO" "Docker is already installed"
        return 0
    fi
    
    # Install Docker
    local docker_install_cmd="curl -fsSL https://get.docker.com | sudo sh"
    execute_remote_command "${docker_install_cmd}" "Installing Docker"
}

install_docker_compose() {
    log "INFO" "Installing Docker Compose..."
    
    # Check if Docker Compose is already installed
    if execute_remote_command "docker-compose --version" "Checking Docker Compose installation" 2>/dev/null; then
        log "INFO" "Docker Compose is already installed"
        return 0
    fi
    
    # Install Docker Compose
    local compose_install_cmd='sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose && sudo chmod +x /usr/local/bin/docker-compose'
    execute_remote_command "${compose_install_cmd}" "Installing Docker Compose"
}

install_nginx() {
    log "INFO" "Installing Nginx..."
    
    # Install Nginx
    execute_remote_command "sudo apt-get install -y nginx" "Installing Nginx"
    
    # Verify Nginx installation
    execute_remote_command "nginx -version" "Verifying Nginx installation"
}

# =============================================================================
# Application Deployment Functions
# =============================================================================

deploy_application() {
    log "INFO" "Starting application deployment..."
    
    # Transfer project files
    transfer_project_files
    
    # Deploy based on configuration type
    if [[ -f "${REPO_DIR}/docker-compose.yml" ]] || [[ -f "${REPO_DIR}/docker-compose.yaml" ]]; then
        deploy_with_compose
    elif [[ -f "${REPO_DIR}/Dockerfile" ]]; then
        deploy_with_dockerfile
    else
        error_exit 5 "No valid Docker configuration found"
    fi
    
    # Validate deployment
    validate_container_deployment
}

transfer_project_files() {
    log "INFO" "Transferring project files to remote server..."
    
    local remote_dir="/home/${SSH_USER}/app"
    
    # Create remote directory
    execute_remote_command "mkdir -p ${remote_dir}" "Creating remote directory"
    
    # Transfer files using rsync
    if rsync -avz -e "ssh -i ${SSH_KEY_PATH} -o StrictHostKeyChecking=no" \
             "${REPO_DIR}/" "${SSH_USER}@${SERVER_IP}:${remote_dir}/"; then
        log "SUCCESS" "Project files transferred successfully"
    else
        error_exit 5 "Failed to transfer project files"
    fi
    
    REMOTE_APP_DIR="${remote_dir}"
}

deploy_with_compose() {
    log "INFO" "Deploying with Docker Compose..."
    
    # Stop existing containers
    execute_remote_command "cd ${REMOTE_APP_DIR} && docker-compose down" "Stopping existing containers" || true
    
    # Build and start containers
    execute_remote_command "cd ${REMOTE_APP_DIR} && docker-compose up -d --build" "Building and starting containers with Compose"
}

deploy_with_dockerfile() {
    log "INFO" "Deploying with Dockerfile..."
    
    local image_name="${REPO_NAME}:latest"
    local container_name="${REPO_NAME}-app"
    
    # Stop and remove existing container
    execute_remote_command "docker stop ${container_name} && docker rm ${container_name}" "Removing existing container" || true
    
    # Build new image
    execute_remote_command "cd ${REMOTE_APP_DIR} && docker build -t ${image_name} ." "Building Docker image"
    
    # Run new container
    execute_remote_command "docker run -d --name ${container_name} -p ${APP_PORT}:${APP_PORT} ${image_name}" "Starting new container"
}

validate_container_deployment() {
    log "INFO" "Validating container deployment..."
    
    # Check if containers are running
    if execute_remote_command "docker ps" "Checking running containers"; then
        log "SUCCESS" "Containers are running"
    else
        error_exit 5 "No containers are running"
    fi
    
    # Test application port
    if execute_remote_command "curl -f http://localhost:${APP_PORT} || wget -q --spider http://localhost:${APP_PORT}" "Testing application endpoint" 2>/dev/null; then
        log "SUCCESS" "Application is responding on port ${APP_PORT}"
    else
        log "WARNING" "Application endpoint test failed - this might be normal if the app doesn't respond to GET /"
    fi
}

# =============================================================================
# Nginx Configuration Functions
# =============================================================================

configure_nginx() {
    log "INFO" "Configuring Nginx reverse proxy..."
    
    # Generate Nginx configuration
    generate_nginx_config
    
    # Test configuration
    execute_remote_command "sudo nginx -t" "Testing Nginx configuration"
    
    # Reload Nginx
    execute_remote_command "sudo systemctl reload nginx" "Reloading Nginx"
    
    log "SUCCESS" "Nginx configuration completed"
}

generate_nginx_config() {
    log "INFO" "Generating Nginx configuration file..."
    
    local config_content="server {
    listen 80;
    server_name ${SERVER_IP};
    
    location / {
        proxy_pass http://localhost:${APP_PORT};
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        
        # Timeout settings
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }
    
    # Health check endpoint
    location /health {
        access_log off;
        return 200 \"healthy\";
        add_header Content-Type text/plain;
    }
}"

    # Write configuration to remote server
    execute_remote_command "echo '${config_content}' | sudo tee /etc/nginx/sites-available/${REPO_NAME}" "Creating Nginx site configuration"
    
    # Enable the site
    execute_remote_command "sudo ln -sf /etc/nginx/sites-available/${REPO_NAME} /etc/nginx/sites-enabled/" "Enabling Nginx site"
    
    # Remove default site if it exists
    execute_remote_command "sudo rm -f /etc/nginx/sites-enabled/default" "Removing default Nginx site" || true
}

# =============================================================================
# Validation Functions
# =============================================================================

validate_deployment() {
    log "INFO" "Performing comprehensive deployment validation..."
    
    # Check Docker service
    execute_remote_command "sudo systemctl is-active docker" "Checking Docker service status"
    
    # Check Nginx service
    execute_remote_command "sudo systemctl is-active nginx" "Checking Nginx service status"
    
    # Test Nginx proxy
    test_nginx_proxy
    
    # Final endpoint test
    final_endpoint_test
    
    log "SUCCESS" "Deployment validation completed successfully"
}

test_nginx_proxy() {
    log "INFO" "Testing Nginx proxy functionality..."
    
    # Test from remote server
    if execute_remote_command "curl -f http://localhost" "Testing Nginx proxy from server" 2>/dev/null; then
        log "SUCCESS" "Nginx proxy is working correctly"
    else
        log "WARNING" "Nginx proxy test failed - checking configuration..."
        execute_remote_command "sudo nginx -T" "Displaying Nginx configuration"
    fi
}

final_endpoint_test() {
    log "INFO" "Performing final endpoint tests..."
    
    # Test external access
    if curl -f --connect-timeout 10 "http://${SERVER_IP}" &>/dev/null; then
        log "SUCCESS" "External endpoint test passed - application is accessible"
    else
        log "WARNING" "External endpoint test failed - check firewall and network settings"
    fi
    
    # Display final status
    execute_remote_command "docker ps --format 'table {{.Names}}\\t{{.Status}}\\t{{.Ports}}'" "Final container status"
}

# =============================================================================
# Cleanup Functions
# =============================================================================

cleanup_deployment() {
    log "INFO" "Starting cleanup process..."
    
    # Stop and remove containers
    execute_remote_command "cd ${REMOTE_APP_DIR} && docker-compose down" "Stopping Docker Compose services" || true
    execute_remote_command "docker stop \$(docker ps -aq) && docker rm \$(docker ps -aq)" "Stopping and removing all containers" || true
    
    # Remove images
    execute_remote_command "docker rmi \$(docker images -q)" "Removing Docker images" || true
    
    # Remove Nginx configuration
    execute_remote_command "sudo rm -f /etc/nginx/sites-enabled/${REPO_NAME} /etc/nginx/sites-available/${REPO_NAME}" "Removing Nginx configuration" || true
    execute_remote_command "sudo systemctl reload nginx" "Reloading Nginx" || true
    
    # Remove application directory
    execute_remote_command "rm -rf ${REMOTE_APP_DIR}" "Removing application directory" || true
    
    log "SUCCESS" "Cleanup completed"
}

# =============================================================================
# Main Script Logic
# =============================================================================

usage() {
    echo "Usage: $0 [--cleanup]"
    echo "  --cleanup    Remove all deployed resources and configurations"
    exit 1
}

main() {
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --cleanup)
                CLEANUP_MODE=true
                shift
                ;;
            -h|--help)
                usage
                ;;
            *)
                log "ERROR" "Unknown option: $1"
                usage
                ;;
        esac
    done
    
    # Initialize logging
    initialize_logging
    
    if [[ "${CLEANUP_MODE}" == "true" ]]; then
        log "INFO" "Running in cleanup mode"
        
        # Still need parameters for cleanup
        collect_ssh_parameters
        test_ssh_connection
        cleanup_deployment
        
        log "SUCCESS" "Cleanup process completed successfully"
        return 0
    fi
    
    # Normal deployment flow
    log "INFO" "Starting automated deployment process"
    
    # Stage 1: Collect Parameters
    collect_git_parameters
    collect_ssh_parameters
    
    # Stage 2: Clone Repository
    clone_repository
    
    # Stage 3: Test SSH Connection
    test_ssh_connection
    
    # Stage 4: Setup Remote Environment
    setup_remote_environment
    
    # Stage 5: Deploy Application
    deploy_application
    
    # Stage 6: Configure Nginx
    configure_nginx
    
    # Stage 7: Validate Deployment
    validate_deployment
    
    log "SUCCESS" "=== Deployment completed successfully! ==="
    log "INFO" "Application should be accessible at: http://${SERVER_IP}"
    log "INFO" "Log file saved to: ${LOG_FILE}"
}

# Execute main function with all arguments
main "$@"
