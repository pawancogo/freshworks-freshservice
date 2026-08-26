# frozen_string_literal: true

module Ocs
  module Channel
    module DmScopePreview
      module Blueprint
        class TestTemplateBluePrint < ::Blueprinter::Base
          view :default do
            field :display_id do |params, _opts|
              params[:ticket_display_id]
            end

            field :ticket_type, default: "Incident"
            field :human_display_id do |params, _opts|
              "INC-#{params[:ticket_display_id].to_s.rjust(4, '0')}"
            end
            field :subject, default: "***Test Incident****"
            field :can_reply, default: nil
            field :ticket_link do |params, _opts|
              Rails.application.routes.url_helpers.support_ticket_url(id: params[:ticket_display_id], host: Account.current.host, protocol: 'https')
            end
            field :requester_name do |params, _opts|
              params[:performer_name]
            end

            field :shift_name do |params, _opts|
              params[:shift_name]
            end

            field :icon_url, default: nil
            field :status, default: { id: 2, name: "Open" }
            field :priority, default: { id: 5, name: "**TEST**" }
            field :due_by, default: Time.zone.now.strftime("%Y-%m-%dT%H:%M:%S%:z")
            field :private_note_privilege, default: true
            field :description, default: "THIS IS A TEST NOTIFICATION"
            field :group, default: { id: 0, name: "**Test On-call Group**" }
            field :acknowledged_by do |params, _opts|
              {
                name: params[:performer_name]
              }
            end
            field :product, default: :freshservice
            field :preview, default: :true
          end
        end
      end
    end
  end
end
