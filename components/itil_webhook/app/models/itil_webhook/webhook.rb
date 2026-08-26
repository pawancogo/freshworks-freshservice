# frozen_string_literal: true
module ItilWebhook
  class Webhook < ApplicationRecord
    include ItilWebhook::Constants

    self.table_name = 'webhooks'
    self.primary_key = :id

    enum payload_type: PAYLOAD_TYPES

    enum payload_subtype: PAYLOAD_SUBTYPES

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :webhooks
    belongs_to :user, class_name: '::User', foreign_key: :created_by, inverse_of: false

    scope :visible, -> { where(deleted: false) }

    def webhook_unique_key
      "#{account_id}###{workspace_id}###{webhook_id}###{id}"
    end
    def soft_delete
      self.deleted = true
      save
    end
  end
end
