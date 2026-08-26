# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FcsProxy, type: :unit do
  let(:url) { 'https://fcs.service.local/convert' }
  let(:request_method) { 'post' }
  let(:from_format) { 'docx' }
  let(:to_format) { 'pdf' }
  let(:file_path) { Rails.root.join('spec/fixtures/files/sample_text_word.docx').to_s }
  let(:file_url) { 'https://some.bucket/sample.docx' }
  let(:upload_url) { 'https://s3.presigned.upload' }
  let(:output_file_name) { 'converted.pdf' }

  let(:account) do
    instance_double(
      'Account',
      id: 123,
      full_domain: 'test.freshservice.com',
      organisation: double(id: 456)
    )
  end

  let(:fake_response) { double('Faraday::Response', status: 200, body: 'OK') }

  before do
    stub_const('FCSProxy::RSA_PRIVATE_KEY', OpenSSL::PKey::RSA.generate(2048))
    stub_const('FCS_CONFIG', { fcs_kid: 'kid123' })
    allow(Account).to receive(:current).and_return(account)
    allow(AuthHelper).to receive(:token_expiry_time).and_return(300)

    allow(JWT).to receive(:encode).and_return('mock.jwt.token')
    allow(Rails.logger).to receive(:info)

    connection = instance_double(Faraday::Connection)
    allow(Faraday).to receive(:new).and_return(connection)
    allow(connection).to receive(:send).with(:post, url).and_return(fake_response)
  end

  describe '#initialize' do
    it 'raises error if both file_path and file_url are provided' do
      expect do
        described_class.new(url: url, request_method: request_method, from_format: from_format,
                            to_format: to_format, file_path: file_path, file_url: file_url)
      end.to raise_error(ArgumentError)
    end

    it 'raises error if neither file_path nor file_url is provided' do
      expect do
        described_class.new(url: url, request_method: request_method, from_format: from_format,
                            to_format: to_format)
      end.to raise_error(ArgumentError)
    end

    it 'raises error if presigned_upload_url is given but output_file_name is missing' do
      expect do
        described_class.new(url: url, request_method: request_method, from_format: from_format,
                            to_format: to_format, file_path: file_path, presigned_upload_url: upload_url)
      end.to raise_error(ArgumentError)
    end
  end

  describe '#perform_request' do
    let(:proxy) do
      described_class.new(
        url: url,
        request_method: request_method,
        from_format: from_format,
        to_format: to_format,
        file_path: file_path,
        presigned_upload_url: upload_url,
        output_file_name: output_file_name
      )
    end

    let(:fake_response) { double('Faraday::Response', status: 200, body: 'OK') }
    let(:mock_connection) { instance_double(Faraday::Connection) }

    before do
      allow(Faraday).to receive(:new).and_return(mock_connection)

      allow(mock_connection).to receive(:send).with(:post, url) do |&block|
        # simulate request block execution to assign headers and body
        fake_request = double('request')
        allow(fake_request).to receive(:headers=)
        allow(fake_request).to receive(:body=)
        block.call(fake_request) if block
        fake_response
      end

      allow(Rails.logger).to receive(:info)
    end

    it 'sends the correct request with file_path' do
      response = proxy.perform_request
      expect(response.status).to eq(200)
      expect(response.body).to eq('OK')
    end

    it 'logs request and response' do
      expect(Rails.logger).to receive(:info).at_least(:once)
      proxy.perform_request
    end
  end

  describe '#default_headers' do
    it 'generates headers with JWT token and client info' do
      proxy = described_class.new(
        url: url,
        request_method: request_method,
        from_format: from_format,
        to_format: to_format,
        file_path: file_path
      )
      headers = proxy.send(:default_headers)

      expect(headers['x-fwi-client-id']).to eq('freshservice')
      expect(headers['x-fwi-client-token']).to match(/^Bearer /)
      expect(headers['kid']).to eq('authz1')
    end
  end

  describe '#mime_type' do
    subject(:proxy) do
      described_class.new(
        url: url,
        request_method: request_method,
        from_format: from_format,
        to_format: to_format,
        file_path: file_path
      )
    end

    it 'returns correct mime type for docx' do
      expect(proxy.send(:mime_type, 'test.docx')).to eq('application/vnd.openxmlformats-officedocument.wordprocessingml.document')
    end

    it 'returns octet-stream for unknown types' do
      expect(proxy.send(:mime_type, 'test.unknown')).to eq('application/octet-stream')
    end
  end
end
