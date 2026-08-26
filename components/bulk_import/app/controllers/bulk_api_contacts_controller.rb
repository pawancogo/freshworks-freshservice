# frozen_string_literal: true

# Inheriting ApiContactsController since calling the parent controller directly won't invoke any callbacks
class BulkApiContactsController < ::ApiContactsController
  include ::BulkImportConcern

  def run_action(record_data, account_id, user_id, bulk_action_name)
    @bulk_action_name = bulk_action_name
    @entity_type = 'requester'
    prepare_bulk_action_environment(account_id, user_id, record_data)
    execute_bulk_action
    process_result
  end

  def cname
    'contact'
  end

  def nscname
    'api_contact'
  end

  def action_name
    @bulk_action_name
  end

  def admin_module?
    true
  end

  private

  def api_contact_url(id)
    "api/v2/requesters/#{id}"
  end
end
