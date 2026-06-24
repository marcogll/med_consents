// SUITE DE CONSENTIMIENTOS MÉDICOS - EJEMPLOS PRÁCTICOS
// ===============================================

// ============================================
// EJEMPLO 1: Configuración de página web estática
// ============================================

/* index.html - Página principal con lista de procedimientos */

<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Consentimientos Dentales</title>
  <link rel="stylesheet" href="ConsentForm.css">
</head>
<body>
  <nav class="navbar">
    <div class="container">
      <h1>Tu Clínica Dental</h1>
      <p>Sistema de Consentimientos Digitales</p>
    </div>
  </nav>

  <main class="container">
    <section class="hero">
      <h2>¿Qué procedimiento te interesa?</h2>
      <p>Selecciona el consentimiento que necesitas completar</p>
    </section>

    <section class="procedures-grid">
      <article class="procedure-card" data-form-id="intake_general">
        <div class="icon">📋</div>
        <h3>Historial Médico General</h3>
        <p>Completa tu información médica de una sola vez</p>
        <button onclick="loadForm('intake_general')" class="btn-primary">
          Comenzar
        </button>
      </article>

      <article class="procedure-card" data-form-id="consent_cleaning">
        <div class="icon">✨</div>
        <h3>Limpieza Dental</h3>
        <p>Consentimiento para limpieza y profilaxis</p>
        <button onclick="loadForm('consent_cleaning')" class="btn-primary">
          Comenzar
        </button>
      </article>

      <article class="procedure-card" data-form-id="consent_filling">
        <div class="icon">🦷</div>
        <h3>Empaste Dental</h3>
        <p>Consentimiento para restauración y empaste</p>
        <button onclick="loadForm('consent_filling')" class="btn-primary">
          Comenzar
        </button>
      </article>

      <article class="procedure-card" data-form-id="consent_extraction">
        <div class="icon">⚕️</div>
        <h3>Extracción Dental</h3>
        <p>Consentimiento para extracción de pieza dental</p>
        <button onclick="loadForm('consent_extraction')" class="btn-primary">
          Comenzar
        </button>
      </article>

      <article class="procedure-card" data-form-id="consent_whitening">
        <div class="icon">⭐</div>
        <h3>Blanqueamiento Dental</h3>
        <p>Consentimiento para blanqueamiento</p>
        <button onclick="loadForm('consent_whitening')" class="btn-primary">
          Comenzar
        </button>
      </article>

      <article class="procedure-card" data-form-id="consent_implant">
        <div class="icon">💎</div>
        <h3>Implante Dental</h3>
        <p>Consentimiento informado para implante</p>
        <button onclick="loadForm('consent_implant')" class="btn-primary">
          Comenzar
        </button>
      </article>
    </section>
  </main>

  <div id="form-container"></div>

  <script src="form-loader.js"></script>
</body>
</html>

// ============================================
// EJEMPLO 2: Loader de formularios dinámico
// ============================================

// form-loader.js

const FORMS_CONFIG = {
  intake_general: {
    form_id: "intake_general",
    name: "Intake General & Medical History",
    type: "initial",
    description: "Completa tu historial médico",
    icon: "📋"
  },
  consent_cleaning: {
    form_id: "consent_cleaning",
    name: "Consentimiento Informado - Limpieza Dental",
    type: "procedure",
    description: "Autorización para limpieza dental"
  },
  // ... más configuraciones
};

const WEBHOOK_URL = process.env.REACT_APP_WEBHOOK_URL || 
  'https://n8n.tudominio.com/webhook/medical-consent';

