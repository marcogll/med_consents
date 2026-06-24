-- Medical Consent Suite - PostgreSQL Schema
-- v1.0.0

-- ============================================
-- TABLA: patients
-- Almacena información de pacientes
-- ============================================
CREATE TABLE patients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Información personal
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(20) NOT NULL,
  date_of_birth DATE NOT NULL,
  
  -- Identificación
  identification_type VARCHAR(50) NOT NULL, -- INE, Pasaporte, Cédula, etc
  identification_number VARCHAR(50) NOT NULL UNIQUE,
  
  -- Información médica
  allergies JSONB DEFAULT '[]', -- [{ id, name, severity, notes }]
  medical_conditions JSONB DEFAULT '[]', -- [{ id, name, status, date_diagnosed }]
  current_medications JSONB DEFAULT '[]', -- [{ name, dosage, frequency, reason }]
  
  -- Estado reproductivo
  is_pregnant BOOLEAN DEFAULT FALSE,
  pregnancy_weeks INTEGER,
  pregnancy_due_date DATE,
  
  -- Datos clínicos generales
  blood_type VARCHAR(5),
  emergency_contact_name VARCHAR(100),
  emergency_contact_phone VARCHAR(20),
  insurance_provider VARCHAR(100),
  insurance_policy_number VARCHAR(50),
  
  -- Metadata
  clinic_id UUID NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  deleted_at TIMESTAMP WITH TIME ZONE,
  
  CONSTRAINT valid_age CHECK (date_of_birth <= CURRENT_DATE - INTERVAL '0 years'),
  CONSTRAINT valid_pregnancy CHECK (
    (is_pregnant = FALSE AND pregnancy_weeks IS NULL) OR
    (is_pregnant = TRUE AND pregnancy_weeks > 0 AND pregnancy_weeks <= 42)
  )
);

CREATE INDEX idx_patients_email ON patients(email);
CREATE INDEX idx_patients_identification ON patients(identification_number);
CREATE INDEX idx_patients_clinic ON patients(clinic_id);
CREATE INDEX idx_patients_deleted ON patients(deleted_at) WHERE deleted_at IS NULL;

-- ============================================
-- TABLA: consents
-- Almacena consentimientos informados
-- ============================================
CREATE TABLE consents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Referencias
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
  clinic_id UUID NOT NULL,
  form_id VARCHAR(100) NOT NULL, -- consent_cleaning, consent_extraction, etc
  form_type VARCHAR(50) NOT NULL, -- initial, procedure, procedure_complex
  
  -- Contenido del consentimiento
  form_name VARCHAR(255) NOT NULL,
  responses JSONB NOT NULL, -- Todas las respuestas del formulario
  
  -- Estado del consentimiento
  status VARCHAR(50) NOT NULL DEFAULT 'draft', 
    -- draft: No enviado
    -- submitted: Enviado pero no procesado
    -- signed: Firmado digitalmente
    -- approved: Aprobado por dentista (si requería)
    -- expired: Expirado (después de 1 año)
    -- revoked: Revocado por paciente
  
  consent_given BOOLEAN NOT NULL,
  rejection_reason TEXT,
  
  -- Riesgo médico
  risk_assessment JSONB DEFAULT '{
    "level": "low",
    "factors": [],
    "requires_approval": false,
    "requires_medical_clearance": false
  }',
  
  -- Documentos
  pdf_url TEXT,
  pdf_storage_path VARCHAR(500),
  signature_data JSONB, -- Datos de firma digital
  
  -- Timestamps
  submitted_at TIMESTAMP WITH TIME ZONE NOT NULL,
  signed_at TIMESTAMP WITH TIME ZONE,
  expires_at TIMESTAMP WITH TIME ZONE,
  approved_by_dentist_id UUID,
  approved_at TIMESTAMP WITH TIME ZONE,
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  
  CONSTRAINT valid_status CHECK (status IN ('draft', 'submitted', 'signed', 'approved', 'expired', 'revoked')),
  CONSTRAINT valid_consent_date CHECK (signed_at IS NULL OR signed_at >= submitted_at)
);

CREATE INDEX idx_consents_patient ON consents(patient_id);
CREATE INDEX idx_consents_clinic ON consents(clinic_id);
CREATE INDEX idx_consents_form ON consents(form_id);
CREATE INDEX idx_consents_status ON consents(status);
CREATE INDEX idx_consents_consent_given ON consents(consent_given);
CREATE INDEX idx_consents_submitted ON consents(submitted_at DESC);
CREATE INDEX idx_consents_risk ON consents USING GIN (risk_assessment);

