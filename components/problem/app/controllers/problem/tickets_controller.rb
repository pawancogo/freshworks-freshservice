# frozen_string_literal: true
module Problem
  class TicketsController < Problem::ApplicationController
    include Itil::Permissions
    include Freddy::FreddyCopilotMetricsConcern

    before_action :check_features, only: :index
    include Itil::LinkModulesConcern

    COPILOT = Freddy::CopilotConstants

    def associate
      super
      return unless cname_params['handle_partial_failure']
      failed_tickets = BulkTicketFailureResponse.get_failed_items_hash('associate_problem_incidents', { inaccessible_ids: @link_module_delegator.inaccessible_ticket_ids, associated_ids: @link_module_delegator.associated_ticket_ids })
      event_type = COPILOT::STS_ACTIONS[:ASSOCIATE_PROBLEM]
      log_copilot_metrics(event_type: event_type, context_type: COPILOT::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER], ticket_ids: cname_params['item_ids'].join(','))
      send_copilot_analytics(action: event_type)
      render_associate_respone(failed_tickets)
    end

    private

    def scoper
      @parent.list_incidents.visible
    end
    alias_method :associated_scoper, :scoper
    def load_objects
      filter_list? ? load_tickets : @items = load_associated_entities(scoper_association: send("#{filter_name}_scoper"))
      super(@items)
    end

    def load_associated_entities(scoper_association: scoper, conditions: {})
      @items = scoper_association.exclude_archived_ws.where(conditions).includes(include_array)
    end

    def archived_scoper
      @parent.archived_tickets.exclude_archived_ws
    end

    def load_tickets
      @items = current_account.tickets.permissible(api_current_user).visible.incidents_for_problem.exclude_archived_ws.includes(:ticket_status)
    end

    def include_array
      include_options = [:ticket_status, :requester]
      return include_options unless filter_name.eql?(Itil::ApiItilConstants::ASSOCIATED)
      include_options |= [{ flexifield: {flexifield_def: {flexifield_def_entries: :ticket_field}}}, {workspace: :flexifield_def_entries}, :ticket_states]
      include_options
    end

    def check_features
      return unless filter_name.eql?(Itil::ApiItilConstants::ARCHIVED)
      return if current_account.ticket_archival?
      render_request_error(:require_feature, :forbidden, feature: :ticket_archival)
    end

    def blueprint
      ::Ticket::TicketBlueprint
    end

    def delegator_class
      Problem::TicketDelegator
    end

    def filter_associated_view
      filter_name.eql?(Itil::ApiItilConstants::ARCHIVED) ? :archived_associated_tickets : :associated_tickets
    end

    def filter_list_view
      :api_association
    end

    def construct_es_params
      super.tap do |es_params|
        es_params[:ticket_ticket_type_ids] = [TicketConstants::ESM_TICKET_TYPES_BY_NAME['Incident']]
        es_params[:ticket_problem_id] = 0
        es_params.merge!(es_ticket_permissions)
      end
    end

    def esv2_agent_models
      {
        'ticket' => { model: 'Helpdesk::Ticket', associations: [ :ticket_status ] }
      }
    end

    def search_klasses
      Array('Helpdesk::Ticket')
    end

    def search_context
      :incidents_for_problem
    end

    def render_associate_respone(failed_tickets)
      total_count = cname_params['item_ids'].size
      success_count = @link_module_delegator.ticket_ids.size
      failed_count = total_count - success_count
      @response_data = if failed_count == 0
        {
          success: true,
          status: 200
        }
      else
        {
          success: 'partial',
          total_count: total_count,
          success_count: success_count,
          failed_count: failed_count,
          status: 207
        }
      end
      @response_data.merge!(BulkTicketFailureResponse.get_bulk_error_response(failed_tickets)) if failed_count > 0
      render '/response', status: @response_data.delete(:status)
    end

    def send_copilot_analytics(action:)
      return unless current_user.copilot_abilities_role?
      model_properties = {
        id: current_user.id,
        feature_type: COPILOT::FEATURE_TYPES[:STS],
        feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:similar_incident_suggester],
        action: action,
        module_id: @parent.id,
        module_name: 'Problem',
        copilot_usage_workspace: @parent.workspace_id
      }
      Freddy::GenerativeAi::PushToCentral.new(model_properties: model_properties).call
    rescue StandardError => e
      Rails.logger.error("Failed to send similar ticket analytics: #{e.message}")
    end
  end
end
