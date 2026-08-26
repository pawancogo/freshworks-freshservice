# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkloadManagementFeature do
  include PlanningFieldsHelperMethods

  before(:each) do
    wlm_feature = @account.features.workload_management.destroy
    wlm_feature.run_callbacks(:commit)
    @account.clear_account_features_cache
    @account.reload
  end

  def enable_wlm_config
    wlm_config = ::Config.workload_management_config&.with_indifferent_access
    workload_settings_hash = if wlm_config.present? then
      wlm_config.merge(enabled: true)
    else
      { enabled: true }
    end
    @account.configs.workload_management = workload_settings_hash.deep_symbolize_keys
    @account.reload
  end

  context '#create' do
    it 'should enable planning fields' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.features.workload_management.create
      enable_wlm_config
      expect(Account.current.ticket_fields.where(name: %w[planned_start_date planned_end_date planned_effort]).present?).to be(true)
    end

    it 'should disable planning fields' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.features.workload_management.destroy
      expect(Account.current.ticket_fields.where(name: %w[planned_start_date planned_end_date planned_effort]).present?).to be(false)
    end
  end
end
