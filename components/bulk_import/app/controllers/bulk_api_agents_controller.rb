# frozen_string_literal: true

class BulkApiAgentsController < ::ApiAgentsController
  include ::BulkImportConcern

  def run_action(record_data, account_id, user_id, bulk_action_name)
    @bulk_action_name = bulk_action_name
    @entity_type = 'agent'
    prepare_bulk_action_environment(account_id, user_id, record_data)
    execute_bulk_action
    process_result
  end

  def cname
    'agent'
  end

  def nscname
    'api_agent'
  end

  def action_name
    @bulk_action_name
  end

  def admin_module?
    true
  end

  def get_record_id(response_body)
    @item&.user_id || response_body.dig(cname, 'id') # user_id will be returned for agent response.
  end

  private

  def api_agent_url(id)
    "api/v2/agents/#{id}"
  end
end
