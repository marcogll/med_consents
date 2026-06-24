# Suite de Consentimientos Médicos - Integración & Flujo

## Estructura Frontend

### Stack recomendado
```
- HTML5 + JavaScript vanilla (o React si prefieres)
- Form states manejados en JS
- Conditional rendering basado en respuestas
- Posteo directo a webhook n8n
```

### Template HTML base para formulario
```html
<form id="consent-form" data-form-id="consent_cleaning">
  <!-- SECCIÓN 1: Validación de identidad -->
  <fieldset id="patient-info-section">
    <legend>Información del Paciente</legend>
    
    <label>
      Nombre Completo*
      <input type="text" name="patient_name" required />
    </label>
    
    <label>
      Correo*
      <input type="email" name="patient_email" required />
    </label>
    
    <label>
      Teléfono*
      <input type="tel" name="patient_phone" required />
    </label>
    
    <label>
      Fecha de Nacimiento*
      <input type="date" name="patient_dob" required />
    </label>
  </fieldset>

  <!-- SECCIÓN 2: Historial Médico (condicional para intake) -->
  <fieldset id="medical-history-section" style="display:none;">
    <legend>Historial Médico</legend>
    
    <label>
      ¿Tiene alergias?*
      <select name="has_allergies" onchange="toggleField(this)">
        <option value="">Selecciona...</option>
        <option value="Si">Sí</option>
        <option value="No">No</option>
      </select>
    </label>
    
    <label id="allergies-details-label" style="display:none;">
      Especifique alergias
      <textarea name="allergies_details" placeholder="Ej: Penicilina, Ibuprofeno..."></textarea>
    </label>
    
    <!-- Similar para conditions, medications, pregnancy -->
  </fieldset>

  <!-- SECCIÓN 3: Información del Procedimiento -->
  <fieldset id="procedure-info-section">
    <legend>Detalles del Procedimiento</legend>
    <!-- Campos según form_id -->
  </fieldset>

  <!-- SECCIÓN 4: Riesgos y Beneficios -->
  <fieldset id="risks-section">
    <legend>Reconozco y Acepto</legend>
    
    <label>
      <input type="checkbox" name="understand_procedure" required />
      Entiendo el procedimiento
    </label>
    
    <label>
      <input type="checkbox" name="risks_acknowledged" required />
      Reconozco los riesgos
    </label>
    
    <!-- Más checkboxes según procedimiento -->
  </fieldset>

  <!-- SECCIÓN 5: Consentimiento Final -->
  <fieldset id="consent-section">
    <legend>Consentimiento</legend>
    
    <label>
      <input type="radio" name="consent_given" value="Si" required />
      Doy consentimiento para este procedimiento
    </label>
    
    <label>
      <input type="radio" name="consent_given" value="No" required />
      NO doy consentimiento
    </label>
    
    <label id="rejection-label" style="display:none;">
      Razón (opcional)
      <textarea name="rejection_reason"></textarea>
    </label>
  </fieldset>

  <button type="submit">Enviar Consentimiento</button>
</form>

<script>
const WEBHOOK_URL = 'https://n8n.tudominio.com/webhook/medical-consent';
const FORM_CONFIGS = {
  'consent_cleaning': {
    requiresIntake: false,
    requiresMedicalHistory: false
  },
  'consent_extraction': {
    requiresIntake: true,
    requiresMedicalHistory: true
  },
  'consent_implant': {
    requiresIntake: true,
    requiresMedicalHistory: true,
    riskAssessment: true
  }
};

document.getElementById('consent-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  
  const formData = new FormData(e.target);
  const formId = e.target.dataset.formId;
  
  const payload = buildPayload(formData, formId);
  
  try {
    const response = await fetch(WEBHOOK_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload)
    });
    
    if (response.ok) {
      const result = await response.json();
      showSuccessMessage(`Consentimiento enviado. Referencia: ${result.reference_id}`);
      // Redirigir a página de confirmación o descargar PDF
      if (result.pdf_url) {
        window.location.href = result.pdf_url;
      }
    } else {
      showErrorMessage('Error al procesar el consentimiento');
    }
  } catch (error) {
    showErrorMessage(`Error: ${error.message}`);
  }
});

function buildPayload(formData, formId) {
  const responses = {};
  const medicalHistory = {};
  
  // Agrupar respuestas por sección
  for (const [key, value] of formData) {
    if (key.startsWith('medical_')) {
      medicalHistory[key] = value;
    } else {
      responses[key] = value;
    }
  }
  
  return {
    event: 'consent_submission',
    timestamp: new Date().toISOString(),
    patient: {
      id: `PAT-${Date.now()}`,
      name: formData.get('patient_name'),
      email: formData.get('patient_email'),
      phone: formData.get('patient_phone'),
      date_of_birth: formData.get('patient_dob'),
      identification: {
        type: formData.get('patient_id_type'),
        number: formData.get('patient_id_number')
      }
    },
    consent: {
      form_id: formId,
      form_name: document.querySelector('h1').textContent,
      submitted_at: new Date().toISOString(),
      consent_given: formData.get('consent_given') === 'Si'
    },
    responses: responses,
    medical_history_summary: medicalHistory,
    metadata: {
      ip_address: 'SERÁ_CAPTURADO_POR_N8N',
      device: detectDevice(),
      completion_time_seconds: calculateCompletionTime()
    },
    document_generation: {
      should_generate_pdf: true,
      pdf_format: 'A4',
      include_signature: true,
      signature_method: 'digital'
    }
  };
}

function detectDevice() {
  const ua = navigator.userAgent;
  if (/mobile/i.test(ua)) return 'mobile';
  if (/tablet/i.test(ua)) return 'tablet';
  return 'web';
}

function calculateCompletionTime() {
  // Implementar tracking de tiempo
  return Math.floor((Date.now() - window.formStartTime) / 1000);
}

// Toggle campos condicionales
function toggleField(selectElement) {
  const fieldName = selectElement.name;
  const value = selectElement.value;
  const relatedLabel = document.querySelector(`label[data-condition="${fieldName}:${value}"]`);
  
  if (relatedLabel) {
    relatedLabel.style.display = value === 'Si' ? 'block' : 'none';
  }
}
</script>
```

