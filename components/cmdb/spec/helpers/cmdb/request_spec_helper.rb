# frozen_string_literal: true
module Cmdb::RequestSpecHelper
  def assert_central_model_changes(expected_ticket_central_model_changes, expected_asset_central_model_changes)
    asset_freshpipe_job = freshpipe_job('Cmdb::ConfigItem')
    ticket_freshpipe_job = freshpipe_job('Helpdesk::Ticket')
    actual_asset_central_model_changes = asset_freshpipe_job[0]['args'][0]['params']['central_changes']['model_changes']
    actual_ticket_central_model_changes = ticket_freshpipe_job.last['args'][0]['params']['central_changes']['model_changes']
    expect(expected_asset_central_model_changes).to eql(actual_asset_central_model_changes)
    expect(expected_ticket_central_model_changes).to eql(actual_ticket_central_model_changes)
  end

  def freshpipe_job(module_type)
    FreshPipe.jobs.select { |x| x['args'][0]['params']['class_name'] == module_type }
  end
end