async function loadForm(formId) {
  const config = FORMS_CONFIG[formId];
  
  if (!config) {
    console.error(`Form ${formId} not found`);
    return;
  }

  try {
    // Cargar configuración del formulario desde servidor
    const response = await fetch(`/api/forms/${formId}`);
    const formConfig = await response.json();

    // Crear instancia del componente
    const container = document.getElementById('form-container');
    container.innerHTML = '';

    // Si es React
    const root = ReactDOM.createRoot(container);
    root.render(
      <ConsentForm 
        formConfig={formConfig}
        webhookUrl={WEBHOOK_URL}
        clinicData={{
          clinic_id: 'clinic-001',
          clinic_name: 'Tu Clínica Dental'
        }}
      />
    );

    // Scroll al formulario
    container.scrollIntoView({ behavior: 'smooth' });
  } catch (error) {
    console.error('Error loading form:', error);
    alert('Error al cargar el formulario');
  }
}

// ============================================
// EJEMPLO 3: API Node.js/Express para servir formularios
// ============================================

// server.js - Backend Express

const express = require('express');
const cors = require('cors');
const { Pool } = require('pg');
const FORMS = require('./forms.json');

const app = express();
app.use(cors());
app.use(express.json());

const pool = new Pool({
  connectionString: process.env.DATABASE_URL
});

// GET: Obtener configuración de formulario
app.get('/api/forms/:formId', (req, res) => {
  const { formId } = req.params;
  const form = FORMS[formId];

  if (!form) {
    return res.status(404).json({ error: 'Form not found' });
  }

  res.json(form);
});

// GET: Obtener datos del paciente (si existe sesión)
app.get('/api/patient/:patientEmail', async (req, res) => {
  try {
    const { patientEmail } = req.params;
    
    const result = await pool.query(
      'SELECT id, first_name, last_name, email, phone, date_of_birth, allergies, medical_conditions FROM patients WHERE email = $1 AND deleted_at IS NULL',
      [patientEmail]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ found: false });
    }

    res.json({ found: true, patient: result.rows[0] });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Database error' });
  }
});

// POST: Webhook para recibir consentimientos (desde n8n)
// Este sería procesado por n8n, pero aquí incluimos para referencia
app.post('/api/consents/webhook', async (req, res) => {
  try {
    const payload = req.body;
    
    // Validar payload
    if (!payload.patient || !payload.consent) {
      return res.status(400).json({ error: 'Invalid payload' });
    }

    // Almacenar en DB (también hecho por n8n)
    const { patient, consent, responses } = payload;

    // Crear o actualizar paciente
    const patientResult = await pool.query(
      `INSERT INTO patients 
        (first_name, last_name, email, phone, date_of_birth, 
         identification_type, identification_number, clinic_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       ON CONFLICT (email) DO UPDATE SET updated_at = CURRENT_TIMESTAMP
       RETURNING id`,
      [
        patient.name.split(' ')[0],
        patient.name.split(' ').slice(1).join(' '),
        patient.email,
        patient.phone,
        patient.date_of_birth,
        patient.identification.type,
        patient.identification.number,
        process.env.CLINIC_ID
      ]
    );

    const patientId = patientResult.rows[0].id;

    // Crear consentimiento
    const consentResult = await pool.query(
      `INSERT INTO consents 
        (patient_id, clinic_id, form_id, form_name, form_type, 
         responses, consent_given, submitted_at, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING id`,
      [
        patientId,
        process.env.CLINIC_ID,
        consent.form_id,
        consent.form_name,
        consent.form_type,
        JSON.stringify(responses),
        consent.consent_given,
        new Date(),
        'submitted'
      ]
    );

    const consentId = consentResult.rows[0].id;

    res.json({
      success: true,
      consent_id: consentId,
      patient_id: patientId,
      message: 'Consent received and queued for processing'
    });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Server error' });
  }
});

app.listen(3000, () => console.log('Server running on port 3000'));

// ============================================
// EJEMPLO 4: n8n - Nodo Code para procesamiento
// ============================================

/* Code Node: "Procesar y validar consentimiento" */

const payload = $input.first().json;

// Validaciones
const errors = [];

if (!payload.patient?.name || !payload.patient?.email) {
  errors.push('Patient name and email are required');
}

if (!payload.consent?.form_id) {
  errors.push('Form ID is required');
}