## Flujo n8n: "Medical Consent Processor"

### Workflow Completo (15-20 nodos)

```yaml
Webhook:
  Description: "Recibir consentimientos desde formulario web"
  URL: /webhook/medical-consent
  Method: POST
  Response: { success: true, reference_id: string }
  ↓
1. HTTP Request (Validación):
  - Validar estructura del payload
  - Verificar campos obligatorios
  - Extraer datos del paciente
  ↓
2. Code Node (Validación Avanzada):
  - Validar email, teléfono, fecha nacimiento
  - Calcular edad
  - Detectar flags de riesgo médico
  - Output: { valid: boolean, errors: array, riskLevel: string }
  ↓
3. IF - Validación exitosa?
  ├─ NO → Error Response Node: enviar errores al cliente
  │
  └─ SÍ → Continuar
     ↓
4. DB Query (PostgreSQL):
  - Buscar si paciente existe
  - Output: { patient_id: string, exists: boolean }
  ↓
5. IF - Paciente existe?
  ├─ NO → DB Insert Node:
  │    - Crear nuevo registro en tabla "patients"
  │    - Guardar: name, email, phone, DOB, allergies, conditions
  │    - Output: patient_id
  │
  └─ SÍ → Usar patient_id existente
     ↓
6. DB Insert (Consents Collection):
  - Guardar: form_id, form_name, responses, consent_given, 
    timestamp, patient_id, status
  - Output: consent_id
  ↓
7. Code Node (Generación de HTML):
  - Tomar las respuestas guardadas
  - Generar HTML limpio con marca del consultorio
  - Formatear para Gotenberg
  - Output: { html: string, filename: string }
  ↓
8. IF - consent_given === true?
  ├─ NO → Enviar solo email de "consentimiento rechazado"
  │    ↓
  │    Gmail:
  │      To: patient.email, dentist.email
  │      Subject: "Tu consentimiento fue rechazado"
  │      Ofrecer alternativas
  │
  └─ SÍ → Continuar con flujo de aceptación
     ↓
9. Gotenberg (o alternativo):
  - Convertir HTML → PDF
  - Usar fuentes del sistema (Arial, sans-serif)
  - Tamaño A4
  - Input: html from step 7
  - Output: PDF en base64
  ↓
10. Google Drive - Crear Carpeta (Condicional):
   - Si no existe: /Dentista/[Patient ID]/
   - Si existe: usar ID existente
   ↓
11. Google Drive - Subir PDF:
   - Nombre: consent_[form_id]_[fecha].pdf
   - Carpeta: /Dentista/[Patient ID]/Consentimientos/
   - Compartir con: paciente (view), dentista (manage)
   - Output: file_id, webViewLink
  ↓
12. Code Node (Evaluación de Riesgo Final):
  - Revisar riskLevel de step 2
  - Si HIGH/CRITICAL: añadir flag para revisión manual
  - Output: { needsReview: boolean, approvalRequired: boolean }
  ↓
13. IF - ¿Requiere aprobación manual?
  ├─ NO → Enviar directamente a paciente (step 14)
  │
  └─ SÍ → Notificar dentista para revisión (step 15)
     ↓
     Telegram:
       Chat ID: [Dentista's chat]
       Message: "⚠️ Nuevo consentimiento requiere revisión"
       - Paciente: [name]
       - Riesgo: [level]
       - Link: [PDF]
       - Botones: Aprobar / Rechazar
  ↓
14. Gmail (Al paciente):
   To: patient.email
   Subject: "Consentimiento confirmado - [Tipo Procedimiento]"
   Body: 
     - Resumen de lo consentido
     - PDF adjunto o link
     - Próximos pasos
   ↓
15. Gmail (Al dentista):
   To: dentist.email
   Subject: "Nuevo consentimiento: [Paciente] - [Procedimiento]"
   Body:
     - Datos del paciente
     - Resumen de respuestas
     - Link al PDF
     - Nivel de riesgo
   ↓
16. Update DB:
   - Actualizar status a "sent" o "signed"
   - Guardar pdf_url
   - Guardar timestamps
   ↓
17. HTTP Response:
   Output: {
     success: true,
     reference_id: consent_id,
     pdf_url: "https://...",
     message: "Consentimiento procesado exitosamente"
   }
```

