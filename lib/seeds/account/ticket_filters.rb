# frozen_string_literal: true
module Seeds
  module Account
    class TicketFilters < Seeds::BaseFixture
      def seed
        seed_ticket_filters if current_account.features_included?(:service_catalog)
      end

      private

      def seed_ticket_filters
        filter_array = default_custom_filters.map { |name, filter_data| build_filter_hash(name, filter_data) }
        Helpdesk::Filters::CustomTicketFilter.seed_many(:account_id, :workspace_id, :name, filter_array)
      end

      def build_filter_hash(name, filter_data)
        {
          account_id: current_account.id,
          name: name.to_s,
          match: :and,
          model_class_name: 'Helpdesk::Ticket',
          query_hash: filter_data,
          visibility: build_agent_visibility_hash,
          workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        }
      end

      def build_agent_visibility_hash
        {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents], user_id: current_user.try(:id)}
      end

      def deleted_condition(input)
        { 'condition' => 'deleted', 'operator' => 'is', 'value' => input}
      end

      def spam_condition(input)
        { 'condition' => 'spam', 'operator' => 'is', 'value' => input}
      end

      def global_workspace_condition
        {'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      end

      def default_custom_filters
        {
          'My Open and Pending Tickets' => [global_workspace_condition, { 'condition' => 'status', 'operator' => 'is_in', 'value' => "#{::Ticket::TicketField::TicketStatus::OPEN},#{::Ticket::TicketField::TicketStatus::PENDING}"}, { 'condition' => 'responder_id', 'operator' => 'is_in', 'value' => 0 }, spam_condition(false), deleted_condition(false)],
          'My Overdue Tickets' => [global_workspace_condition, { 'condition' => 'due_by', 'operator' => 'due_by_op', 'value' => TicketConstants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due]}, { 'condition' => 'responder_id', 'operator' => 'is_in', 'value' => 0 }, spam_condition(false), deleted_condition(false)],
          'Open Tickets in My Groups' => [global_workspace_condition, { 'condition' => 'status', 'operator' => 'is_in', 'value' => "#{::Ticket::TicketField::TicketStatus::OPEN}"}, { 'condition' => 'group_id', 'operator' => 'is_in', 'value' => 0 }, spam_condition(false), deleted_condition(false)],
          'Urgent and High priority Tickets' => [global_workspace_condition, { 'condition' => 'priority', 'operator' => 'is_in', 'value' => "#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]},#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}" }, spam_condition(false), deleted_condition(false)]
        }.tap do |filters|
          if ::WorkspaceStrategies::Helpers::ServiceCatalog.fetch('seed_additional_ticket_views?')
            filters['All Incidents'] = [global_workspace_condition, { 'condition' => 'ticket_type', 'operator' => 'is_in', 'value' => "#{TicketConstants::INCIDENT}" }, spam_condition(false), deleted_condition(false)]
            filters['All Service Requests'] = [global_workspace_condition, { 'condition' => 'ticket_type', 'operator' => 'is_in', 'value' => "#{TicketConstants::SERVICE_REQUEST}" }, spam_condition(false), deleted_condition(false)]
          end
        end
      end
    end
  end
end
