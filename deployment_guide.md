# Guía de Despliegue - Suite de Consentimientos Médicos

## Arquitectura General del Sistema

```
┌─────────────────────────────────────────────────────────────────┐
│                      CLIENTE (Navegador/Mobile)                  │
│  HTML5 Formularios → JavaScript → Webhook POST                   │
└────────────────────────┬────────────────────────────────────────┘
                         │ HTTPS
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│                    API Gateway / Firewall                         │
│                    (Cloudflare / AWS WAF)                         │
└────────────────────────┬────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│                         n8n Instance                              │
│  ┌────────────────┐                                               │
│  │ Webhook Nodes  │                                               │
│  │ (Recibir POST) │                                               │
│  └────────┬───────┘                                               │
│           │                                                       │
│  ┌────────▼─────────────┐                                        │
│  │ Code Nodes           │                                        │
│  │ (Validación, Riesgo) │                                        │
│  └────────┬─────────────┘                                        │
│           │                                                       │
│  ┌────────▼──────────┐        ┌──────────────────┐              │
│  │ Database Nodes    │───────▶│ PostgreSQL DB    │              │
│  │ (Insert/Update)   │        │ (Pacientes,      │              │
│  └─────────┬─────────┘        │  Consentimientos)│              │
│            │                  └──────────────────┘              │
│  ┌─────────▼────────────┐     ┌──────────────────┐              │
│  │ Gotenberg Nodes      │────▶│ Gotenberg        │              │
│  │ (HTML → PDF)         │     │ (HTML to PDF)    │              │
│  └─────────┬────────────┘     └──────────────────┘              │
│            │                                                     │
│  ┌─────────▼────────────┐     ┌──────────────────┐              │
│  │ Google Drive Nodes   │────▶│ Google Drive     │              │
│  │ (Upload PDFs)        │     │ (Storage)        │              │
│  └─────────┬────────────┘     └──────────────────┘              │
│            │                                                     │
│  ┌─────────▼────────────┐     ┌──────────────────┐              │
│  │ Gmail Nodes          │────▶│ Gmail API        │              │
│  │ (Send emails)        │     │ (Email)          │              │
│  └─────────┬────────────┘     └──────────────────┘              │
│            │                                                     │
│  ┌─────────▼────────────┐     ┌──────────────────┐              │
│  │ Telegram Nodes       │────▶│ Telegram Bot API │              │
│  │ (Notify dentist)     │     │ (Mensajes)       │              │
│  └──────────────────────┘     └──────────────────┘              │
└─────────────────────────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Servicios Externos                             │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐         │
│  │ Google   │  │ Gotenberg│  │ Gmail    │  │ Telegram │         │
│  │ Drive    │  │ (PDF)    │  │ (Email)  │  │ (Notify) │         │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘         │
└─────────────────────────────────────────────────────────────────┘
```

## Stack Recomendado por Componente

### Frontend
```
├── HTML5 / CSS3 / JavaScript vanilla
│   └─ O React (para complejidad mayor)
├── Webpack / Vite (build tool)
├── PostCSS (procesamiento CSS)
└─ Hosting: Vercel / Netlify / S3 + CloudFront
```

### Backend / Workflow
```
├── n8n 1.0+ (Workflow automation)
│   ├─ HTTP Request Nodes
│   ├─ Code Nodes (JavaScript/Node.js)
│   ├─ Database Nodes
│   └─ Integration Nodes (Google, Email, etc)
└─ Hosting: n8n Cloud / Self-hosted Docker
```

### Database
```
├── PostgreSQL 14+
│   ├─ Conexión SSL/TLS
│   ├─ Backup automático diario
│   ├─ Point-in-time recovery
│   └─ Conexión pooling (PgBouncer)
└─ Hosting: AWS RDS / Supabase / DigitalOcean Managed
```

### Documentos / PDF
```
├── Google Drive (almacenamiento)
├── Gotenberg (HTML → PDF)
│   └─ Self-hosted en Docker
└─ Alternativa: AWS S3 + Lambda + wkhtmltopdf
```

### Email
```
├── Gmail API (con OAuth2)
│   └─ Service Account + delegación de dominio
└─ Alternativa: SendGrid / Mailgun
```

## Opciones de Despliegue

### OPCIÓN 1: Cloud Completo (Recomendado para escala)

```yaml
Proveedor: AWS / GCP / Azure

Frontend:
  - Vercel (Next.js)
  - S3 + CloudFront (HTML estático)

Backend:
  - n8n Cloud
  - O ECS + Fargate (self-hosted)

Database:
  - RDS PostgreSQL
  - Automated backups, Multi-AZ

Storage:
  - S3 (PDFs / Archivos)
  - Google Drive (sincronización)

CDN:
  - CloudFront / CloudFlare

Cost: ~$200-500/mes en producción
```

