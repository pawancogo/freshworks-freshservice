# frozen_string_literal: false
class SignatureUsage < ApplicationRecord
  include ::UtilityConcerns::CentralService
  self.table_name = 'signature_usage'
  self.primary_key = :id

  enum status: {
    pending: 1,
    signed: 2,
    declined: 3,
    cancelled: 4,
    expired: 5
  }

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :requested_document, class_name: 'Catalog::RequestedDocument', primary_key: :signature_request_id, foreign_key: :sign_request_id, inverse_of: :signature_usage
  central_publishable central_target: :signature_usage, blueprint: Signature::UsageBlueprint, on: %i[create update destroy]
end
