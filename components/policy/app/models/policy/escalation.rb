# frozen_string_literal: true

module Policy
  class Escalation < ApplicationRecord
    self.table_name = :escalations
    # Composite PK (id, account_id) in schema; use id only for AR identity to avoid empty-attribute WHERE bugs.
    self.primary_key = :id

    belongs_to_account
    belongs_to :policy, class_name: 'Policy::Policy'

    def escalation_config
      return {} if self[:escalation_config].blank?
      data = self[:escalation_config].is_a?(String) ? JSON.parse(self[:escalation_config]) : self[:escalation_config]
      data.with_indifferent_access
    end

    def escalation_config=(value)
      # Store Hash so Rails/MySQL JSON column serializes once; avoid to_json to prevent double-encoding.
      self[:escalation_config] = value.is_a?(Hash) ? value : (value.present? ? JSON.parse(value.to_s) : {})
    end
  end
end