### OPCIÓN 2: Self-Hosted Docker (Para control total)

```yaml
Infraestructura: VPS Linux (DigitalOcean / Linode / Hetzner)

Stack:
  - Docker Compose
  - Nginx (reverse proxy)
  - Certbot (SSL/ACME)

Servicios:
  - n8n (contenedor)
  - PostgreSQL (contenedor)
  - Gotenberg (contenedor)
  - Adminer (admin DB)

Almacenamiento:
  - Google Drive API
  - S3 compatible (MinIO opcional)

Cost: ~$50-100/mes (VPS) + dominio

docker-compose.yml:

version: '3.8'

services:
  postgres:
    image: postgres:15-alpine
    environment:
      POSTGRES_DB: medical_consents
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - n8n-net

  gotenberg:
    image: gotenberg/gotenberg:7
    networks:
      - n8n-net

  n8n:
    image: n8nio/n8n:latest
    environment:
      DB_TYPE: postgresdb
      DB_POSTGRESDB_HOST: postgres
      DB_POSTGRESDB_PORT: 5432
      DB_POSTGRESDB_USER: postgres
      DB_POSTGRESDB_PASSWORD: ${DB_PASSWORD}
      DB_POSTGRESDB_DATABASE: medical_consents
      N8N_HOST: n8n.tudominio.com
      N8N_PROTOCOL: https
      N8N_PORT: 5678
      WEBHOOK_URL: https://n8n.tudominio.com/
    volumes:
      - n8n_data:/home/node/.n8n
    networks:
      - n8n-net
    depends_on:
      - postgres

  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro
      - ./ssl:/etc/nginx/ssl:ro
      - ./frontend/dist:/usr/share/nginx/html:ro
    networks:
      - n8n-net
    depends_on:
      - n8n

volumes:
  postgres_data:
  n8n_data:

networks:
  n8n-net:
    driver: bridge
```

### OPCIÓN 3: Servidor Dedicado + Servicios SaaS Híbrido

```yaml
Servidor: Linux (Ubuntu 22.04 LTS)

Stack Local:
  - n8n (Docker)
  - PostgreSQL (Docker)
  - Gotenberg (Docker)
  - Nginx (Docker)

Servicios Externos:
  - Google Drive (API)
  - Gmail (API)
  - Telegram (Bot API)
  - CloudFlare DNS

Cost: ~$100-200/mes
```

## Checklist de Despliegue Seguro

### Seguridad

- [ ] HTTPS/TLS en todas las conexiones
- [ ] Certificados Let's Encrypt automáticos (Certbot)
- [ ] Firewall configurado (iptables / UFW)
- [ ] SSH keys (sin contraseña en producción)
- [ ] Fail2ban para brute-force protection
- [ ] Rate limiting en webhooks
- [ ] CORS configurado restrictivamente
- [ ] CSRF tokens en formularios
- [ ] Validación de entrada en todos los campos
- [ ] Sanitización de datos antes de almacenar
- [ ] Encriptación de datos sensibles (AES-256)
- [ ] Logs de auditoría en /var/log/consent-audit.log

```bash
# Ejemplo: Configurar Fail2ban para webhook
sudo apt install fail2ban

# /etc/fail2ban/jail.local
[webhook-protect]
enabled = true
port = http,https
filter = webhook-protect
logpath = /var/log/nginx/webhook.log
maxretry = 5
findtime = 300
bantime = 3600

# /etc/fail2ban/filter.d/webhook-protect.conf
[Definition]
failregex = ^<HOST> .* "(POST|GET) /webhook/medical-consent.*
ignoreregex =
```

### Performance & Monitoring

- [ ] CDN configurado (CloudFlare / CloudFront)
- [ ] Gzip/Brotli compression habilitado
- [ ] Database connection pooling (PgBouncer)
- [ ] Nginx caching configurado
- [ ] Monitoreo con Prometheus/Grafana o DataDog
- [ ] Alertas en Slack/Email para errores
- [ ] Backup automático PostgreSQL (diario)
- [ ] Backup de Google Drive folder
- [ ] Health checks cada 5 minutos

### Compliance & Legal

- [ ] Terms of Service publicados
- [ ] Privacy Policy conforme GDPR/CCPA
- [ ] Consentimiento para cookies/tracking
- [ ] Data Retention Policy implementada
- [ ] Right to be forgotten (GDPR)
- [ ] Data export capability
- [ ] Incident response plan
- [ ] Logs de acceso guardados 90+ días

## Workflow de Despliegue

### Pre-Deployment

```bash
# 1. Clonar repositorio
git clone https://github.com/tuorg/medical-consent.git
cd medical-consent

# 2. Instalar dependencias
npm install
python -m pip install -r requirements.txt

# 3. Configurar variables de entorno
cp .env.example .env
# Editar .env con valores reales

# 4. Ejecutar tests
npm run test
npm run test:e2e

# 5. Build del frontend
npm run build

# 6. Validar con linting
npm run lint
```

