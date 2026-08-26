# frozen_string_literal: true
require 'spec_helper'
require 'support/salesforce_helper'

describe Integrations::SyncHandler do
  include SalesforceHelper
  include IntegrationsHelper

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    Account.current.installed_applications.destroy_all
    Account.current.va_rules.where(name: 'salesforce_ticket_create_sync')&.destroy_all
    Account.current.va_rules.where(name: 'salesforce_ticket_update_sync')&.destroy_all
    @installed_app = create_installed_applications({account_id: @account.id, application_name: 'salesforce', configs: { inputs: app_configs.merge(default_inst_app_configs)}})
  end

  describe '#should handle salesforce sync' do
    it "when triggegred" do
      expect(Integrations::SyncHandler.new.execute({test_data: '123'}, {service: 'salesforce', event: 'receive_create_custom_object'})).to be_nil
    end
  end
end
