# frozen_string_literal: true
module Ticket
  class TemplatesController < Ticket::ApplicationController
    include Helpdesk::AccessibleElements
    around_replica_for(actions: %i[index])
    before_action :check_visibility, :build_ticket_object, only: :show

    def index
      ticket_templates = fetch_templates(query: ['template_type = ? and workspace_id IN (?)', template_type, accessible_ws], unescape_name: true)
      @response_data = {
        ticket_templates: ticket_templates,
        meta: { max_template_count: templates_count_from_cache(:ticket) }
      }
      render '/response'
    end

    def show
      ticket_hash = TicketBlueprint.render_as_hash(@ticket, view: :private_api_template_show)
      ticket_hash[:tags] = @item.template_data['tags']&.split(',') || []
      if Account.current.itam_powered_from_device42?
        Itam::Services::Cmdb::ItilCiAttributesHelper.populate_itil_ci_attributes(ticket_hash, @item)
      else
        ticket_hash[:assets] = Asset::ConfigItemBlueprint.render_as_hash(@item.config_items.includes(:user), view: :private_api_template_show)
      end
      ticket_hash[:attachments] = Helpdesk::AttachmentBlueprint.render_as_hash(@item.attachments, view: :public_api)
      ticket_hash[:cloud_files] = Helpdesk::CloudFileBlueprint.render_as_hash(@item.cloud_files, view: :public_api)
      ticket_hash[:workspace_id] = @item.workspace_id
      @response_data = { ticket_template: { id: @item.id, name: CGI.unescapeHTML(@item.name), template_data: ticket_hash } }
      render '/response'
    end

    private

    def scoper
      current_account.ticket_templates
    end

    def feature_name
      :form_templates
    end

    def validate_filter_params
      super(%w(workspace_id))
    end

    def template_type
      Itil::FormTemplate::PARENT_TEMPLATES[mod_name]
    end

    def mod_name
      :ticket
    end

    def check_visibility
      access_denied unless @item.visible_to_me?
    end

    def build_ticket_object
      @ticket = current_account.tickets.new
      @ticket.workspace_id = @item.workspace_id
      @ticket.build_tkt_and_othr_assns
      @ticket.ticket_field_values = @item.template_data
      @ticket.ticket_body.description_html = @item.data_description_html
    end

    def accessible_ws
      @accessible_ws ||= begin
                           user_accessible_ids = current_user.user_workspace_display_ids_for_privileges([:manage_tickets, :manage_ticket_templates], !strictly_local?, { only_active_workspaces: !strictly_local? })

                           return WorkspaceStrategies::Helpers::FormTemplates.fetch('user_accessible_ws_ids', user_accessible_ids) if params[:workspace_id].blank?

                           workspace_id = params[:workspace_id].to_i
                           strictly_local? ? [workspace_id] : [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace_id] if user_accessible_ids.include?(workspace_id)
                         end
    end

    # Used for #strictly_local? to determine if the workspace is strictly local or not
    def mod
      :ticket_templates
    end
  end
end
