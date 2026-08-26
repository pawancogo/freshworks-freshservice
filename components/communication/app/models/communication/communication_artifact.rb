# frozen_string_literal: true

module Communication
  class CommunicationArtifact < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'communication_artifacts'
    self.primary_key = :id

    # Associations
    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: false
    belongs_to :communication, class_name: 'Communication::CommunicationMessage', inverse_of: :communication_artifacts

    # Enums
    enum artifact_type: { transcript: 1, summary: 2 }

    # Validations
    validates :communication_id, :artifact_id, :recording_start_time, :recording_end_time, presence: true
    validates :communication_id, :account_id, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0 }

    # Central publishing
    central_publishable central_target: :communication
  end
end
