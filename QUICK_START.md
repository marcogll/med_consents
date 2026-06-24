# Quick Start Guide - Suite de Consentimientos Médicos
## Empezar en 30 minutos

---

## PASO 1: Clonar y configurar (5 minutos)

```bash
# Clonar repositorio
git clone https://github.com/tuorg/medical-consent-suite.git
cd medical-consent-suite

# Instalar dependencias
npm install

# Copiar variables de entorno
cp .env.example .env

# Editar .env con tus valores
nano .env
```

### Variables esenciales en .env:
```bash
# Frontend
REACT_APP_WEBHOOK_URL=https://n8n.tudominio.com/webhook/medical-consent
REACT_APP_API_URL=https://api.tudominio.com

# n8n (si es self-hosted)
N8N_HOST=n8n.tudominio.com
N8N_PROTOCOL=https
N8N_PORT=5678

# PostgreSQL
DATABASE_URL=postgresql://user:password@localhost:5432/medical_consents

# Google
GOOGLE_DRIVE_FOLDER_ID=tu_folder_id
GOOGLE_SERVICE_ACCOUNT_EMAIL=service@project.iam.gserviceaccount.com

# Gotenberg
GOTENBERG_URL=http://localhost:3000

# Clinic
CLINIC_ID=clinic-001
CLINIC_NAME=Tu Clínica Dental
```

---

## PASO 2: Iniciar Docker Compose (5 minutos)

```bash
# Iniciar todos los servicios
docker-compose up -d

# Esperar a que se inicien (escuchar logs)
docker-compose logs -f

# Verificar que todo esté corriendo
docker-compose ps

# Debería mostrar:
# postgres    Up (healthy)
# n8n         Up
# gotenberg   Up
# nginx       Up
```

### Si tienes error de puerto ocupado:
```bash
# Buscar qué está usando el puerto
sudo lsof -i :5678

# O cambiar puerto en docker-compose.yml
# ports: - "5679:5678"
```

---

## PASO 3: Crear base de datos (5 minutos)

```bash
# Acceder a PostgreSQL
docker-compose exec postgres psql -U postgres -d medical_consents

# Ejecutar el schema
\i /docker-entrypoint-initdb.d/schema.sql

# Verificar tablas
\dt

# Debería mostrar: patients, consents, procedures, dentists, clinics
```

O usar script automático:
```bash
npm run migrate:up
```

---

## PASO 4: Configurar n8n (10 minutos)

### Por la web:

1. Ir a `https://localhost:5678` (ignorar advertencia de certificado si es local)
2. Crear usuario admin
3. Importar flujo:
   ```bash
   npm run import:workflow
   ```
4. O crear manualmente:
   - New Workflow
   - Nombre: "Medical Consent Processor"
   - Agregar nodos en este orden:

**Nodo 1: Webhook (entrada)**
```
- Listen on: POST
- Path: /webhook/medical-consent
- Authentication: None (o Basic si lo prefieres)
```

**Nodo 2: Code (validación)**
```javascript
const payload = $input.first().json;
const errors = [];

if (!payload.patient?.email) errors.push('Email requerido');
if (!payload.consent?.form_id) errors.push('Form ID requerido');

if (errors.length > 0) {
  throw new Error(errors.join(', '));
}

return {
  ...payload,
  validated: true,
  timestamp: new Date().toISOString()
};
```

**Nodo 3: PostgreSQL (Insert)**
```
- Connection: PostgreSQL
- Query Type: Insert
- Table: consents
- Values:
  - patient_id: (generar UUID)
  - form_id: {{ $json.consent.form_id }}
  - form_name: {{ $json.consent.form_name }}
  - responses: {{ JSON.stringify($json.responses) }}
  - consent_given: {{ $json.consent.consent_given }}
  - submitted_at: {{ new Date().toISOString() }}
  - status: 'submitted'
```

**Nodo 4: Gotenberg (HTML → PDF)**
```
- URL: {{ $env.GOTENBERG_URL }}/forms/chromium/convert/html
- Request Type: POST
- Body:
  - html: {{ $json.html }}
```

**Nodo 5: Google Drive (Upload)**
```
- Authentication: Google Drive (OAuth)
- Operation: Upload
- Folder: {{ $env.GOOGLE_DRIVE_FOLDER_ID }}
- File Name: consent_{{ $json.patient.id }}_{{ new Date().getTime() }}.pdf
- Data: {{ $json.pdf (binary del nodo Gotenberg) }}
```

**Nodo 6: Gmail (Send)**
```
- Authentication: Gmail (OAuth)
- To: {{ $json.patient.email }}
- Subject: Tu consentimiento ha sido registrado
- HTML: <template con PDF link>
```

**Nodo 7: HTTP Response (Salida)**
```
- Status Code: 200
- Response Body: {
    "success": true,
    "consent_id": "{{ $json.id }}",
    "pdf_url": "{{ $json.pdf_url }}"
  }
```

5. Guardar y activar workflow

---

## PASO 5: Deploy frontend (5 minutos)

### Opción A: Local development
```bash
npm start
# Abre http://localhost:3000
```

### Opción B: Build para producción
```bash
npm run build

# Resultado en ./dist/
# Subir a:
# - Vercel: `vercel deploy`
# - Netlify: drag & drop ./dist
# - Nginx: copiar a /var/www/html

npm run build && npm run deploy:vercel
```

---

