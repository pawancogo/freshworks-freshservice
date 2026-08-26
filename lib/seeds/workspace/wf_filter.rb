# frozen_string_literal: true
module Seeds
  module Workspace
    class WfFilter < Seeds::BaseFixture
      def seed
        Helpdesk::Filters::CustomTicketFilter.seed_many(:account_id, :workspace_id, :name, filter_list)
      end

      private

      def filter_list
        result = []
        safe_send("#{template_type}_custom_filters_wf").each do |name, filter_data|
          result.push({
            account_id: current_account.id,
            name: "#{name}",
            match: :and,
            model_class_name: 'Helpdesk::Ticket',
            query_hash: filter_data,
            visibility: { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], user_id: User.current.try(:id) },
            workspace_id: workspace_id
          })
        end
        result
      end

      def template_type
        current_workspace.template_type_name.to_sym
      end

      # For ITSM case, currently its read from Current.workspace_creation_seeding[:selected_request_type]
      # For MSP case, user params are not passed or set in current via fixture handler.
      # TODO: to update the following method once fixture handler supports user params
      def selected_request_type
        nil # For IT workspace, the selected request_type is always nil
      end

      def workspace_id
        current_workspace.display_id
      end

      def deleted_condition(input)
        { 'condition' => 'deleted', 'operator' => 'is', 'value' => input }
      end

      def spam_condition(input)
        { 'condition' => 'spam', 'operator' => 'is', 'value' => input }
      end

      def it_custom_filters_wf
        {
          "#{current_workspace.name} Incidents" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Incident'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)]
        }.tap do |it_filters|
          it_filters["#{current_workspace.name} Service Requests"] = [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Service Request'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)] if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('can_seed_ws_sr_ticket_views?')
          it_filters["#{current_workspace.name} Major Incidents"] = [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Major Incident'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)] if current_account.features_included?(:major_incident)
          it_filters["#{current_workspace.name} Status Page Incidents"] = [{ 'condition' => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}", 'operator' => 'is_provided', 'value' => 'is_provided' }, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)] if current_account.features_included?(:status_page)
        end
      end

      def hr_custom_filters_wf
        request_type = selected_request_type || ::Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[template_type]
        {
          "#{current_workspace.name} #{request_type.pluralize}" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => request_type}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)],
        }
      end

      def facilities_custom_filters_wf
        hr_custom_filters_wf
      end

      def finance_custom_filters_wf
        request_type = selected_request_type || ::Workspace::TEMPLATE_DEFAULT_REQUEST_TYPES[template_type]
        {
          "#{current_workspace.name} #{request_type.pluralize}" => [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => request_type}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace_id }, spam_condition(false), deleted_condition(false)],
        }
      end

      def all_purpose_custom_filters_wf
        current_workspace.it_like_template? ? it_custom_filters_wf : finance_custom_filters_wf
      end

      def legal_custom_filters_wf
        finance_custom_filters_wf
      end

      def blank_template_custom_filters_wf
        current_workspace.it_like_template? ? it_custom_filters_wf : finance_custom_filters_wf
      end
    end
  end
end
