# frozen_string_literal: true
class FreddyConfigsValidation < ApiValidation
  attr_accessor :va_summarize, :multi_lingual_support, :sa_generator, :freddy_insights, :response_suggester,
  :ticket_summary, :similar_incident_suggester, :ticket_field_suggester, :ticket_resolution_notes, :writing_assistant, :email_bot, :test_case_generator,
  :freddy_post_incident_report, :initiating_change_suggester, :survey_assist, :virtual_agent_portal, :kbase_insights, :agent_skills, :geo_limitation_consent, :skillset

  validates :va_summarize, data_type:{ rules: 'Boolean' }
  validates :virtual_agent_portal, data_type:{ rules: 'Boolean' }
  validates :multi_lingual_support, data_type:{ rules: 'Boolean' }
  validates :sa_generator, data_type:{ rules: 'Boolean' }
  validates :freddy_insights, data_type:{ rules: 'Boolean'}
  validates :ticket_summary, data_type:{ rules: 'Boolean' }
  validates :response_suggester, data_type:{ rules: 'Boolean'}
  validates :test_case_generator, data_type:{ rules: 'Boolean'}
  validates :similar_incident_suggester, data_type:{ rules: 'Boolean'}
  validates :ticket_field_suggester, data_type:{ rules: 'Boolean'}
  validates :writing_assistant, data_type:{ rules: 'Boolean' }
  validates :ticket_resolution_notes, data_type:{ rules: 'Boolean' }
  validates :email_bot, data_type:{ rules: 'Boolean' }
  validate :validate_ticket_field_suggester
  validate :validate_similar_incident_suggester
  validates :freddy_post_incident_report, :survey_assist, data_type:{ rules: 'Boolean' }
  validates :initiating_change_suggester, data_type:{ rules: 'Boolean' }
  validates :kbase_insights, data_type:{ rules: 'Boolean' }
  validates :agent_skills, data_type:{ rules: 'Boolean' }
  validates :skillset, data_type: { rules: 'Boolean' }
  validate :validate_skillset_feature
  validates :geo_limitation_consent, data_type:{ rules: 'Boolean' }

  private

  def validate_skillset_feature
    return if skillset.nil?
    return if Account.current.freddy_skillsets_enabled?

    errors.add(:skillset, message: 'feature_not_available')
  end

  def validate_ticket_field_suggester
    return if !ticket_field_suggester || Account.current.features_included?(:ml_tfs)
    errors.add(:ticket_field_suggester, message: I18n.t('flash.agents.restricted_error_msg'))
  end

  def validate_similar_incident_suggester
    return if !similar_incident_suggester || Account.current.features_included?(:predictive_intelligence)
    errors.add(:similar_incident_suggester, message: I18n.t('flash.agents.restricted_error_msg'))
  end
end