## PASO 6: Crear primer formulario (opcional, si prefieres interfaz visual)

### Acceder a n8n → Workflows → Medical Consent Processor

1. Click en "New Node"
2. Buscar "HTTP Request"
3. Configurar:
   ```
   Method: POST
   URL: http://localhost:3000/api/forms/consent_cleaning
   ```

O simplemente usar el archivo `medical_consent_suite.json` que ya incluye todas las configuraciones.

---

## PASO 7: Probar con webhook de ejemplo

```bash
# Crear archivo de prueba
cat > test_webhook.json << 'EOF'
{
  "event": "consent_submission",
  "timestamp": "2024-06-24T14:30:00Z",
  "patient": {
    "id": "PAT-001",
    "name": "Juan Pérez",
    "email": "juan@example.com",
    "phone": "+52-8441234567",
    "date_of_birth": "1990-03-15"
  },
  "consent": {
    "form_id": "consent_cleaning",
    "form_name": "Consentimiento Informado - Limpieza Dental",
    "submitted_at": "2024-06-24T14:30:00Z",
    "consent_given": true
  },
  "responses": {
    "procedure_info": {
      "procedure_type": "Profilaxis Estándar"
    },
    "risks_benefits": {
      "understand_procedure": true,
      "risks_acknowledged": true
    }
  }
}
EOF

# Enviar a webhook
curl -X POST http://localhost:5678/webhook/medical-consent \
  -H "Content-Type: application/json" \
  -d @test_webhook.json

# Debería retornar:
# {"success":true,"consent_id":"...","pdf_url":"..."}
```

---

## PASO 8: Verificar que todo funcione

```bash
# 1. Check webhook llegó a n8n
docker-compose logs n8n | grep "medical-consent"

# 2. Verificar base de datos
docker-compose exec postgres psql -U postgres -d medical_consents \
  -c "SELECT COUNT(*) FROM consents;"

# 3. Verificar PDF fue creado
ls -la /tmp/gotenberg/

# 4. Verificar email fue enviado
docker-compose logs gmail || check inbox
```

---

## URLs Locales (Development)

| Servicio | URL | Usuario | Contraseña |
|----------|-----|---------|-----------|
| Frontend | http://localhost:3000 | N/A | N/A |
| n8n | http://localhost:5678 | admin | (crear en setup) |
| Gotenberg | http://localhost:3000 | N/A | N/A |
| PostgreSQL | localhost:5432 | postgres | (from .env) |
| PgAdmin | http://localhost:5050 | admin@admin.com | admin |

---

## Troubleshooting Rápido

### "Error: EADDRINUSE :::5678"
```bash
# Puerto ya está en uso
lsof -i :5678
kill -9 <PID>

# O cambiar puerto en docker-compose.yml
```

### "Connection refused" en PostgreSQL
```bash
# Base de datos no está lista
docker-compose logs postgres
docker-compose restart postgres

# Esperar 10 segundos y reintentar
```

### "CORS error" en webhook
```bash
# Editar nginx.conf, añadir headers:
add_header Access-Control-Allow-Origin "*";
add_header Access-Control-Allow-Methods "POST, OPTIONS";
```

### "PDF no se genera"
```bash
# Verificar Gotenberg
curl http://localhost:3000/health

# Ver logs
docker-compose logs gotenberg
```

### "Google Drive no autentica"
```bash
# Regenerar credentials.json
npm run setup:google

# O en n8n:
# 1. Ir a Credentials
# 2. Create New → Google Drive
# 3. Seleccionar service account
```

---

## Próximos Pasos Recomendados

### Corto plazo (Hoy)
- [ ] Implementar todos los 5 consentimientos (cleaning, filling, extraction, whitening, implant)
- [ ] Customizar HTML/CSS con branding de clínica
- [ ] Crear plantilla de PDF final

### Mediano plazo (Esta semana)
- [ ] Conectar con Gmail / Telegram para notificaciones
- [ ] Agregar Google Drive para almacenamiento de PDFs
- [ ] Crear dashboard de consentimientos pendientes

### Largo plazo (Este mes)
- [ ] Implementar firma digital (DocuSign / Signaturit)
- [ ] Agregar autenticación de pacientes
- [ ] Crear reportes automáticos
- [ ] Implementar bilingüe (español/inglés)

---

## Documentación Completa

- `medical_consent_suite.json` - Cuestionarios en JSON
- `consent_webhooks_examples.json` - Ejemplos de payloads
- `ConsentForm.jsx` - Componente React
- `ConsentForm.css` - Estilos
- `database_schema.sql` - Estructura SQL
- `integration_guide.md` - Guía completa de integración
- `deployment_guide.md` - Deploy a producción
- `practical_examples.md` - Código de ejemplo

---

## Soporte & Contacto

Para preguntas:
```
Email: support@tudominio.com
Slack: #medical-consent-suite
Docs: https://docs.tudominio.com/consent-suite
```

---

## Checklist Final

- [ ] .env configurado
- [ ] Docker Compose iniciado
- [ ] Base de datos creada
- [ ] n8n workflow importado y activo
- [ ] Google Drive conectado
- [ ] Frontend buildado/deployado
- [ ] Webhook testeado y funcionando
- [ ] Email enviándose correctamente
- [ ] PDF generándose y guardándose
- [ ] Listo para producción

**¡Felicidades! Tu suite de consentimientos médicos está lista. 🎉**
