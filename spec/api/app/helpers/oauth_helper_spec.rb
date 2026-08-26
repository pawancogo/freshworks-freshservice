# frozen_string_literal: true

require 'rails_helper'
require 'oauth2'

RSpec.describe OauthHelper do
  let(:cred_obj) do
    {
      grant_type: 2,
      req_type: 1,
      app_name: '...',
      token_url: 'https://api.cloud.com/cctrustoauth2/Test/tokens/clients',
      client_id: 'c675b084-b9e3-4610-9cbe-316f96be2912',
      client_secret: 'PlptoXGZc1XY-ODkakzxpg==',
      scope: 'read write'
    }
  end
  let(:request_type) { 1 }

  subject { described_class.new(cred_obj, request_type) }

  let(:zoom_cred_obj) do
    {
      grant_type: 2,
      req_type: 1,
      app_name: '...',
      token_url: 'https://zoom.com/auth/Test/tokens/clients',
      client_id: 'c_id',
      client_secret: 'c_srt',
      scope: 'read write'
    }
  end

  let(:zoom_subject) { described_class.new(zoom_cred_obj, request_type) }

  let(:invalid_cred_obj) do
    {
      grant_type: 2,
      req_type: 1,
      app_name: '...',
      token_url: '',
      client_id: 'c_id',
      client_secret: 'c_srt',
      scope: 'read write'
    }
  end

  let(:invalid_subject) { described_class.new(invalid_cred_obj, request_type) }

  let(:instance) { OauthHelper.new(invalid_cred_obj, request_type) }

  describe '#initialize' do
    it 'sets client_id and client_secret' do
      expect(subject.client_id).to eq(cred_obj[:client_id])
      expect(subject.client_secret).to eq(cred_obj[:client_secret])
    end

    it 'creates an OAuth2 client with the correct options' do
      expect(subject.oauth2_client).to be_a(OAuth2::Client)
      expect(subject.oauth2_client.id).to eq(cred_obj[:client_id])
      expect(subject.oauth2_client.secret).to eq(cred_obj[:client_secret])
    end

    context 'auth_scheme in client_options when request_type is request_header' do
      it 'sets client_options[:auth_scheme] to :basic_auth when er_oauth_header_fix? is enabled' do
        allow_any_instance_of(Account).to receive(:er_oauth_header_fix?).and_return(true)
        expect(subject.client_options[:auth_scheme]).to eq(:basic_auth)
      end

      it 'does not set client_options[:auth_scheme] when er_oauth_header_fix? is disabled' do
        allow_any_instance_of(Account).to receive(:er_oauth_header_fix?).and_return(false)
        expect(subject.client_options).not_to have_key(:auth_scheme)
      end
    end
  end

  describe '#grant_client_credential' do
    let(:mock_token_response) { double('OAuth2::AccessToken', token: 'mock_access_token', to_hash: { token: 'mock_access_token' }) }

    before do
      allow_any_instance_of(subject.oauth2_client.client_credentials.class).to receive(:get_token).and_return(mock_token_response)
    end

    it 'fetches token successfully' do
      expect(subject.grant_client_credential).to eq({ data: mock_token_response.to_hash, type: 2, status_code: 200 })
    end

    it 'handles token fetch failure' do
      allow_any_instance_of(subject.oauth2_client.client_credentials.class).to receive(:get_token).and_return(nil)
      expect(subject.grant_client_credential).to eq({ type: 2, data: {}, success: false, status_code: 400 })
    end
  end

  describe '#grant_client_credential with error' do
    it 'handles token fetch failure with an exception' do
      allow_any_instance_of(subject.oauth2_client.client_credentials.class).to receive(:get_token).and_raise(StandardError.new('OAuth2 token retrieval failed'))

      expect { subject.grant_client_credential }.not_to raise_error
    end
  end

  describe '#initialize - zoom' do
    it 'sets client_id and client_secret - zoom' do
      expect(zoom_subject.client_id).to eq(zoom_cred_obj[:client_id])
      expect(zoom_subject.client_secret).to eq(zoom_cred_obj[:client_secret])
    end

    it 'creates an OAuth2 client with the correct options - zoom' do
      expect(zoom_subject.oauth2_client).to be_a(OAuth2::Client)
      expect(zoom_subject.oauth2_client.id).to eq(zoom_cred_obj[:client_id])
      expect(zoom_subject.oauth2_client.secret).to eq(zoom_cred_obj[:client_secret])
    end
  end

  describe '#grant_client_credential with error - zoom' do
    it 'handles token fetch failure with an exception - zoom' do
      allow_any_instance_of(zoom_subject.oauth2_client.client_credentials.class).to receive(:get_token).and_raise(StandardError.new('OAuth2 token retrieval failed'))

      expect { zoom_subject.grant_client_credential }.not_to raise_error
    end
  end

  describe '#grant_client_credential with empty token_url' do
    it 'handles token fetch failure with an exception - empty token url' do
      allow_any_instance_of(invalid_subject.oauth2_client.client_credentials.class).to receive(:get_token).and_raise(StandardError.new('OAuth2 token retrieval failed'))

      expect { invalid_subject.grant_client_credential }.not_to raise_error
    end

    it 'empty token url should return empty array' do
      expect(instance.send(:additional_exclude_keys, nil)).to eq([])
    end
  end

  it 'should try getting token with client credentials with specification compliant options on failure' do
    co1 = {grant_type: 2, req_type: 2, app_name: '...', token_url: 'https://accounts.accesscontrol.windows.net',
      client_id: Faker::Lorem.characters(number: 30), client_secret: Faker::Lorem.characters(number: 30)}
    co2 = co1.dup
    co2[:token_url] = 'https://hana.ondemand.com'
    _ = described_class.new(co1, 1)
    test_instance2 = described_class.new(co2, 2)
    cc_instance = test_instance2.oauth2_client.client_credentials

    res = nil
    expect(test_instance2).to receive(:get_token).exactly(3).times.and_raise(StandardError)
    expect do
      res = test_instance2.grant_client_credential
    end.not_to raise_error
    expect(res).to be_present
    expect(res[:status_code]).to eq(400)
    expect(cc_instance.equal?(test_instance2.oauth2_client.client_credentials)).not_to be_truthy
  end
end
