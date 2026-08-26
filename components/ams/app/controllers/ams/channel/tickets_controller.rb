# frozen_string_literal: true

module Ams
  module Channel
    class TicketsController < Ams::ChannelController
      include RenderRequestConcern
      skip_before_action :remove_pjax_param, :ensure_proper_protocol, :set_current_workspace, :check_user_workspace, :check_ams_config, raise: false
      skip_before_action :check_day_pass_usage, raise: false
      before_action { |c| c.requires_feature :alert_management }
      before_action :set_current_user, :set_ams_triggered
      # Skipping check_ams_config since we are handling it in validate_incident_enabled_workspace
      before_action :validate_ticket_type, :validate_incident_enabled_workspace, only: :create
      before_action :validate_params, only: :update
      before_action :validate_url_params, only: :show
      before_action :verify_ticket_status, only: :show

      def create
        ticket = Ams::TicketService::Create.new(ticket_params).call
        if ticket.valid?
          render_data({ incident_id: ticket.display_id, incident_ref_id: ticket.id, incident_workspace_id: ticket.workspace_id, incident_human_display_id: ticket.human_display_id }, status: :created)
        else
          render_errors_with_status(ticket.errors, :unprocessable_entity)
        end
      end

      # GET /api/_/channel/alert-management/tickets/:id
      def show
        render_view(blueprinter, ticket, 200, { view: :private_api_show, root: :ticket, include: include_params })
      end

      def update
        Ams::TicketService::Update.new(ticket_params, ticket, meta_params).call
        if ticket.errors.any?
          render_errors_with_status(ticket.errors, :unprocessable_entity)
        else
          head :ok
        end
      end

      private

      def blueprinter
        ::Ticket::TicketBlueprint
      end

      def verify_ticket_status
        render_request_error(:record_not_found, 404) if !ticket.archive_ticket? && ticket.schema_less_ticket.try(:trashed)
      end

      def validate_ticket_type
        return if ticket_params['ticket_type'].nil?
        render_errors_with_status({errors: 'Account does not have major incident feature'}, :forbidden) unless valid_mi_create?
      end

      def valid_mi_create?
        action_mi_create? &&
        Account.current.features_included?(:major_incident)
      end

      def action_mi_create?
        @_action_mi_create ||= ticket_params['ticket_type'].eql?(Constants::TICKET_TYPE[:major_incident])
      end

      def validate_incident_enabled_workspace
        workspace = Account.current.workspaces_from_cache_by_display_ids[ticket_params['workspace_id'].to_i]
        render_errors_with_status({ errors: 'Workspace not found.'}, :not_found) and return unless workspace
        render_errors_with_status({errors: 'Workspace is not incident enabled.'}, :forbidden) and return unless workspace.incident_enabled?
        render_errors_with_status({errors: 'Workspace is not major incident enabled.'}, :forbidden) if action_mi_create? && !workspace.major_incident_enabled?
      end

      def validate_params
        validator = Ams::TicketValidation.call(ticket_params.tap { |param| param[:action] = params[:action] }, nil, true)
        render_custom_errors(validator, true) unless validator.valid?
        render_errors_with_status({errors: 'Cannot update for Major Incident'}, :forbidden) and return if restrict_mi_update?
      end

      def ticket_params
        additional_info_keys = params.dig(:ticket, :description, :additional_info)&.keys.presence || {}
        params.require(:ticket).permit(:alerts_attached, :requester_id, :subject, :priority, :group_id, :department_id, :responder_id, :impact,
                                       :urgency, :ticket_type, :category, :sub_category, :item_category, :workspace_id,
                                       :status, :actual_description, :notes, :note, :tags, tags: [], description: [:description,
                                       :created_time, :integration_name, :node, :metric_name, :metric_value, :resource, :tags, tags: [],
                                       additional_info: additional_info_keys], custom_fields: {}, workflow_actions: {},
                                       assets: [ :detach, :hostname, :ci_category, :id, alert: [:id, :subject]])
      end

      def validate_url_params
        @include_validation = ApiIncludeValidation.new(params, ::Ticket::ApiTicketConstants::ALLOWED_INCLUDE_PARAMS)
        render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
      end

      def include_params
        return [] if params[:include].blank?

        @_include_params ||= params[:include].split(',')
      end

      def meta_params
        return if params[:meta].blank?

        params.require(:meta).permit(:workflow, workflow: [:id, :name, :workspace_id, :changes, properties: {}]) if Ams::AlertWorkflowUtil.alert_automator_only_account?
      end

      def ticket
        @_ticket ||= current_account.tickets.find_by!(display_id: params[:id])
      end

      # Restrict MI update for below cases :
      #   (Existing Accounts without Alert Workflows)
      #   ams_automator - false
      # Allow MI update for below cases:
      #   (Newly Onboarded Accounts with Alert Workflows)
      #   ams_automator - true
      def restrict_mi_update?
        return false if Ams::AlertWorkflowUtil.alert_automator_only_account?

        ticket.major_incident?
      end

      def set_current_user
        current_account.system_user_from_cache.make_current
      end

      def unauthorized(message: 'Unauthorized')
        render_errors_with_status({errors: message}, :unauthorized)
      end

      def set_ams_triggered
        Current::Ams.ams_triggered!
      end

      def render_errors_with_status(response, status)
        @response_data = response
        render '/response', status: status
      end
    end
  end
end
