# frozen_string_literal: true

module Itil
  class Sharer < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'itil_sharers'
    self.primary_key = :id

    # Module type constants (future-proofing for other modules)
    MODULE_TYPES = {
      # ticket: 1,
      # service_request: 2,
      # problem: 3,
      # change: 4,
      # release: 5,
      post_incident_report: 6
    }.freeze

    # Associations
    belongs_to_account
    belongs_to :user

    # Validations
    validates :user_id, presence: true
    validates :module_id, presence: true
    validates :module_type, presence: true
    validates :user_id, uniqueness: { scope: [:account_id, :module_type, :module_id] }
    scope :by_user, ->(user_id) { where(user_id: user_id) }
  end
end