-- ============================================
-- TABLA: procedures
-- Almacena información de procedimientos
-- ============================================
CREATE TABLE procedures (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Referencias
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
  consent_id UUID REFERENCES consents(id) ON DELETE SET NULL,
  clinic_id UUID NOT NULL,
  dentist_id UUID,
  
  -- Tipo de procedimiento
  procedure_type VARCHAR(50) NOT NULL, -- cleaning, extraction, filling, whitening, implant
  procedure_code VARCHAR(20),
  
  -- Detalles
  description TEXT,
  tooth_numbers JSONB, -- [{ fdi_number, name }] para dentición
  
  -- Planificación
  scheduled_date DATE,
  scheduled_time TIME,
  estimated_duration_minutes INTEGER,
  
  -- Anestesia
  requires_anesthesia BOOLEAN DEFAULT FALSE,
  anesthesia_type VARCHAR(100), -- Local, Regional, General
  anesthesia_depth VARCHAR(50), -- Superficial, Profunda
  
  -- Materiales
  materials_used JSONB, -- [{ name, brand, quantity }]
  
  -- Resultado
  status VARCHAR(50) DEFAULT 'scheduled',
    -- scheduled: Programado
    -- completed: Completado
    -- cancelled: Cancelado
    -- rescheduled: Reprogramado
  
  actual_duration_minutes INTEGER,
  completion_notes TEXT,
  complications JSONB, -- [{ type, severity, description, handled }]
  
  -- Seguimiento
  follow_up_required BOOLEAN DEFAULT FALSE,
  follow_up_date DATE,
  follow_up_notes TEXT,
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  
  CONSTRAINT valid_status CHECK (status IN ('scheduled', 'completed', 'cancelled', 'rescheduled'))
);

CREATE INDEX idx_procedures_patient ON procedures(patient_id);
CREATE INDEX idx_procedures_consent ON procedures(consent_id);
CREATE INDEX idx_procedures_scheduled ON procedures(scheduled_date);
CREATE INDEX idx_procedures_type ON procedures(procedure_type);

-- ============================================
-- TABLA: consent_audit_log
-- Auditoría de acciones sobre consentimientos
-- ============================================
CREATE TABLE consent_audit_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  consent_id UUID NOT NULL REFERENCES consents(id) ON DELETE CASCADE,
  patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
  
  action VARCHAR(100) NOT NULL, -- created, viewed, signed, approved, revoked, exported, accessed
  actor_id UUID, -- Usuario que realizó la acción
  actor_type VARCHAR(50), -- patient, dentist, admin, system
  
  ip_address INET,
  user_agent TEXT,
  device_type VARCHAR(50), -- web, mobile, tablet
  
  changes JSONB, -- Cambios realizados (para updates)
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_consent ON consent_audit_log(consent_id);
CREATE INDEX idx_audit_patient ON consent_audit_log(patient_id);
CREATE INDEX idx_audit_action ON consent_audit_log(action);
CREATE INDEX idx_audit_date ON consent_audit_log(created_at DESC);

-- ============================================
-- TABLA: clinics
-- Información de clínicas/consultorios
-- ============================================
CREATE TABLE clinics (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  name VARCHAR(255) NOT NULL,
  address TEXT,
  city VARCHAR(100),
  state VARCHAR(100),
  postal_code VARCHAR(20),
  phone VARCHAR(20),
  email VARCHAR(255),
  website VARCHAR(255),
  
  -- Configuración
  logo_url TEXT,
  primary_color VARCHAR(7), -- Hex color
  secondary_color VARCHAR(7),
  
  -- Documentos
  terms_of_service TEXT,
  privacy_policy TEXT,
  
  -- Metadata
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  
  CONSTRAINT valid_hex_color_primary CHECK (primary_color ~ '^#[0-9A-Fa-f]{6}$'),
  CONSTRAINT valid_hex_color_secondary CHECK (secondary_color ~ '^#[0-9A-Fa-f]{6}$')
);

