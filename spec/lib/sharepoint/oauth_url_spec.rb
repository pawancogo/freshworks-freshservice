# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Sharepoint::OauthUrl do
  describe '#call' do
    it 'returns the oauth url' do
      allow(Account).to receive(:current).and_return(double('Account', id: 1))
      allow(User).to receive(:current).and_return(double('User', id: 1))
      allow(SecureRandom).to receive(:hex).and_return('1234')
      expected_url = "https://login.microsoftonline.com/common/oauth2/v2.0/authorize?client_id=#{SHAREPOINT_CONFIG[:client_id]}&response_type=code&redirect_uri=#{SHAREPOINT_CONFIG[:redirect_uri]}&response_mode=query&scope=#{URI::DEFAULT_PARSER.escape('https://graph.microsoft.com/.default offline_access')}&state=#{1234}&prompt=consent"
      expect(Sharepoint::OauthUrl.new(request: double('request', host: 'suryadavinci')).call).to eq(expected_url)
    end
  end
end