if (payload.responses === undefined) {
  errors.push('Responses are required');
}

if (errors.length > 0) {
  throw new Error(`Validation errors: ${errors.join(', ')}`);
}

// Evaluar riesgo médico
let riskLevel = 'low';
let riskFactors = [];
const medicalHistory = payload.medical_history_summary || {};

// High-risk conditions
const highRiskConditions = ['Diabetes Tipo 2', 'Enfermedad cardíaca', 'VIH/SIDA', 'Hemofilia'];
if (medicalHistory.conditions?.some(c => highRiskConditions.includes(c))) {
  riskLevel = 'high';
  riskFactors.push('high_risk_condition');
}

// Critical allergies
const criticalAllergies = ['Penicilina', 'Cephalosporinas', 'Latex'];
if (medicalHistory.allergies?.some(a => criticalAllergies.includes(a))) {
  riskLevel = 'critical';
  riskFactors.push('critical_allergy');
}

// Pregnancy considerations
if (medicalHistory.pregnancy && medicalHistory.pregnancy_weeks <= 12) {
  riskLevel = 'high';
  riskFactors.push('first_trimester_pregnancy');
}

// Smoking impact on implants
if (payload.consent.form_id === 'consent_implant' && medicalHistory.smoker === 'Diariamente') {
  riskLevel = 'high';
  riskFactors.push('smoking_implant_risk');
}

return {
  ...payload,
  validation: {
    valid: true,
    errors: [],
    timestamp: new Date().toISOString()
  },
  risk_assessment: {
    level: riskLevel,
    factors: riskFactors,
    requires_approval: riskLevel !== 'low',
    requires_medical_clearance: riskLevel === 'critical'
  }
};

// ============================================
// EJEMPLO 5: Script de importación de consentimientos previos
// ============================================

/* import-legacy-consents.js - Migrar datos antiguos */

const fs = require('fs');
const { Pool } = require('pg');
const Papa = require('papaparse');

const pool = new Pool({ connectionString: process.env.DATABASE_URL });

