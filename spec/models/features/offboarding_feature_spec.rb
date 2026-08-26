# frozen_string_literal: true
require 'spec_helper'

RSpec.describe OffboardingFeature do

  before(:each) do
    @account.features.offboarding.destroy
    @account.clear_offboarding_groups_from_cache
    @account.clear_account_features_cache
    @account.reload
  end

  context '#create' do
    it 'should enable offboarding feature' do
      @account.features.offboarding.create
      @account.clear_account_features_cache
      expect(@account.ticket_sources.find_by(choice_id: TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding])).to be_present
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == 'offboarding' && tkt_source[1] == true }).to be(true)
    end

    it 'should disable offboarding feature' do
      @account.features.offboarding.destroy
      @account.clear_account_features_cache
      expect(@account.ticket_sources.find_by(choice_id: TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding])).to be_present
      expect(@account.ticket_sources_from_cache.pluck(:value, :visible).any? { |tkt_source| tkt_source[0] == 'offboarding' && tkt_source[1] == false }).to be(true)
    end
  end

  context '#private behaviors' do
    let(:feature) { OffboardingFeature.new }

    it 'remove_data clears caches' do
      allow(@account).to receive(:clear_offboarding_groups_from_cache)
      allow(@account).to receive(:clear_account_features_cache)
      allow(feature).to receive(:account).and_return(@account)

      feature.send(:remove_data)

      expect(@account).to have_received(:clear_offboarding_groups_from_cache)
      expect(@account).to have_received(:clear_account_features_cache)
    end

    it 'seed_data returns early for new signup accounts' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive(:new_signup?).and_return(true)

      expect(feature.send(:seed_data)).to eq(true)
    end

    it 'seed_data returns early when OFFBOARDING_DATA_DROP key is present' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive(:new_signup?).and_return(false)
      allow(feature).to receive(:remove_others_sorted_key).with(Itil::RedisKeys::OFFBOARDING_DATA_DROP, @account.id).and_return(true)

      expect(feature.send(:seed_data)).to be_nil
    end

    it 'seed_data enqueues fixtures and seeds source; calls make_current when needed' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive(:new_signup?).and_return(false)
      allow(feature).to receive(:remove_others_sorted_key).and_return(false)
      allow(Account).to receive(:current).and_return(nil)
      allow(@account).to receive(:make_current)
      allow(@account).to receive_message_chain(:employee_offboarding_form, :present?).and_return(false)
      allow(feature).to receive(:enqueue_fixtures).and_return(true)
      allow(feature).to receive(:seed_offboarding_source_type)

      feature.send(:seed_data)

      expect(@account).to have_received(:make_current)
      expect(feature).to have_received(:enqueue_fixtures)
      expect(feature).to have_received(:seed_offboarding_source_type)
    end

    it 'seed_data does not call make_current when Account.current equals account' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive(:new_signup?).and_return(false)
      allow(feature).to receive(:remove_others_sorted_key).and_return(false)
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:make_current)
      allow(@account).to receive_message_chain(:employee_offboarding_form, :present?).and_return(false)
      allow(feature).to receive(:enqueue_fixtures)
      allow(feature).to receive(:seed_offboarding_source_type)

      feature.send(:seed_data)

      expect(@account).not_to have_received(:make_current)
    end

    it 'seed_offboarding_source_type returns early if source exists' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive_message_chain(:ticket_sources, :find_by).and_return(double('Source'))
      allow(@account).to receive(:cloned_account?).and_return(false)

      expect(feature.send(:seed_offboarding_source_type)).to eq(true)
    end

    it 'seed_offboarding_source_type returns early for cloned accounts' do
      allow(feature).to receive(:account).and_return(@account)
      allow(@account).to receive_message_chain(:ticket_sources, :find_by).and_return(nil)
      allow(@account).to receive(:cloned_account?).and_return(true)

      expect(feature.send(:seed_offboarding_source_type)).to eq(true)
    end

    it 'seed_offboarding_source_type builds and saves ticket source when missing' do
      allow(feature).to receive(:account).and_return(@account)
      field = double('TicketSourceField')
      allow(@account).to receive_message_chain(:ticket_sources, :find_by).and_return(nil)
      allow(@account).to receive(:cloned_account?).and_return(false)
      allow(@account).to receive_message_chain(:ticket_sources, :build).and_return(field)
      allow(field).to receive(:choice_id=)
      allow(field).to receive(:position=)
      allow(field).to receive(:default=)
      allow(field).to receive(:save!)
      allow(Helpdesk::TicketSource).to receive(:default_sources).and_return([double('Default', position: 1)])

      feature.send(:seed_offboarding_source_type)

      expect(field).to have_received(:save!)
    end

    it 'enqueue_fixtures enqueues PopulateWorkspaceData with expected arguments' do
      allow(feature).to receive(:account).and_return(@account)
      allow(SidekiqWorker).to receive(:enqueue)

      feature.send(:enqueue_fixtures)

      expect(SidekiqWorker).to have_received(:enqueue).with(
        PopulateWorkspaceData,
        hash_including(
          account_id: @account.id,
          fixture_path: Workspace::WORKSPACE_PATHS,
          workspace_level_filter: OffboardingFeature::WORKSPACE_FIXTUTRES,
          account_level_filter: OffboardingFeature::ACCOUNT_FIXTURES
        )
      )
    end

    it 'source_token returns :offboarding' do
      expect(feature.send(:source_token)).to eq(:offboarding)
    end
  end
end
