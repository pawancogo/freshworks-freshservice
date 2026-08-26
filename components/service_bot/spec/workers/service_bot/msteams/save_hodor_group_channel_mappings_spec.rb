# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
RSpec.describe ServiceBot::Msteams::SaveHodorGroupChannelMappings do
  include IntegrationsHelper
  include ServicebotMappingsHelper

  let(:obj) { described_class }
  let(:group_channel_mapper_response) { { '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2' => { 'id' => '7839866231326675117', 'realm_channel_id' => '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2', 'realm_channel_name' => 'Sales West', 'type' => 'PUBLIC', 'group_parent_id' => '2523', 'realm_team_name' => 'U.S. Sales' }, '19:948019510a644f4f9374829a3b0b487e@thread.tacv2' => { 'id' => '7839866231326675118', 'realm_channel_id' => '19:948019510a644f4f9374829a3b0b487e@thread.tacv2', 'realm_channel_name' => 'General', 'type' => 'PUBLIC', 'group_parent_id' => '2523', 'realm_team_name' => 'U.S. Sales' }, '19:c451b5b2fa9548dda5c9719d8ae021b5@thread.tacv2' => { 'id' => '7839866231326675119', 'realm_channel_id' => '19:c451b5b2fa9548dda5c9719d8ae021b5@thread.tacv2', 'realm_channel_name' => 'Sales East', 'type' => 'PUBLIC', 'group_parent_id' => '2523', 'realm_team_name' => 'U.S. Sales' }, '19:18aa926a74024e73bca0fb126c970589@thread.tacv2' => { 'id' => '7839866231326675120', 'realm_channel_id' => '19:18aa926a74024e73bca0fb126c970589@thread.tacv2', 'realm_channel_name' => 'test', 'type' => 'PUBLIC', 'group_parent_id' => '2524', 'realm_team_name' => 'TimeTravelers' }, '19:2b9cc44fba6545e3a4e7f6dcc4a6710f@thread.tacv2' => { 'id' => '7839866231326675121', 'realm_channel_id' => '19:2b9cc44fba6545e3a4e7f6dcc4a6710f@thread.tacv2', 'realm_channel_name' => 'NewPublicChannel', 'type' => 'PUBLIC', 'group_parent_id' => '2524', 'realm_team_name' => 'TimeTravelers' }, '19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2' => { 'id' => '7839866231326675122', 'realm_channel_id' => '19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2', 'realm_channel_name' => 'My testing shubham', 'type' => 'PUBLIC', 'group_parent_id' => '2524', 'realm_team_name' => 'TimeTravelers' }, '19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2' => { 'id' => '7839866231326675124', 'realm_channel_id' => '19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2', 'realm_channel_name' => 'General', 'type' => 'PUBLIC', 'group_parent_id' => '2524', 'realm_team_name' => 'TimeTravelers' }, '19:466bbec07a1948238c9b49419b4444e0@thread.tacv2' => { 'id' => '7839866231326675125', 'realm_channel_id' => '19:466bbec07a1948238c9b49419b4444e0@thread.tacv2', 'realm_channel_name' => 'General', 'type' => 'PUBLIC', 'group_parent_id' => '2525', 'realm_team_name' => 'Digital Initiative Public Relations' } }.with_indifferent_access }
  let(:hodor_group_channel_response) { [{ 'remote_group_id' => '19:Eo1lgQ9rWSfUjGgK9HdjLQPUR7Fnd6LZT_juogDJ8-I1@thread.tacv2', 'local_group_id' => "#{@account.groups.first.id}", 'remote_channel_id' => '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2', 'remote_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c' }, { 'remote_group_id' => '19:Eo1lgQ9rWSfUjGgK9HdjLQPUR7Fnd6LZT_juogDJ8-I1@thread.tacv2', 'local_group_id' => '2', 'remote_channel_id' => '19:2a802f1c8e3a458bb957b75f3615275a@thread.tacv2', 'remote_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c' }, { 'remote_group_id' => '19:c451b5b2fa9548dda5c9719d8ae021b5@thread.tacv2', 'local_group_id' => "#{@account.groups.last.id}", 'remote_channel_id' => '19:c451b5b2fa9548dda5c9719d8ae021b5@thread.tacv2', 'remote_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c' }] }

  describe '#call' do
    before do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(:true)
      input_options = { inputs: { 'app_name' => 'msteams', 'version' => 'V2' } }
      create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'msteams' })
      BaseRedis.srem(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
    end

    context 'when hodor group channels are present' do
      it 'migrates group channels successfully' do
        allow_any_instance_of(ServiceBot::Msteams::CollabGroupChannelsMapper).to receive(:call).and_return(group_channel_mapper_response)
        obj = described_class.new
        allow(obj).to receive(:hodor_group_channels).and_return(hodor_group_channel_response)
        obj.call
        expect(BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)).to be_truthy
        expect(@account.servicebot_mappings.size).to eq(2)
        group_channel_mapping = @account.servicebot_mappings.first
        expect(group_channel_mapping['mappable_id']).to eq(@account.groups.first.id)
        expect(group_channel_mapping['external_group_id']).to eq(7839866231326675117)
        expect(group_channel_mapping['channel']).to eq('msteams')
        expect(group_channel_mapping['additional_settings']).to eq({ 'team_name' => 'U.S. Sales', 'priorities' => [], 'channel_name' => 'Sales West', 'external_group_parent_id' => '2523' })
      end

      it 'calls group parents API and migrates group channels successfully' do
        @account.servicebot_mappings.destroy_all
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:fetch).and_return(group_parents_response)
        allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(team_groups_response)
        obj = described_class.new
        allow(obj).to receive(:hodor_group_channels).and_return(hodor_group_channel_response)
        obj.call
        expect(BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)).to be_truthy
        expect(Account.current.servicebot_mappings.size).to eq(1)
        group_channel_mapping = Account.current.servicebot_mappings.first
        expect(group_channel_mapping['mappable_id']).to eq(@account.groups.first.id)
        expect(group_channel_mapping['external_group_id']).to eq(7839866231326675117)
        expect(group_channel_mapping['channel']).to eq('msteams')
      end
    end

    context 'when hodor remote_channel_id not found in collab group channels' do
      it 'skips migration for the channel_id' do
        allow_any_instance_of(ServiceBot::Msteams::CollabGroupChannelsMapper).to receive(:call).and_return({})
        obj = described_class.new
        allow(obj).to receive(:hodor_group_channels).and_return(hodor_group_channel_response)
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Channel not found in collab group channel api for account/).at_least(:once)
        obj.call
        expect(@account.servicebot_mappings.size).to eq(0)
      end
    end

    context 'when hodor local_group_id not found in freshservice' do
      it 'skips migration for the channel_id' do
        @account.servicebot_mappings.destroy_all
        allow_any_instance_of(ServiceBot::Msteams::CollabGroupChannelsMapper).to receive(:call).and_return(group_channel_mapper_response)
        obj = described_class.new
        allow(obj).to receive(:hodor_group_channels).and_return([{ 'remote_group_id' => '19:Eo1lgQ9rWSfUjGgK9HdjLQPUR7Fnd6LZT_juogDJ8-I1@thread.tacv2', 'local_group_id' => '1234', 'remote_channel_id' => '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2', 'remote_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c' }])
        obj.call
        expect(@account.servicebot_mappings.size).to eq(0)
        expect(BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)).to be_truthy
      end
    end

    context 'when group channel mapping already exist in freshservice' do
      it 'skips migration for the channel_id' do
        create_servicebot_mapping(@account, { channel: :msteams, group_id: 1, external_group_id: 7839866231326675117, additional_settings: {} })
        allow_any_instance_of(ServiceBot::Msteams::CollabGroupChannelsMapper).to receive(:call).and_return(group_channel_mapper_response)
        obj = described_class.new
        allow(obj).to receive(:hodor_group_channels).and_return([{ 'remote_group_id' => '19:Eo1lgQ9rWSfUjGgK9HdjLQPUR7Fnd6LZT_juogDJ8-I1@thread.tacv2', 'local_group_id' => '1', 'remote_channel_id' => '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2', 'remote_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c' }])
        obj.call
      end
    end

    context 'when group mappings not found in hodor for account' do
      it 'skips group channel data migration for account' do
        @account.servicebot_mappings.destroy_all
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
        obj = described_class.new
        expect(obj).to receive(:collab_group_channels).never
        obj.call
        expect(@account.servicebot_mappings.size).to eq(0)
      end
    end

    context 'when account is already migrated' do
      it 'skips group channel data migration for account' do
        BaseRedis.sadd(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
        @account.servicebot_mappings.destroy_all
        obj = described_class.new
        expect(obj).to receive(:hodor_group_channels).never
        obj.call
        expect(@account.servicebot_mappings.size).to eq(0)
      end
    end
  end

  describe '#payload' do
    before(:each) do
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
      allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    end

    let(:tenant_id) { 'abe92291-f109-4e88-9d54-2259bb87bd6c' }
    let!(:installed_app) do
      create_installed_applications({ configs: { inputs: {} }, account_id: @account.id, application_name: 'msteams' })
    end

    before do
      allow_any_instance_of(Account).to receive(:msteams_app).and_return(installed_app)
    end

    it 'builds payload using tenant_id from ServiceBot::Msteams::CurrentTenant configs' do
      current_tenant = instance_double(ServiceBot::Msteams::CurrentTenant, configs: { inputs: { 'tenant_id' => tenant_id } })
      expect(ServiceBot::Msteams::CurrentTenant).to receive(:new).with(tenant_id: tenant_id).and_return(current_tenant)
      mapper = described_class.new(params: { tenant_id: tenant_id })
      payload = mapper.send(:payload)
      expect(payload[:auth_key]).to eq(@account.msteams_app.generate_jwt_token)
      expect(payload[:tenant_id]).to eq(tenant_id)
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: [])
  end

  def team_groups_response
    Faraday::Response.new(status: 200, body: {
      data: { items: [{
                        "id": '7839866231326675117',
                        "realm_channel_id": '19:5b0b385f90f94efca9a4079405d57065@thread.tacv2',
                        "realm_channel_name": 'Sales West',
                        "type": 'PUBLIC'
                      }] } })
  end

  def group_parents_response
    [
      {
        "group_parent_id": '2523',
        "realm_team_id": 'abe92291-f109-4e88-9d54-2259bb87bd6c',
        "realm_team_name": 'U.S. Sales',
        "is_bot_present": true,
      },
      {
        "external_id": 'f965522c-9023-4254-83e2-64400ead77e2',
        "name": 'Sales and Marketing',
        "realm_team_id": 'f965522c-9023-4254-83e2-64400ead77e2',
        "realm_team_name": 'Sales and Marketing',
        "is_bot_present": false,
        "is_archived": false
      }
    ]
  end
end
