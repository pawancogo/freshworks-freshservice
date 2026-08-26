# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Itam::AuthGateway::Device42Core::ProxyService do

  context 'perform' do
    before_all do
      User.first.make_current
    end

    before do
      allow_any_instance_of(ServiceHelpers::Device42ServiceClient).to receive(:make_request).and_return('')
    end

    it 'should make request call' do
      expect_any_instance_of(ServiceHelpers::Device42ServiceClient).to receive(:make_request).once
      described_class.new({ }, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items], :POST).perform
    end

    it 'should generate JWT for device42 client' do
      proxy = described_class.new({ }, Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items], :POST)
      headers = proxy.send(:header)
      type, auth_token = headers['Authorization'].split
      _data, _headers = JWT.decode(auth_token, AuthHelper.singleton_class::SERVICE_CONFIGS[:itam_service])
      expect(type).to eq('Bearer')
      expect do
        JWT.decode(auth_token, AuthHelper.get_service_secret(:itam_service))
      end.not_to raise_error
    end
  end
end
