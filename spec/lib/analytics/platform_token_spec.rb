# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Analytics::PlatformToken do
  describe '.auth' do
    it 'calls the call method on Analytics::PlatformToken instance' do
      allow(Analytics::PlatformToken).to receive(:new).and_return(double('(Analytics::PlatformToken', call: {'response' => { 'authToken' => 'output-token' }}))
      expect(Analytics::PlatformToken.auth).to eq('output-token')
    end
  end

  describe '#call' do
    it 'calls the analytics login endpoint and fetches the authToken' do
      allow(::Freddy::Analytics).to receive(:ai_platform_analytics_token).and_return('ai-platform-analytics-token')
      response_double = double('Response', body: {'response' => { 'authToken' => 'output-token' }})
      allow(VirtualAgent::FreshconnectProxy).to receive(:new).with(
        request_method: :post,
        url: "#{FRESHVISUALS_CONFIG['base_url']}/login",
        headers: {},
        body: {
          appName: WorkspaceStrategies::Helpers::Analytics.fetch('client_name'),
          auth: 'ai-platform-analytics-token'
        },
        handler_type: :analytics
      ).and_return(double('FreshconnectProxy', call: response_double))
      expect(Analytics::PlatformToken.new.call).to eq({'response' => { 'authToken' => 'output-token' }})
    end
  end
end
