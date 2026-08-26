# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Slack::DeleteWhitelistGroupsService do
  context 'when multiturn_support_in_slack_channel? flag is enabled' do

    context 'when existing and new whitelisted channels are same' do
      it 'skips delete whitelist channels api call' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        described_class.new(params: {slack: { existing_whitelist_groups: ['1234'], new_whitelist_groups: ['1234']}}).call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when existing and new whitelisted channels are empty' do
      it 'skips delete whitelist channels' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        described_class.new(params: {slack: { existing_whitelist_groups: '', new_whitelist_groups: []}}).call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end

    context 'when multiturn_support_in_slack_channel? flag is disabled' do
      it 'skips delete whitelist channels' do
        allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
        allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(double(call: true))
        described_class.new(params: {slack: { existing_whitelist_groups: ['1234'], new_whitelist_groups: ['1234']}}).call
        expect(ServiceBot::Actions::DeleteWhitelistGroups).not_to have_received(:new)
      end
    end
  end

  describe '#groups_to_remove' do
    let(:service) { described_class.new(params: params) }
    context 'when new_whitelist_groups is nil' do
      let(:params) { { slack: { new_whitelist_groups: nil } } }

      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end

      it 'returns all existing groups' do
        expect(service.send(:groups_to_remove)).to eq(%w[1234 5678])
      end
    end

    context 'when new_whitelist_groups is empty array' do
      let(:params) { { slack: { new_whitelist_groups: [] } } }

      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end

      it 'returns all existing groups' do
        expect(service.send(:groups_to_remove)).to eq(%w[1234 5678])
      end
    end

    context 'when new_whitelist_groups is empty string' do
      let(:params) { { slack: { new_whitelist_groups: '' } } }

      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end

      it 'returns all existing groups' do
        expect(service.send(:groups_to_remove)).to eq(%w[1234 5678])
      end
    end

    context 'when some groups are removed' do
      let(:params) { { slack: { new_whitelist_groups: ['1234'] } } }
      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end
      it 'returns only removed groups' do
        expect(service.send(:groups_to_remove)).to eq(['5678'])
      end
    end

    context 'when all groups are kept' do
      let(:params) { { slack: { new_whitelist_groups: %w[1234 5678] } } }

      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end

      it 'returns empty array' do
        expect(service.send(:groups_to_remove)).to be_empty
      end
    end

    context 'when using group_ids parameter' do
      let(:params) { { group_ids: ['1234'] } }

      before do
        allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(%w[1234 5678])
      end

      it 'returns removed groups based on group_ids' do
        expect(service.send(:groups_to_remove)).to eq(['5678'])
      end
    end
  end

  describe '#success?' do
    let(:service) { described_class.new(params: params) }
    let(:params) { { slack: { new_whitelist_groups: new_groups } } }
    let(:new_groups) { ['1234'] }
    let(:delete_groups_service) { instance_double(ServiceBot::Actions::DeleteWhitelistGroups) }
    before do
      allow_any_instance_of(ServiceBot::Actions::WhitelistedGroups).to receive(:group_ids).and_return(existing_groups)
      allow(ServiceBot::Actions::DeleteWhitelistGroups).to receive(:new).and_return(delete_groups_service)
    end

    context 'when no change is needed' do
      context 'when existing groups are blank' do
        let(:existing_groups) { [] }
        it 'returns true' do
          expect(service.success?).to be true
        end
      end

      context 'when no groups need to be removed' do
        let(:existing_groups) { ['1234'] }

        it 'returns true' do
          expect(service.success?).to be true
        end
      end
    end

    context 'when changes are needed' do
      let(:existing_groups) { %w[1234 5678] }
      context 'when delete operation is successful' do
        before do
          allow(delete_groups_service).to receive(:call).and_return(double(success?: true))
        end

        it 'returns true' do
          expect(service.success?).to be true
        end
      end

      context 'when delete operation fails' do
        before do
          allow(delete_groups_service).to receive(:call).and_return(double(success?: false))
        end

        it 'returns false' do
          expect(service.success?).to be false
        end
      end
    end
  end
end
