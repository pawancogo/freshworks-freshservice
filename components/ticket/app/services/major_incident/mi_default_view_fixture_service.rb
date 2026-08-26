# frozen_string_literal: true

module MajorIncident
  class MiDefaultViewFixtureService < MajorIncidentFixtureService
    def call
      seed_default_filter_views_for_existing_it_workspaces
    end

    private

    def seed_default_filter_views_for_existing_it_workspaces
      it_like_workspaces.each do |workspace|
        workspace.make_current
        filter_array = construct_filter(workspace)
        Helpdesk::Filters::CustomTicketFilter.seed_many(:account_id, :workspace_id, :name, filter_array)
      end
    end

    def deleted_condition(input)
      { 'condition' => 'deleted', 'operator' => 'is', 'value' => input}
    end

    def spam_condition(input)
      { 'condition' => 'spam', 'operator' => 'is', 'value' => input}
    end

    def construct_filter(workspace)
      name = "#{workspace.name} Major Incidents"
      filter_data = [{ 'condition' => 'ticket_type', 'operator' => 'is', 'value' => 'Major Incident'}, { 'condition' => 'workspace_id', 'operator' => 'is', 'value' => workspace.display_id }, spam_condition(false), deleted_condition(false)]
      [{account_id: Account.current.id, name: "#{name}", match: :and, model_class_name: 'Helpdesk::Ticket', query_hash: filter_data,
      visibility: {visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents], user_id: nil}, workspace_id: workspace.display_id }]
    end
  end
end
