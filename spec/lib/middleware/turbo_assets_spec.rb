# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Middleware::TurboAssets do
  let(:app) { ->(_env) { [200, { 'Content-Type' => 'text/html' }, ['OK']] } }
  let(:middleware) { described_class.new(app) }
  let(:env) { { 'REQUEST_PATH' => request_path, 'HTTP_IF_NONE_MATCH' => etag_header } }
  let(:etag_header) { nil }
  let(:request_path) { '/assets/example.js' }

  context 'when request is for an asset' do
    let(:digest) do
      Faker::Alphanumeric.alphanumeric(number: 16)
    end

    before do
      asset = instance_double("Sprockets::Asset", digest: digest)
      allow(Rails.application.assets).to receive(:find_asset).with('example.js').and_return(asset)
    end

    context 'when If-None-Match header matches asset digest' do
      let(:etag_header) { digest }

      it 'returns 304 Not Modified' do
        status, headers, body = middleware.call(env)
        expect(status).to eq(304)
        expect(headers).to eq({})
        expect(body).to eq([])
      end
    end

    context 'when If-None-Match header does not match asset digest' do
      let(:etag_header) { Faker::Alphanumeric.alphanumeric(number: 16) }

      it 'calls the next middleware and sets no-cache' do
        status, headers, body = middleware.call(env)
        expect(status).to eq(200)
        expect(headers['Cache-Control']).to eq('no-cache')
        expect(body).to eq(['OK'])
      end
    end

    context 'when If-None-Match header is missing' do
      let(:etag_header) { nil }

      it 'calls the next middleware and sets no-cache' do
        status, headers, body = middleware.call(env)
        expect(status).to eq(200)
        expect(headers['Cache-Control']).to eq('no-cache')
        expect(body).to eq(['OK'])
      end
    end
  end

  context 'when request is not for an asset' do
    let(:request_path) { '/non-asset' }

    it 'calls the next middleware without modifying headers' do
      status, headers, body = middleware.call(env)
      expect(status).to eq(200)
      expect(headers).not_to have_key('Cache-Control')
      expect(body).to eq(['OK'])
    end
  end
end
