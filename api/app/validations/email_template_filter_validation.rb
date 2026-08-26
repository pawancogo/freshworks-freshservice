# frozen_string_literal: true

class EmailTemplateFilterValidation < FilterValidation
  attr_accessor :agent_notification, :language, :default_lang_fallback

  validates :agent_notification, data_type: { rules: 'Boolean', force_allow_string: true }
  validates :default_lang_fallback, data_type: { rules: 'Boolean', force_allow_string: true }
  validates :language, custom_inclusion: { in: DynamicNotificationTemplate::LANGUAGE_MAP.keys.map!(&:to_s) }
end
