# frozen_string_literal: false
class SignatureRequest < ApplicationRecord
  self.table_name = 'signature_requests'
  self.primary_key = :id

  enum state: {
    awaiting_signature: 1,
    signed: 2,
    declined: 3,
    cancelled: 4,
    expired: 5
  }
  alias_attribute :signer_email_address, :email_id
  alias_attribute :status_code, :state
  alias_attribute :signer_name, :name

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :requested_item, class_name: 'Catalog::RequestedItem'
  belongs_to :requested_document, class_name: 'Catalog::RequestedDocument', primary_key: :signature_request_id, foreign_key: :sign_request_id, inverse_of: :signature_requests

  scope :active, -> { where(deleted: false) }
end
