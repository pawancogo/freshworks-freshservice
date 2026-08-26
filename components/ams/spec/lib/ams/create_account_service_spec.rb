# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::CreateAccountService do

  context '#perform' do
    it 'should create ams account and config' do
      Config.destroy_alert_management!
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(account_data)
      Ams::CreateAccountService.new.perform
      expect(Config.alert_management(Workspace.current)).not_to be_nil
    end

    it 'should have account freshid_orguid in payload' do
      expect(described_class.new.send(:payload)).to include(:freshid_org_uid)
    end
  end
end
