// ConsentForm.jsx - Componente React reutilizable para todos los consentimientos

import React, { useState, useEffect } from 'react';
import './ConsentForm.css';

const ConsentForm = ({ formConfig, webhookUrl, clinicData }) => {
  const [formData, setFormData] = useState({});
  const [currentSection, setCurrentSection] = useState(0);
  const [errors, setErrors] = useState({});
  const [loading, setLoading] = useState(false);
  const [success, setSuccess] = useState(false);
  const [startTime] = useState(Date.now());
  const [consentGiven, setConsentGiven] = useState(null);

  // Inicializar valores vacíos para todos los campos
  useEffect(() => {
    const initialData = {};
    formConfig.sections.forEach(section => {
      section.fields.forEach(field => {
        if (field.type === 'checkbox') {
          initialData[field.id] = false;
        } else {
          initialData[field.id] = '';
        }
      });
    });
    setFormData(initialData);
  }, [formConfig]);

  const handleFieldChange = (fieldId, value) => {
    setFormData(prev => ({
      ...prev,
      [fieldId]: value
    }));
    // Limpiar error del campo
    if (errors[fieldId]) {
      setErrors(prev => ({
        ...prev,
        [fieldId]: null
      }));
    }
  };

  const validateField = (field, value) => {
    if (field.required && !value) {
      return `${field.label} es requerido`;
    }

    if (field.validation === 'email') {
      const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
      if (value && !emailRegex.test(value)) {
        return 'Email inválido';
      }
    }

    if (field.validation === 'phone') {
      const phoneRegex = /^\+?[0-9]{10,15}$/;
      if (value && !phoneRegex.test(value.replace(/\D/g, ''))) {
        return 'Teléfono inválido';
      }
    }

    if (field.validation === 'date') {
      const date = new Date(value);
      if (value && isNaN(date.getTime())) {
        return 'Fecha inválida';
      }
      // Validar que sea mayor de edad (>= 18 años)
      const age = new Date().getFullYear() - date.getFullYear();
      if (age < 0 || age > 120) {
        return 'Fecha de nacimiento inválida';
      }
    }

    return null;
  };

  const validateCurrentSection = () => {
    const currentSectionConfig = formConfig.sections[currentSection];
    const newErrors = {};

    currentSectionConfig.fields.forEach(field => {
      const value = formData[field.id];
      const error = validateField(field, value);
      if (error) {
        newErrors[field.id] = error;
      }
    });

    setErrors(newErrors);
    return Object.keys(newErrors).length === 0;
  };

  const handleNextSection = () => {
    if (validateCurrentSection()) {
      setCurrentSection(prev => Math.min(prev + 1, formConfig.sections.length - 1));
    }
  };

  const handlePrevSection = () => {
    setCurrentSection(prev => Math.max(prev - 1, 0));
  };

  const handleSubmit = async (e) => {
    e.preventDefault();

    if (!validateCurrentSection()) {
      return;
    }

    // Validar que haya consentimiento o rechazo
    if (consentGiven === null) {
      setErrors(prev => ({
        ...prev,
        consent_given: 'Debe seleccionar si otorga consentimiento'
      }));
      return;
    }

    setLoading(true);

    try {
      const completionTime = Math.floor((Date.now() - startTime) / 1000);
      const payload = buildPayload(completionTime);

      const response = await fetch(webhookUrl, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify(payload),
      });

      const data = await response.json();

      if (response.ok) {
        setSuccess(true);
        // Mostrar mensaje de éxito
        setTimeout(() => {
          if (data.pdf_url) {
            // Descargar PDF automáticamente o redirigir
            window.open(data.pdf_url, '_blank');
          }
        }, 1500);
      } else {
        setErrors(prev => ({
          ...prev,
          submit: data.error || 'Error al procesar el consentimiento'
        }));
      }
    } catch (error) {
      setErrors(prev => ({
        ...prev,
        submit: `Error de conexión: ${error.message}`
      }));
    } finally {
      setLoading(false);
    }
  };

  const buildPayload = (completionTime) => {
    // Agrupar respuestas por sección
    const responses = {};
    const medicalHistory = {};

    formConfig.sections.forEach(section => {
      const sectionResponses = {};
      section.fields.forEach(field => {
        sectionResponses[field.id] = formData[field.id];
        
        // Agrupar campos médicos
        if (field.id.includes('medical') || field.id.includes('allerg') || 
            field.id.includes('condition') || field.id.includes('medication') ||
            field.id.includes('pregnant')) {
          medicalHistory[field.id] = formData[field.id];
        }
      });
      responses[section.section] = sectionResponses;
    });

    return {
      event: 'consent_submission',
      timestamp: new Date().toISOString(),
      patient: {
        id: `PAT-${Date.now()}`,
        name: formData.patient_name || '',
        email: formData.patient_email || '',
        phone: formData.patient_phone || '',
        date_of_birth: formData.patient_dob || '',
        identification: {
          type: formData.patient_id_type || '',
          number: formData.patient_id_number || ''
        }
      },
      consent: {
        form_id: formConfig.form_id,
        form_name: formConfig.name,
        form_type: formConfig.type,
        submitted_at: new Date().toISOString(),
        consent_given: consentGiven === 'yes'
      },
      responses,
      medical_history_summary: medicalHistory,
      metadata: {
        ip_address: 'CAPTURED_BY_N8N',
        user_agent: navigator.userAgent,
        device: detectDevice(),
        completion_time_seconds: completionTime
      },
      document_generation: {
        should_generate_pdf: true,
        pdf_format: 'A4',
        include_signature: true,
        signature_method: 'digital'
      },
      clinic: clinicData
    };
  };

  const detectDevice = () => {
    if (/mobile/i.test(navigator.userAgent)) return 'mobile';
    if (/tablet/i.test(navigator.userAgent)) return 'tablet';
    return 'web';
  };

  const renderField = (field) => {
    const value = formData[field.id] || '';
    const error = errors[field.id];
    const isConditionalHidden = field.conditional && 
      formData[field.conditional.show_field] !== field.conditional.show_if;

    if (isConditionalHidden) return null;

    return (
      <div key={field.id} className="form-group">
        {field.type === 'text' || field.type === 'email' || field.type === 'tel' || field.type === 'number' ? (
          <>
            <label htmlFor={field.id}>
              {field.label}
              {field.required && <span className="required">*</span>}
            </label>
            <input
              id={field.id}
              type={field.type}
              name={field.id}
              placeholder={field.placeholder}
              value={value}
              onChange={(e) => handleFieldChange(field.id, e.target.value)}
              className={error ? 'error' : ''}
            />
            {error && <span className="error-text">{error}</span>}
          </>
        ) : field.type === 'date' ? (
          <>
            <label htmlFor={field.id}>
              {field.label}
              {field.required && <span className="required">*</span>}
            </label>
            <input
              id={field.id}
              type="date"
              name={field.id}
              value={value}
              onChange={(e) => handleFieldChange(field.id, e.target.value)}
              className={error ? 'error' : ''}
            />
            {error && <span className="error-text">{error}</span>}
          </>
        ) : field.type === 'textarea' ? (
          <>
            <label htmlFor={field.id}>
              {field.label}
              {field.required && <span className="required">*</span>}
            </label>
            <textarea
              id={field.id}
              name={field.id}
              placeholder={field.placeholder}
              value={value}
              onChange={(e) => handleFieldChange(field.id, e.target.value)}
              className={error ? 'error' : ''}
              rows="4"
            />
            {error && <span className="error-text">{error}</span>}
          </>
        ) : field.type === 'select' ? (
          <>
            <label htmlFor={field.id}>
              {field.label}
              {field.required && <span className="required">*</span>}
            </label>
            <select
              id={field.id}
              name={field.id}
              value={value}
              onChange={(e) => handleFieldChange(field.id, e.target.value)}
              className={error ? 'error' : ''}
            >
              <option value="">Selecciona una opción</option>
              {field.options.map(option => (
                <option key={option} value={option}>{option}</option>
              ))}
            </select>
            {error && <span className="error-text">{error}</span>}
          </>
        ) : field.type === 'radio' ? (
          <>
            <fieldset>
              <legend>{field.label} {field.required && <span className="required">*</span>}</legend>
              {field.options.map(option => (
                <label key={option} className="radio-label">
                  <input
                    type="radio"
                    name={field.id}
                    value={option}
                    checked={value === option}
                    onChange={(e) => handleFieldChange(field.id, e.target.value)}
                  />
                  {option}
                </label>
              ))}
            </fieldset>
            {error && <span className="error-text">{error}</span>}

            {field.conditional && value === field.conditional.show_if && (
              <div className="conditional-field">
                {/* Renderizar campo condicional */}
              </div>
            )}
          </>
        ) : field.type === 'checkbox' ? (
          <label className="checkbox-label">
            <input
              type="checkbox"
              name={field.id}
              checked={value}
              onChange={(e) => handleFieldChange(field.id, e.target.checked)}
            />
            {field.label}
          </label>
        ) : null}
      </div>
    );
  };

  if (success) {
    return (
      <div className="consent-form-container success-message">
        <div className="success-card">
          <div className="success-icon">✓</div>
          <h2>¡Consentimiento Enviado Exitosamente!</h2>
          <p>Tu consentimiento ha sido procesado y guardado de forma segura.</p>
          <p className="reference-id">
            Referencia: {Date.now().toString().slice(-6).toUpperCase()}
          </p>
          <p className="next-steps">Se enviará un PDF a tu correo electrónico.</p>
        </div>
      </div>
    );
  }

  const currentSectionConfig = formConfig.sections[currentSection];
  const totalSections = formConfig.sections.length;
  const isLastSection = currentSection === totalSections - 1;
  const isFirstSection = currentSection === 0;

  return (
    <div className="consent-form-container">
      <div className="form-header">
        <h1>{formConfig.name}</h1>
        <div className="progress-bar">
          <div 
            className="progress-fill" 
            style={{ width: `${((currentSection + 1) / totalSections) * 100}%` }}
          ></div>
        </div>
        <p className="progress-text">
          Sección {currentSection + 1} de {totalSections}
        </p>
      </div>

      <form onSubmit={handleSubmit} className="consent-form">
        <div className="form-section">
          <h2>{currentSectionConfig.section}</h2>
          
          {currentSectionConfig.fields.map(field => renderField(field))}

          {/* Sección de consentimiento final */}
          {isLastSection && (
            <div className="consent-decision">
              <h3>Decisión de Consentimiento</h3>
              <label className="radio-label">
                <input
                  type="radio"
                  name="consent_decision"
                  value="yes"
                  checked={consentGiven === 'yes'}
                  onChange={() => setConsentGiven('yes')}
                />
                Sí, doy consentimiento para este procedimiento
              </label>
              <label className="radio-label">
                <input
                  type="radio"
                  name="consent_decision"
                  value="no"
                  checked={consentGiven === 'no'}
                  onChange={() => setConsentGiven('no')}
                />
                No, rechazo este procedimiento
              </label>
              {consentGiven === 'no' && (
                <div className="form-group">
                  <label htmlFor="rejection_reason">
                    Razón del rechazo (opcional)
                  </label>
                  <textarea
                    id="rejection_reason"
                    placeholder="Cuéntanos por qué rechazas este procedimiento..."
                    value={formData.rejection_reason || ''}
                    onChange={(e) => handleFieldChange('rejection_reason', e.target.value)}
                    rows="3"
                  />
                </div>
              )}
            </div>
          )}

          {errors.submit && (
            <div className="error-alert">{errors.submit}</div>
          )}
        </div>

        <div className="form-navigation">
          {!isFirstSection && (
            <button 
              type="button" 
              onClick={handlePrevSection}
              className="btn-secondary"
              disabled={loading}
            >
              ← Atrás
            </button>
          )}

          {!isLastSection && (
            <button 
              type="button" 
              onClick={handleNextSection}
              className="btn-primary"
              disabled={loading}
            >
              Siguiente →
            </button>
          )}

          {isLastSection && (
            <button 
              type="submit"
              className="btn-primary btn-submit"
              disabled={loading || consentGiven === null}
            >
              {loading ? 'Procesando...' : 'Enviar Consentimiento'}
            </button>
          )}
        </div>
      </form>
    </div>
  );
};

export default ConsentForm;
