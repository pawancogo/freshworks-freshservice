# frozen_string_literal: true
require 'spec_helper'

describe Workload::NotifyFrMigrationWorker do
  setup :activate_authlogic

  before do
    @requester = add_new_user(@account)
  end

  it 'trigger API call to fr', focus: true do
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:fr_pm_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:new_gen_pm_enabled?).and_return(true)
    allow_any_instance_of(Account).to receive(:fr_app).and_return({ fr_account_id: 1 })
    allow_any_instance_of(Account).to receive(:freshrelease_domain).and_return('test.padayappa.in')
    stub_request(:post, "https://test.padayappa.in/fw_api/accounts/export_planning_data").
       with(
         headers: {
          'Accept': 'application/json',
          'Authorization': /.*/,
          'Content-Type': 'application/json'
         }).to_return(status: 200, body: "", headers: {})
    Workload::NotifyFrMigrationWorker.new.perform(nil)
    allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
  end
end