-- ============================================
-- TABLA: dentists
-- Información de dentistas/profesionales
-- ============================================
CREATE TABLE dentists (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  
  -- Información personal
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(20),
  
  -- Profesional
  license_number VARCHAR(50) NOT NULL UNIQUE,
  specialty VARCHAR(100), -- Odontología General, Periodoncia, etc
  bio TEXT,
  photo_url TEXT,
  
  -- Clínica
  clinic_id UUID NOT NULL REFERENCES clinics(id),
  
  -- Estatus
  is_active BOOLEAN DEFAULT TRUE,
  
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_dentists_clinic ON dentists(clinic_id);
CREATE INDEX idx_dentists_email ON dentists(email);

-- ============================================
-- VISTAS ÚTILES
-- ============================================

-- Vista: Consentimientos pendientes de aprobación
CREATE VIEW pending_approvals AS
SELECT 
  c.id,
  c.form_name,
  p.email as patient_email,
  p.first_name,
  p.last_name,
  c.submitted_at,
  c.risk_assessment->>'level' as risk_level,
  c.clinic_id
FROM consents c
JOIN patients p ON c.patient_id = p.id
WHERE c.status = 'submitted' 
  AND c.consent_given = TRUE
  AND (c.risk_assessment->>'requires_approval')::BOOLEAN = TRUE
ORDER BY c.submitted_at ASC;

-- Vista: Consentimientos por vencer (1 año)
CREATE VIEW expiring_consents AS
SELECT 
  c.id,
  c.form_name,
  p.email,
  p.first_name,
  p.last_name,
  c.expires_at,
  AGE(c.expires_at, CURRENT_TIMESTAMP) as time_remaining,
  c.clinic_id
FROM consents c
JOIN patients p ON c.patient_id = p.id
WHERE c.status IN ('signed', 'approved')
  AND c.expires_at BETWEEN CURRENT_TIMESTAMP AND CURRENT_TIMESTAMP + INTERVAL '30 days'
ORDER BY c.expires_at ASC;

-- Vista: Resumen por paciente
CREATE VIEW patient_consent_summary AS
SELECT 
  p.id,
  p.email,
  p.first_name,
  p.last_name,
  COUNT(*) as total_consents,
  COUNT(CASE WHEN c.consent_given = TRUE THEN 1 END) as accepted_consents,
  COUNT(CASE WHEN c.consent_given = FALSE THEN 1 END) as rejected_consents,
  MAX(c.submitted_at) as last_consent_date,
  p.clinic_id
FROM patients p
LEFT JOIN consents c ON p.id = c.patient_id
GROUP BY p.id, p.email, p.first_name, p.last_name, p.clinic_id;

-- ============================================
-- FUNCIONES
-- ============================================

-- Función: Calcular nivel de riesgo basado en historial médico
CREATE OR REPLACE FUNCTION calculate_risk_level(p_patient_id UUID)
RETURNS jsonb AS $$
DECLARE
  v_risk_level VARCHAR(20) := 'low';
  v_risk_factors TEXT[] := ARRAY[]::TEXT[];
  v_conditions JSONB;
  v_allergies JSONB;
BEGIN
  SELECT medical_conditions, allergies 
  INTO v_conditions, v_allergies
  FROM patients 
  WHERE id = p_patient_id;
  
  -- Evaluar condiciones de alto riesgo
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(v_conditions) as item
    WHERE item->>'name' IN ('Diabetes Tipo 2', 'Enfermedad cardíaca', 'VIH/SIDA', 'Hemofilia')
  ) THEN
    v_risk_level := 'high';
    v_risk_factors := array_append(v_risk_factors, 'high_risk_condition');
  END IF;
  
  -- Evaluar alergias críticas
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(v_allergies) as item
    WHERE item->>'name' IN ('Penicilina', 'Cephalosporinas', 'Latex')
  ) THEN
    v_risk_level := 'critical';
    v_risk_factors := array_append(v_risk_factors, 'critical_allergy');
  END IF;
  
  RETURN jsonb_build_object(
    'level', v_risk_level,
    'factors', v_risk_factors,
    'requires_approval', v_risk_level IN ('high', 'critical'),
    'requires_medical_clearance', v_risk_level = 'critical'
  );
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Función: Expirar consentimientos después de 1 año
CREATE OR REPLACE FUNCTION expire_old_consents()
RETURNS TABLE(expired_count INTEGER) AS $$
DECLARE
  v_expired_count INTEGER;
BEGIN
  UPDATE consents
  SET status = 'expired'
  WHERE status IN ('signed', 'approved')
    AND expires_at IS NOT NULL
    AND expires_at < CURRENT_TIMESTAMP;
  
  GET DIAGNOSTICS v_expired_count = ROW_COUNT;
  
  RETURN QUERY SELECT v_expired_count;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- TRIGGERS
-- ============================================

-- Trigger: Actualizar updated_at en patients
CREATE OR REPLACE FUNCTION update_patient_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER patients_update_timestamp
BEFORE UPDATE ON patients
FOR EACH ROW
EXECUTE FUNCTION update_patient_timestamp();

-- Trigger: Actualizar updated_at en consents
CREATE OR REPLACE FUNCTION update_consent_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER consents_update_timestamp
BEFORE UPDATE ON consents
FOR EACH ROW
EXECUTE FUNCTION update_consent_timestamp();

-- Trigger: Log de auditoría en consents
CREATE OR REPLACE FUNCTION audit_consent_changes()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO consent_audit_log (
    consent_id,
    patient_id,
    action,
    changes
  ) VALUES (
    NEW.id,
    NEW.patient_id,
    CASE 
      WHEN TG_OP = 'INSERT' THEN 'created'
      WHEN TG_OP = 'UPDATE' THEN 'updated'
      WHEN TG_OP = 'DELETE' THEN 'deleted'
    END,
    CASE 
      WHEN TG_OP = 'UPDATE' THEN 
        jsonb_build_object(
          'old_status', OLD.status,
          'new_status', NEW.status,
          'old_consent', OLD.consent_given,
          'new_consent', NEW.consent_given
        )
      ELSE '{}'::jsonb
    END
  );
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER consent_audit_trigger
AFTER INSERT OR UPDATE ON consents
FOR EACH ROW
EXECUTE FUNCTION audit_consent_changes();

-- ============================================
-- SEED DATA (Opcional)
-- ============================================

INSERT INTO clinics (
  id, name, primary_color, secondary_color
) VALUES (
  '550e8400-e29b-41d4-a716-446655440001',
  'Clínica Dental Ejemplo',
  '#667eea',
  '#764ba2'
) ON CONFLICT DO NOTHING;
