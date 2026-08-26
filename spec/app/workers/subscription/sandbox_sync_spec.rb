# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Subscription::SandboxSync do
  context '#perform' do

    before_all do
      @account.make_current
    end

    it 'should return nil if account doesnot have sandbox account id' do
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(false)
      args = {features_to_add: [:cti, :alert_management, :open_solutions]}
      response = described_class.new.perform(args)
      response.should be nil
    end

    it 'should sync features' do
      @account.features.delete_all
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
      args = {features_to_add: [Subscription::SandboxSync::INSERT.first, :cti, :alert_management, :open_solutions]}
      allow(Erm).to receive(:enabled_for_plan?).and_return(true)
      allow_any_instance_of(Account).to receive(:feature_from_cache).and_return({open_solutions: true})
      described_class.new.perform(args)
      @account.reload
      expect(@account.features?(:cti)).to be true
    end

    it 'should not sync features when wrong type of args were passed' do
      @account.features.delete_all
      allow_any_instance_of(Account).to receive(:sandbox_account_id).and_return(@account.id)
      args = {}
      expect(Rails.logger).to receive(:info).at_least(:once)
      expect(Rails.logger).to receive(:error).at_least(:once)
      described_class.new.perform(args)
      @account.reload
      expect(@account.features?(:cti)).to be false
    end
  end
end
