# frozen_string_literal: true
module ItilWebhook
  HIDDEN_SECRET = '*' * 8
  private_constant :HIDDEN_SECRET

  class WebhookBlueprint < ApplicationBlueprint
    view :public_view do
      include_view :basic
      fields :payload_type, :payload_subtype, :subscription_url, :active, :deleted, :workspace_id

      field :secret, if: -> (obj, _item) { obj.secret.present? } do |_obj|
        HIDDEN_SECRET
      end
    end
  end
end
