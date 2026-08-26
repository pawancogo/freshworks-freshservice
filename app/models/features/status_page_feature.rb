# frozen_string_literal: true

class StatusPageFeature < Features::Feature
  after_commit :seed_data, :remove_data_drop_key, on: :create
  after_commit :remove_seeded_views, on: :destroy

  private

  # Re-enabling when an account upgrades within retention period
  def remove_data_drop_key
    # Redis key will be removed if it exists. Returns true on successful deletion.
    BaseRedis.remove_others_sorted_key(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, account.id)
  end

  def seed_data
    return if BaseRedis.sorted_key_exists(Itil::RedisKeys::STATUS_PAGE_DATA_DROP, account.id)
    account.make_current unless Account.current
    fixture_files = ['10965w_status_page_email_notifications.rb']
    SidekiqWorker.enqueue(PopulateWorkspaceData, { account_id: account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_level_filter: fixture_files })

    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, ['1002_status_page_incident_filter_views.rb'])
  end

  def remove_seeded_views
    filter_static_conditions = " data LIKE '%helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.status_page_ref_id}%\n  %operator: is_provided\n%' AND
        data LIKE '%condition: spam%\n  operator: is\n  value: false%' AND
        data LIKE '%condition: deleted%\n  operator: is\n  value: false%'"

    workspace_filter_conditions = Workspace.fetch_non_business_workspaces(account.workspaces.visible).map do |workspace|
      "(data LIKE '%workspace_id%\n  operator: is\n  value: #{workspace.display_id}\n%' AND name = '#{workspace.name} Status Page Incidents')"
    end.join(' OR ')

    combined_conditions = "(#{workspace_filter_conditions}) AND (#{filter_static_conditions})"
    account.ticket_filters.where(combined_conditions).destroy_all
  end
end
