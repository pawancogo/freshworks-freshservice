# frozen_string_literal: true

require 'spec_helper'
RSpec.describe IntegrationServices::Services::Freshchannel::ChannelDetails do
  describe '#call' do
    it 'calls fresh channel details api for slack channel type' do
      @account.make_current
      @agent.make_current
      stub_request(:get, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:register_path]}/12345").to_return(status: 200, body: {'name' => 'workspace'}.to_json)
      response = IntegrationServices::Services::Freshchannel::ChannelDetails.new(channel_id: 12345, channel_type: :slack).call
      expect(JSON.parse(response)['name']).to eq('workspace')
    end

    it 'calls fresh channel details api for zoom channel type' do
      @account.make_current
      @agent.make_current
      stub_request(:get, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:register_path]}/12345").to_return(status: 200, body: {'name' => 'workspace'}.to_json)
      response = IntegrationServices::Services::Freshchannel::ChannelDetails.new(channel_id: 12345, channel_type: :zoom).call
      expect(JSON.parse(response)['name']).to eq('workspace')
    end

    it 'calls fresh channel details api for msteams channel type' do
      @account.make_current
      @agent.make_current
      stub_request(:get, "#{FRESHCHANNEL_CONFIG[:base_url]}#{FRESHCHANNEL_CONFIG[:register_path]}/12345").to_return(status: 200, body: {'name' => 'workspace'}.to_json)
      response = IntegrationServices::Services::Freshchannel::ChannelDetails.new(channel_id: 12345, channel_type: :msteams).call
      expect(JSON.parse(response)['name']).to eq('workspace')
    end
  end
end
