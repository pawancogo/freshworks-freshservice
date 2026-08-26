# frozen_string_literal: true

module Ticket
  class PostIncidentReportBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :display_id, :subject, :updated_by, :workspace_id
      field :post_incident_report_template_id
      field :is_related_incident_enabled
      field :ticket_id do |pir|
        pir.ticket.display_id
      end
      field :state_before_type_cast, name: :state
      field :approval_status_before_type_cast, name: :approval_status
    end

    view :central_skeleton do
      field :state_hash, name: :state
      field :approval_status_hash, name: :approval_status
      field :workspace_id
    end

    view :central_heavy_fields do
      field :content_html
    end

    view :central_associations do
      association :ticket, blueprint: TicketBlueprint, view: :central_skeleton_lite
      association :impacted_services, blueprint: Asset::ConfigItemBlueprint, view: :associated_skeleton do |obj|
        obj.ticket.config_service_items
      end
    end

    view :private_api do
      include_view :public_api
      exclude :display_id
      field :display_id, name: :id
      field :content_html
    end

    view :table_ui_private do
      include_view :private_api
      exclude :content_html
      excludes :post_incident_report_template_id
      excludes :is_related_incident_enabled
      field :impacted_services, if: ->(_obj, options) { options[:include]&.include?(:impacted_services) } do |obj, _options|
        obj.ticket.config_service_items.pluck('name')
      end
      field :updated_by, name: :user_id
      association :requester_only_fetch_name, name: :user, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?(:updated_by) }
    end

    view :public_api_v2 do
      include_view :private_api
      excludes :is_related_incident_enabled
      field :related_incident_enabled?, name: :related_incident_enabled
    end

    view :public_api_index do
      include_view :table_ui_private
      excludes :user, :is_related_incident_enabled, :user_id
      field :related_incident_enabled?, name: :related_incident_enabled
    end

    view :pir_reviewers_private do
      field :id
      field :phone
      field :mobile
      field :deleted
      field :helpdesk_agent
      field :forgotten? , name: :forgotten
      field :email
      field(:details) { |user| CGI.unescapeHTML("#{user.name} <#{user.email}>") }
      field :value do |user, options|
        (user.id == options[:current_user]&.id) ? "#{user.name} (Me)" : user.name
      end
    end

    view :approvals_service_view do
      include_view :polymorphic_associated_skeleton
      include_view :skeleton
      field :base_url do
        "#{Account.current.url_protocol}://#{Account.current.host}"
      end
      field :requester, if: -> (post_incident_report, _options) { post_incident_report.updated_by } do |post_incident_report, _options|
        requester = User.find_by(id: post_incident_report.updated_by)
        requester ? UserBlueprint.render_as_hash(requester, view: :basic) : nil
      end
      field :state, name: :status
      field :human_display_id
    end

    view :polymorphic_associated_skeleton do
      field :approval_status, name: :approval_status
    end

    view :support_v2_list do
      field :display_id, name: :id
      field :subject
      field :created_at
    end

    view :support_v2_show do
      field :content_html
      field :display_id, name: :id
      field :subject
      field :created_at
      field :state_before_type_cast, name: :state
    end
  end
end