### Deployment

```bash
# 1. Sincronizar código
git pull origin main
npm install --production

# 2. Ejecutar migraciones DB
npx migrations up

# 3. Iniciar servicios Docker
docker-compose up -d

# 4. Verificar health checks
curl https://n8n.tudominio.com/health
curl https://api.tudominio.com/health

# 5. Ejecutar smoke tests
npm run test:smoke

# 6. Notificar al equipo
echo "✅ Deployment exitoso a $(date)" | mail -s "Deployment Report" team@tudominio.com
```

### Post-Deployment

```bash
# 1. Validar logs
docker-compose logs -f n8n | grep -i error

# 2. Monitorear métrica de consentimientos
SELECT COUNT(*) FROM consents WHERE created_at > NOW() - INTERVAL '1 hour';

# 3. Verificar emails están siendo enviados
tail -f /var/log/mail.log

# 4. Validar PDFs se están creando
ls -lh /mnt/pdfs/ | tail -20
```

## Configuración Nginx de Reverse Proxy

```nginx
# /etc/nginx/sites-available/consent-suite

upstream n8n_backend {
    server localhost:5678;
    keepalive 32;
}

upstream api_backend {
    server localhost:3000;
    keepalive 32;
}

# Rate limiting
limit_req_zone $binary_remote_addr zone=webhook_limit:10m rate=10r/s;
limit_req_zone $binary_remote_addr zone=api_limit:10m rate=30r/s;

server {
    listen 80;
    server_name n8n.tudominio.com;
    
    # Redirigir a HTTPS
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name n8n.tudominio.com;

    # SSL Certificate
    ssl_certificate /etc/letsencrypt/live/n8n.tudominio.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/n8n.tudominio.com/privkey.pem;
    
    # SSL Configuration
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;

    # Headers de seguridad
    add_header Strict-Transport-Security "max-age=63072000; includeSubDomains" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;

    # Webhook endpoint
    location /webhook/medical-consent {
        limit_req zone=webhook_limit burst=20 nodelay;
        
        proxy_pass http://n8n_backend;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        proxy_read_timeout 300s;
        proxy_connect_timeout 75s;
    }

    # API endpoints
    location /api/ {
        limit_req zone=api_limit burst=50 nodelay;
        
        proxy_pass http://api_backend;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Frontend estático
    location / {
        root /var/www/consent-suite/dist;
        try_files $uri $uri/ /index.html;
        
        # Cache para assets estáticos
        location ~* \.(js|css|png|jpg|jpeg|gif|ico|woff|woff2)$ {
            expires 1y;
            add_header Cache-Control "public, immutable";
        }
    }

    # Health check endpoint
    location /health {
        access_log off;
        return 200 "OK\n";
        add_header Content-Type text/plain;
    }
}
```

## Monitoreo & Alertas

```bash
# Prometheus scrape config
# /etc/prometheus/prometheus.yml

global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'n8n'
    static_configs:
      - targets: ['localhost:5678']
    metrics_path: '/metrics'

  - job_name: 'postgres'
    static_configs:
      - targets: ['localhost:9187']

  - job_name: 'nginx'
    static_configs:
      - targets: ['localhost:9113']

# Alerting Rules
# /etc/prometheus/alerts.yml

groups:
  - name: consent_alerts
    interval: 30s
    rules:
      - alert: HighWebhookErrorRate
        expr: rate(http_requests_total{job="n8n",status=~"5.."}[5m]) > 0.05
        for: 10m
        annotations:
          summary: "Alta tasa de errores en webhook"

      - alert: DatabaseDown
        expr: up{job="postgres"} == 0
        for: 2m
        annotations:
          summary: "Base de datos no responde"

      - alert: DiskSpaceRunningLow
        expr: node_filesystem_avail_bytes{mountpoint="/var"} / node_filesystem_size_bytes{mountpoint="/var"} < 0.1
        for: 5m
        annotations:
          summary: "Espacio en disco bajo (< 10%)"
```

## Scaling Horizontal (Cuando crezca)

```yaml
# Con Kubernetes (opcional)

apiVersion: apps/v1
kind: Deployment
metadata:
  name: n8n-deployment
spec:
  replicas: 3
  selector:
    matchLabels:
      app: n8n
  template:
    metadata:
      labels:
        app: n8n
    spec:
      containers:
      - name: n8n
        image: n8nio/n8n:latest
        resources:
          requests:
            memory: "512Mi"
            cpu: "250m"
          limits:
            memory: "2Gi"
            cpu: "1000m"
        env:
        - name: DB_TYPE
          value: postgresdb
        - name: DB_POSTGRESDB_HOST
          value: postgres-service
```