## Variables de Entorno n8n

```
N8N_MEDICAL_WEBHOOK_URL=https://n8n.tudominio.com/webhook/medical-consent
DB_HOST=postgres.host
DB_PORT=5432
DB_NAME=medical_consents
DB_USER=app_user
DB_PASSWORD=xxx

GOTENBERG_URL=http://gotenberg:3000

GOOGLE_DRIVE_FOLDER_ID=xxx
GOOGLE_DRIVE_SERVICE_ACCOUNT=xxx

GMAIL_FROM_ADDRESS=consents@tudominio.com
GMAIL_FROM_NAME=Tu Clínica Dental

TELEGRAM_DENTIST_CHAT_ID=xxx
TELEGRAM_BOT_TOKEN=xxx

SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=xxx
SMTP_PASSWORD=xxx
```

## Campos Dinámicos por Procedimiento

### Limpieza (consent_cleaning)
```json
{
  "procedure_type": "Profilaxis Estándar | Limpieza Profunda | Ultrasonido",
  "duration_estimated_minutes": 45,
  "anesthesia": false,
  "recovery_time": "Inmediato"
}
```

### Extracción (consent_extraction)
```json
{
  "tooth_fdi": "46",
  "extraction_type": "simple | quirúrgica",
  "anesthesia": true,
  "stitches_required": true|false,
  "recovery_days": 7,
  "post_care_antibiotics": true|false
}
```

### Implante (consent_implant)
```json
{
  "phases": ["Evaluación ósea", "Colocación implante", "Integración (3-6 meses)", "Prótesis"],
  "total_cost_estimate": 15000,
  "success_rate": 0.98,
  "maintenance_years": "De por vida",
  "smoking_impacts": true
}
```

### Blanqueamiento (consent_whitening)
```json
{
  "method": "in_office | at_home | combined",
  "session_duration_minutes": 60,
  "sessions_required": 1,
  "shade_improvement_estimate": "Hasta 8 tonos",
  "durability_months": 6-12
}
```

## Seguridad & Compliance

### Encriptación
```
- HTTPS obligatorio para webhook
- Datos de consentimiento encriptados en DB (AES-256)
- PDFs almacenados en Google Drive (encriptado)
```

### Retención
```
- Consentimientos: Guardar mínimo 7 años (LGPD/GDPR)
- Auditoría: Registrar todos los accesos a consentimientos
- Borrado: Implementar soft-delete, nunca borrar datos de auditoría
```

### GDPR/CCPA Compliance
```
- Derecho a acceso: Endpoint GET /consent/{consent_id}
- Derecho a olvido: Anonimizar datos pero guardar que existió
- Consentimiento explícito: Campo "consent_given" es auditado
```

## Testing

### Payloads de prueba

**Test 1: Intake exitoso**
```bash
curl -X POST https://n8n.tudominio.com/webhook/medical-consent \
  -H "Content-Type: application/json" \
  -d '{
    "event": "consent_submission",
    "patient": {"name": "Test User", "email": "test@example.com"},
    "consent": {"form_id": "intake_general", "consent_given": true},
    "responses": {...}
  }'
```

**Test 2: Extracción con paciente diabético**
```bash
# Agregar en medical_history_summary:
"conditions": ["Diabetes Tipo 2"]
# Esperado: riskLevel = "high", requiresApproval = true
```

**Test 3: Rechazo de consentimiento**
```bash
# consent_given: false
# rejection_reason: "Prefiero segunda opinión"
# Esperado: No generar PDF, email de oferta, no notificar dentista
```
