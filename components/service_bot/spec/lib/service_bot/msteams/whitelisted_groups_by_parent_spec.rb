# frozen_string_literal: true
require 'spec_helper'
require 'rails_helper'

RSpec.describe ServiceBot::Msteams::WhitelistedGroupsByParent, type: :unit do
  let(:workspace_id) { 'tenant-1' }

  def faraday_response(status:, body:)
    Faraday::Response.new(status: status, body: body)
  end

  def whitelist_action_double(response)
    instance_double(ServiceBot::Actions::WhitelistedGroups, call: response)
  end

  def items_payload(items)
    { 'api_version' => '1.0', 'data' => { 'items' => items } }.with_indifferent_access
  end

  describe '#call' do
    let(:items) do
      [
        {
          id: '7839866231326865766',
          realm_channel_id: '19:abc1@thread.tacv2',
          realm_channel_name: 'test1_feb_23',
          is_bot_present: true,
          is_whitelisted: true,
          group_parent: { id: '18887', name: 'freshttlnew' }
        },
        {
          id: '7839866231326865767',
          realm_channel_id: '19:abc2@thread.tacv2',
          realm_channel_name: 'sunnytestcollab',
          is_bot_present: true,
          is_whitelisted: true,
          group_parent: { id: '18887', name: 'freshttlnew' }
        },
        {
          id: '7839866231326865768',
          realm_channel_id: '19:abc3@thread.tacv2',
          realm_channel_name: 'testchannel2',
          is_bot_present: true,
          is_whitelisted: false,
          group_parent: { id: '18887', name: 'freshttlnew' }
        },
        {
          id: '7839866231326865786',
          realm_channel_id: '19:abc4@thread.tacv2',
          realm_channel_name: 'krishnajha',
          is_bot_present: true,
          is_whitelisted: true,
          group_parent: { id: '18889', name: 'freshttltest' }
        },
        {
          id: '7839866231326865900',
          realm_channel_id: '19:abc5@thread.tacv2',
          realm_channel_name: 'bot-removed-channel',
          is_bot_present: false,
          is_whitelisted: true,
          group_parent: { id: '18889', name: 'freshttltest' }
        },
        {
          id: '7839866231326865901',
          realm_channel_id: '19:abc6@thread.tacv2',
          realm_channel_name: 'orphan-no-parent',
          is_bot_present: true,
          is_whitelisted: true,
          group_parent: nil
        }
      ]
    end

    before do
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .and_return(whitelist_action_double(
          faraday_response(status: 200, body: items_payload(items))
        ))
    end

    subject(:result) { described_class.new(workspace_id: workspace_id).call }

    it 'groups channels by group_parent.id and reshapes the response' do
      service = described_class.new(workspace_id: workspace_id)
      allow(service).to receive(:channels).and_return(
        [
          { 'id' => '7839866231326865766', 'name' => 'test1_feb_23', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '18887', 'name' => 'freshttlnew' } },
          { 'id' => '7839866231326865767', 'name' => 'sunnytestcollab', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '18887', 'name' => 'freshttlnew' } },
          { 'id' => '7839866231326865768', 'name' => 'testchannel2', 'is_bot_present' => true, 'is_whitelisted' => false, 'group_parent' => { 'id' => '18887', 'name' => 'freshttlnew' } },
          { 'id' => '7839866231326865786', 'name' => 'krishnajha', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '18889', 'name' => 'freshttltest' } },
          { 'id' => '7839866231326865900', 'name' => 'bot-removed-channel', 'is_bot_present' => false, 'is_whitelisted' => true, 'group_parent' => { 'id' => '18889', 'name' => 'freshttltest' } },
          { 'id' => '7839866231326865901', 'name' => 'orphan-no-parent', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => nil }
        ]
      )
      result = service.call

      expect(result.size).to eq(2)

      first_parent = result.find { |p| p[:id] == '18887' }
      second_parent = result.find { |p| p[:id] == '18889' }
      first_channels = first_parent[:channels].map(&:with_indifferent_access)
      second_channels = second_parent[:channels].map(&:with_indifferent_access)

      expect(first_parent).to include(
        id: '18887',
        name: 'freshttlnew',
        whitelisted_count: 2
      )
      expect(first_channels.map { |c| c[:name] })
        .to match_array(%w[test1_feb_23 sunnytestcollab testchannel2])

      expect(second_parent).to include(
        id: '18889',
        name: 'freshttltest',
        whitelisted_count: 1
      )
      expect(second_channels.map { |c| c[:name] }).to eq(['krishnajha'])
    end

    it 'sets is_whitelisted and is_bot_present flags per channel' do
      service = described_class.new(workspace_id: workspace_id)
      allow(service).to receive(:channels).and_return(
        [
          { 'id' => '1', 'name' => 'test1_feb_23', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '18887', 'name' => 'freshttlnew' } },
          { 'id' => '2', 'name' => 'testchannel2', 'is_bot_present' => true, 'is_whitelisted' => false, 'group_parent' => { 'id' => '18887', 'name' => 'freshttlnew' } }
        ]
      )
      result = service.call

      first_parent = result.find { |p| p[:id] == '18887' }
      channels = first_parent[:channels].map(&:with_indifferent_access)
      not_whitelisted = channels.find { |c| c[:name] == 'testchannel2' }
      whitelisted = channels.find { |c| c[:name] == 'test1_feb_23' }

      expect(whitelisted).to include(is_whitelisted: true, is_bot_present: true)
      expect(not_whitelisted).to include(is_whitelisted: false, is_bot_present: true)
    end

    it 'excludes channels where is_bot_present is false' do
      flat_channels = result.flat_map { |p| p[:channels] }
      expect(flat_channels.map { |c| c['name'] }).not_to include('bot-removed-channel')
    end

    it 'drops channels missing a group_parent.id' do
      flat_channels = result.flat_map { |p| p[:channels] }
      expect(flat_channels.map { |c| c['name'] }).not_to include('orphan-no-parent')
    end

    it 'drops channels when group_parent id is blank even if bot is present' do
      service = described_class.new(workspace_id: workspace_id)
      allow(service).to receive(:channels).and_return(
        [
          { 'id' => '10', 'name' => 'valid', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '500', 'name' => 'Team A' } },
          { 'id' => '11', 'name' => 'blank-parent-id', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '', 'name' => 'Team A' } }
        ]
      )

      grouped = service.call
      channels = grouped.flat_map { |parent| parent[:channels] }.map { |channel| channel['name'] }
      expect(channels).to eq(['valid'])
    end

    it 'returns ids as strings' do
      flat_channels = result.flat_map { |p| p[:channels] }
      expect(result.map { |p| p[:id] }).to all(be_a(String))
      expect(flat_channels.map { |c| c['id'] }).to all(be_a(String))
    end

    it 'groups channels by group_parent hash and computes counts from string-key payloads' do
      service = described_class.new(workspace_id: workspace_id)
      allow(service).to receive(:channels).and_return(
        [
          { 'id' => '10', 'name' => 'general', 'is_bot_present' => true, 'is_whitelisted' => true, 'group_parent' => { 'id' => '500', 'name' => 'Team A' } },
          { 'id' => '11', 'name' => 'dev', 'is_bot_present' => true, 'is_whitelisted' => false, 'group_parent' => { 'id' => '500', 'name' => 'Team A' } }
        ]
      )

      grouped = service.call
      expect(grouped).to eq(
        [
          {
            id: '500',
            name: 'Team A',
            whitelisted_count: 1,
            channels: [
              { 'id' => '10', 'name' => 'general', 'is_whitelisted' => true, 'is_bot_present' => true },
              { 'id' => '11', 'name' => 'dev', 'is_whitelisted' => false, 'is_bot_present' => true }
            ]
          }
        ]
      )
    end

    it 'passes through channel objects that are not plain Hashes (e.g. strong params)' do
      service = described_class.new(workspace_id: workspace_id)
      channel = ActionController::Parameters.new(
        'id' => '99',
        'name' => 'from-params',
        'is_bot_present' => true,
        'is_whitelisted' => true,
        'group_parent' => { 'id' => '700', 'name' => 'Team Params' }
      )
      allow(service).to receive(:channels).and_return([channel])

      grouped = service.call

      expect(grouped.size).to eq(1)
      expect(grouped.first[:id]).to eq('700')
      expect(grouped.first[:channels].first['name']).to eq('from-params')
    end
  end

  describe '#call when freshconnect call is unsuccessful' do
    it 'returns an empty list' do
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .and_return(whitelist_action_double(faraday_response(status: 500, body: nil)))

      expect(described_class.new(workspace_id: workspace_id).call).to eq([])
    end
  end

  describe '#call when freshconnect returns no items' do
    it 'returns an empty list' do
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .and_return(whitelist_action_double(
          faraday_response(status: 200, body: items_payload([]))
        ))

      expect(described_class.new(workspace_id: workspace_id).call).to eq([])
    end
  end

  describe 'workspace_id handling' do
    def fc_response(items:, success: true)
      double('FcResponse', success?: success, body: items_payload(items))
    end

    it 'prefers a workspace-scoped whitelist read' do
      double_action = whitelist_action_double(
        fc_response(items: [])
      )
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new).and_return(double_action)

      described_class.new(workspace_id: 'custom-tenant').call

      expect(ServiceBot::Actions::WhitelistedGroups)
        .to have_received(:new).with({ channel_type: 'ms_teams', workspace_id: 'custom-tenant' })
    end

    it 'falls back to unscoped read when workspace-scoped response is empty' do
      scoped_action = whitelist_action_double(
        fc_response(items: [])
      )
      legacy_action = whitelist_action_double(
        fc_response(items: [
          {
            id: '7839866231326865766',
            realm_channel_id: '19:abc1@thread.tacv2',
            realm_channel_name: 'test1_feb_23',
            is_bot_present: true,
            is_whitelisted: true,
            group_parent: { id: '18887', name: 'freshttlnew' }
          }
        ])
      )
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .with({ channel_type: 'ms_teams', workspace_id: 'custom-tenant' })
        .and_return(scoped_action)
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .with({ channel_type: 'ms_teams' })
        .and_return(legacy_action)

      result = described_class.new(workspace_id: 'custom-tenant').call

      expect(result.size).to eq(1)
      expect(result.first[:id]).to eq('18887')
      expect(result.first[:whitelisted_count]).to eq(1)
      expect(result.first[:channels].first['name']).to eq('test1_feb_23')
    end

    it 'returns [] when fallback unscoped read fails' do
      scoped_action = whitelist_action_double(
        fc_response(items: [])
      )
      legacy_action = whitelist_action_double(
        fc_response(items: [], success: false)
      )
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .with({ channel_type: 'ms_teams', workspace_id: 'custom-tenant' })
        .and_return(scoped_action)
      allow(ServiceBot::Actions::WhitelistedGroups).to receive(:new)
        .with({ channel_type: 'ms_teams' })
        .and_return(legacy_action)

      expect(described_class.new(workspace_id: 'custom-tenant').call).to eq([])
    end
  end
end
