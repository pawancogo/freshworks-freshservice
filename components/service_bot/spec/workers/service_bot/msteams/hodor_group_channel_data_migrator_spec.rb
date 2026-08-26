# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Msteams::HodorGroupChannelDataMigrator do
  include IntegrationsHelper

  let(:obj) { described_class }

  describe '#call' do
    context 'when msteams installed version is V2' do
      before do
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
        input_options = { inputs: { 'app_name' => 'msteams', 'version' => 'V2' } }
        create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
      end

      context 'when account ids are present in args' do
        it 'calls SaveHodorGroupChannelMappings handler' do
          expect_any_instance_of(ServiceBot::Msteams::SaveHodorGroupChannelMappings).to receive(:call).once
          args = { account_ids: [@account.id] }
          described_class.new(args).call
        end
      end

      context 'when account ids are not provided in args' do
        it 'calls SaveHodorGroupChannelMappings handler' do
          allow_any_instance_of(ServiceBot::Msteams::SaveHodorGroupChannelMappings).to receive(:call).at_least(:once)
          described_class.new({}).call
        end
      end
    end

    context 'when msteams installed version is V1' do
      before do
        allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
        allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
        input_options = { inputs: { 'app_name' => 'msteams' } }
        create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
      end

      context 'when account ids are present in args' do
        it 'calls group channel data migration for v1 accounts' do
          expect_any_instance_of(ServiceBot::Msteams::SaveHodorGroupChannelMappings).to receive(:call).once
          args = { account_ids: [@account.id] }
          described_class.new(args).call
        end
      end

      context 'when account ids are not provided in args' do
        it 'skips group channel data migration for v1 accounts' do
          expect_any_instance_of(ServiceBot::Msteams::SaveHodorGroupChannelMappings).to receive(:call).never
          described_class.new({}).call
        end
      end
    end
  end
end
