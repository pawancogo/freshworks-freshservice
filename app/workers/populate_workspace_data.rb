# frozen_string_literal: true
class PopulateWorkspaceData < BaseWorker
  sidekiq_options queue: :signup, retry: 5

  attr_reader :params

  def perform(args) # please give nil for account or workspace level filter to seed all fixtures in the seed path
    @params = args
    return unless params[:fixture_path]
    set_current_user(args)
    seed_account_level_fixtures if params.key?(:account_level_filter)
    seed_workspace_level_fixtures if params.key?(:workspace_level_filter)
  end

  private

  def self.sidekiq_retry_handler(msg, err)
    NewRelic::Agent.notice_error(err, {description: "Error occurred while populating Account level data for Account ID: #{current_account.id} msg: #{msg}"})
    super
  end

  def current_account
    Account.current
  end

  def seed_account_level_fixtures
    seed_data(params[:fixture_path], params[:account_level_filter])
  end

  def seed_data(fixture_path, filter)
    SeedFu::PopulateSeed.populate(fixture_path, filter)
  end

  def seed_workspace_level_fixtures
    current_account.workspaces.visible.each do |workspace|
      begin
        workspace.make_current
        set_workspace_requeste_store(workspace)
        seed_data(params[:fixture_path], params[:workspace_level_filter])
      rescue => e
        log_and_notice_errors(e, workspace)
      ensure
        Current.workspace_creation_seeding = nil
        Workspace.reset_current
      end
    end
  end

  def log_and_notice_errors(err, workspace)
    Rails.logger.tagged("workspace_fixture_failed #{current_account.id}") { Rails.logger.error("Error while processing workspace fixtures account_id: #{current_account.id} workspace_id: #{workspace.id} Error: #{err}\nMessage: #{err&.message}\nBacktrace:\n#{err&.backtrace&.join("\n")}") }
    NewRelic::Agent.notice_error(err, {description: "Error occurred while populating workspace level data for Account ID: #{current_account.id} Workspace_id: #{workspace.id} filter: #{params[:workspace_level_filter]}"})
  end

  def set_workspace_requeste_store(workspace)
    Current.workspace_creation_seeding = { workspace_id: workspace.display_id, workspace_name: workspace.name, template_type: Workspace::TEMPLATE_TYPE_BY_ID[workspace.template_type],
    primary: workspace.primary?, state: workspace.state, selected_request_type: workspace.request_ticket_type.value , workspace_object: workspace }
  end
end
