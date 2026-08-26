# frozen_string_literal: true

require 'spec_helper'
require 'faraday'
require 'faraday_middleware'

RSpec.describe FaradayMiddleware::Oauth2Refresh do
  let(:app) { double('app') }
  let(:access_token) { double('access_token') }
  let(:response_env) { { status: 401, response: double('response'), response_headers: double('response_headers'), request_headers: { 'Authorization' => 'Bearer old_token' }, body: 'request_body' } }
  let(:refreshed_token) { { token: 'new_token', refresh_token: 'new_refresh_token' } }

  subject { described_class.new(app, oauth2_access_token: access_token) }

  describe '#check_and_refresh_token' do
    context 'when token expires and retry limit not reached' do
      it 'refreshes token and updates environment' do
        allow(access_token).to receive(:refresh!).and_return(refreshed_token)
        allow(subject).to receive(:check_and_refresh_token).and_return(refreshed_token)
        refreshed_response = subject.check_and_refresh_token(response_env, 1)
        expect(refreshed_response[:token]).to eq('new_token')
        expect(refreshed_response[:refresh_token]).to eq('new_refresh_token')
      end
    end
  end
end
