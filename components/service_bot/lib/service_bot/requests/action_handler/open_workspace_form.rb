# frozen_string_literal: true

module ServiceBot
  module Requests
    module ActionHandler
      class OpenWorkspaceForm
        include ServiceBot::WorkspaceHelper

        def initialize(params:)
          @params = params
          @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
          @account = Account.current
          @response = ServiceBot::Responses::TaskModuleResponse.new(task_action: :open_workspace_form)
          set_current_workspace
        end

        def call
          show_workspace_form? ? workspace_selection_form : open_ticket_form
        end

        private

        def show_workspace_form?
          @account.msteams_v2_account? && @account.multi_workspace_mode? && workspace_field_visible? && !complex_form?
        end

        def workspace_selection_form
          ServiceBot::TaskModuleBlueprint.render_as_json(response, view: :card_response)
        end

        def open_ticket_form
          ServiceBot::Requests::ActionHandler::OpenTicketForm.new(params: @params).call
        end

        def response
          @response.values = values
          @response.template = :incident_workspace_form
          @response
        end

        def values
          {
            choices: choices,
            account_id: @account.id,
            trace_id: teams_payload[:trace_id],
            is_helpful: teams_payload[:is_helpful],
            ask_feedback: teams_payload[:ask_feedback],
            continue: I18n.t('continue'),
            workspace_label: workspace_label,
            placeholder: I18n.t('integrations.slack_template.field.pick_an_option'),
            description: query_text
          }
        end

        def teams_payload
          @params[:teamsPayload]
        end

        def choices
          WorkspaceBlueprint.render_as_hash(Workspace.get_workspaces([], false, User.current.customer?), view: :choices).each { |choice| choice[:id] = choice[:id].to_s }
        end

        def query_text
          RailsSanitizer.full_sanitizer.sanitize(@params[:teamsPayload][:query_text]).gsub('&nbsp;', '').squish
        end

        def workspace_field_visible?
          (User.current.agent? || @account.ticket_fields_from_cache.detect { |f| f.field_type.eql?('default_workspace') && f.visible_in_portal? && f.editable_in_portal? }.present?) && (Workspace.fetch_accessible_workspace_ids.length >= 2)
        end

        def complex_form?
          @account.complex_incident_form?(channel: :msteams)
        end
      end
    end
  end
end
