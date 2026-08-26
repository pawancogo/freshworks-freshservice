# frozen_string_literal: true

module StatusPage
  class TicketDefaultViewFixtureService < ApplicationService
    NOT_SPAM = { 'condition' => 'spam', 'operator' => 'is', 'value' => false }.freeze
    NOT_DELETED = { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }.freeze
    def call
      seed_default_filter_views_for_existing_it_workspaces
    end

    private

    def seed_default_filter_views_for_existing_it_workspaces
      filters_to_seed = []

      Workspace.fetch_non_business_workspaces(current_account.workspaces.visible).each do |workspace|
        workspace.make_current
        filter_array = construct_filter(workspace)
        filters_to_seed.concat(filter_array)
      end

      Helpdesk::Filters::CustomTicketFilter.seed_many(:account_id, :workspace_id, :name, filters_to_seed)
    end

    def construct_filter(workspace)
      name = "#{workspace.name} Status Page Incidents"
      filter_data = [{ 'condition' => "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}", 'operator' => 'is_provided', 'value' => 'is_provided' }, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace.display_id }, NOT_SPAM, NOT_DELETED]
      [{account_id: current_account.id, name: name, match: :and, model_class_name: 'Helpdesk::Ticket', query_hash: filter_data,
        visibility: {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], user_id: nil}, workspace_id: workspace.display_id }]
    end
  end
end
