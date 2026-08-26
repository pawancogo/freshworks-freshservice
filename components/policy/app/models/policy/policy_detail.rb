# frozen_string_literal: true

module Policy
  class PolicyDetail < ApplicationRecord
    self.table_name = :policy_details
    self.primary_key = :id

    belongs_to_account
    belongs_to :policy, class_name: 'Policy::Policy'

    validates :policy_id, presence: true, on: :update
    validates :policy_id, uniqueness: { scope: :account_id }, allow_nil: true

    def condition_data
      return {} if self[:condition_data].blank?
      data = self[:condition_data].is_a?(String) ? JSON.parse(self[:condition_data]) : self[:condition_data]
      data.with_indifferent_access
    end

    def condition_data=(value)
      self[:condition_data] = value.is_a?(String) ? value : value.to_json
    end

    def action_data
      return {} if self[:action_data].blank?
      data = self[:action_data].is_a?(String) ? JSON.parse(self[:action_data]) : self[:action_data]
      data.with_indifferent_access
    end

    def action_data=(value)
      self[:action_data] = value.is_a?(String) ? value : value.to_json
    end
  end
end