async function importLegacyConsents(csvFile) {
  try {
    const fileContent = fs.readFileSync(csvFile, 'utf8');
    
    Papa.parse(fileContent, {
      header: true,
      skipEmptyLines: true,
      complete: async (results) => {
        let successCount = 0;
        let errorCount = 0;

        for (const row of results.data) {
          try {
            // Crear paciente
            const patientResult = await pool.query(
              `INSERT INTO patients 
                (first_name, last_name, email, phone, date_of_birth, 
                 identification_type, identification_number, clinic_id)
               VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
               ON CONFLICT (email) DO UPDATE SET updated_at = CURRENT_TIMESTAMP
               RETURNING id`,
              [
                row.nombre.split(' ')[0],
                row.nombre.split(' ').slice(1).join(' '),
                row.email,
                row.telefono,
                new Date(row.fecha_nacimiento),
                row.tipo_id || 'INE',
                row.numero_id,
                process.env.CLINIC_ID
              ]
            );

            const patientId = patientResult.rows[0].id;

            // Crear consentimiento
            await pool.query(
              `INSERT INTO consents 
                (patient_id, clinic_id, form_id, form_name, form_type, 
                 responses, consent_given, submitted_at, status, signed_at)
               VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
              [
                patientId,
                process.env.CLINIC_ID,
                row.tipo_consentimiento,
                row.nombre_consentimiento,
                'procedure',
                JSON.stringify({ imported: true, legacy_data: row }),
                row.consentimiento_otorgado === 'Sí',
                new Date(row.fecha_submission),
                'signed',
                new Date(row.fecha_firma)
              ]
            );

            successCount++;
          } catch (error) {
            console.error(`Error importing row: ${row.email}`, error.message);
            errorCount++;
          }
        }

        console.log(`Import complete: ${successCount} success, ${errorCount} errors`);
        process.exit(errorCount > 0 ? 1 : 0);
      }
    });
  } catch (error) {
    console.error('Error:', error);
    process.exit(1);
  }
}

importLegacyConsents(process.argv[2]);

// ============================================
// EJEMPLO 6: Reportería - Query para Dashboard
// ============================================

/* analytics-queries.sql */

-- Consentimientos por mes
SELECT 
  DATE_TRUNC('month', submitted_at) as mes,
  COUNT(*) as total,
  COUNT(CASE WHEN consent_given = TRUE THEN 1 END) as aceptados,
  COUNT(CASE WHEN consent_given = FALSE THEN 1 END) as rechazados,
  ROUND(COUNT(CASE WHEN consent_given = TRUE THEN 1 END)::NUMERIC / COUNT(*) * 100, 2) as tasa_aceptacion
FROM consents
WHERE clinic_id = 'clinic-001'
GROUP BY DATE_TRUNC('month', submitted_at)
ORDER BY mes DESC;

-- Consentimientos por procedimiento
SELECT 
  form_id,
  form_name,
  COUNT(*) as total,
  COUNT(CASE WHEN consent_given = TRUE THEN 1 END) as aceptados,
  COUNT(CASE WHEN risk_assessment->>'level' IN ('high', 'critical') THEN 1 END) as alto_riesgo
FROM consents
WHERE clinic_id = 'clinic-001'
GROUP BY form_id, form_name
ORDER BY total DESC;

-- Pacientes de riesgo que requieren seguimiento
SELECT 
  p.id,
  p.first_name,
  p.last_name,
  p.email,
  p.allergies,
  p.medical_conditions,
  COUNT(c.id) as total_consents,
  MAX(c.submitted_at) as ultimo_consentimiento
FROM patients p
JOIN consents c ON p.id = c.patient_id
WHERE p.clinic_id = 'clinic-001'
  AND (
    p.allergies @> '[{"name":"Latex"}]'::jsonb
    OR p.allergies @> '[{"name":"Penicilina"}]'::jsonb
    OR p.medical_conditions @> '[{"name":"Diabetes Tipo 2"}]'::jsonb
  )
GROUP BY p.id, p.first_name, p.last_name, p.email, p.allergies, p.medical_conditions
ORDER BY ultimo_consentimiento DESC;

-- ============================================
// EJEMPLO 7: Configuración ambiente para n8n
// ============================================

/* .env.n8n */

# Database
DB_HOST=postgres
DB_PORT=5432
DB_NAME=medical_consents
DB_USER=postgres
DB_PASSWORD=secure_password
DATABASE_URL=postgresql://postgres:secure_password@postgres:5432/medical_consents

# n8n
N8N_NODES_INCLUDE=["n8n-nodes-base.httpRequest", "n8n-nodes-base.code", "n8n-nodes-base.postgres", "n8n-nodes-base.gotenberg", "n8n-nodes-base.googleDrive", "n8n-nodes-base.gmail", "n8n-nodes-base.telegram"]

# Webhooks
WEBHOOK_URL=https://n8n.tudominio.com/webhook/medical-consent
WEBHOOK_PROTOCOL=https

# Google Cloud
GOOGLE_DRIVE_FOLDER_ID=1xyz...
GOOGLE_SERVICE_ACCOUNT_EMAIL=service-account@project.iam.gserviceaccount.com
GOOGLE_APPLICATION_CREDENTIALS=/etc/n8n/google-credentials.json

# Gotenberg
GOTENBERG_URL=http://gotenberg:3000

# Telegram
TELEGRAM_BOT_TOKEN=123456789:ABCdefGHIjklMNOpqrSTUvwxyz
TELEGRAM_DENTIST_CHAT_ID=-1002345678901

# SMTP
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=consents@tudominio.com
SMTP_PASSWORD=app_password
SMTP_FROM_NAME="Tu Clínica Dental"

# Clinic
CLINIC_ID=clinic-001
CLINIC_NAME=Tu Clínica Dental
CLINIC_EMAIL=info@tudominio.com
