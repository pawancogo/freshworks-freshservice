# frozen_string_literal: true
require_relative('../../../../../cmdb/spec/spec_helper')

module Cmdb
  RSpec.describe Cmdb::Device42::ProxyController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(ResponseFormatHelper)
    include(JsonPattern)
    include(ControllerTestHelper)
    include TestCaseMethods
    include Cmdb::Device42Helper

    def wrap_cname(params)
      { proxy: params }
    end

    before(:each) do
      setup
    end

    context '#d42 endpoints' do

      let(:mock_certificate) { instance_double(OpenSSL::X509::Certificate) }
      let(:mock_pvt_key) { instance_double(OpenSSL::PKey::RSA) }

      before(:each) do
        allow(OpenSSL::X509::Certificate).to receive(:new).and_return(mock_certificate)
        allow(OpenSSL::PKey::RSA).to receive(:new).and_return(mock_pvt_key)
      end

      describe '#download' do
        it 'should respond with download links of MA and RC along with license key' do
          stub_req_resp_for_downloads_api
          allow(CloudAdapter::Storage).to receive(:read).and_return('dummy certificate')
          get(:download, controller_params({}))
          expect(response).to be_successful
          parsed_resp = JSON.parse(response.body)
          expect(parsed_resp.keys.count).to eq(8)
        end

        it 'should respond with 503 if there is error retrieving the links' do
          stub_req_resp_certificate_issue('downloads')
          allow(CloudAdapter::Storage).to receive(:read).and_return('dummy certificate')
          get(:download, controller_params({}))
          expect(response).not_to be_successful
          expect(response.code).to eq('503')
        end

        it 'should raise error while reading certificate from S3' do
          stub_req_resp_certificate_issue('downloads')
          allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
          MemoizeUntil.clear_now_for(:day, :device42_cert)
          get(:download, controller_params({}))
          expect(response).not_to be_successful
          expect(response.code).to eq('503')
        end

        it 'should respond from cache if the download links is already hit in 24 hours' do
          allow(MemcacheKeys).to receive(:get_from_cache).and_return(nil)
          allow(MemcacheKeys).to receive(:get_from_cache).with(MemcacheKeys.multi_key(:d42_download_urls, @account.id, @agent.id)).and_return({status: 200, body: downloads_api_success_response.to_json})
          get(:download, controller_params({}))
          expect(response).to be_successful
        end
      end

      describe 'get_in_touch' do

        it 'should render 400 if content field is exceeding max limit' do
          post(:get_in_touch, construct_params({ content: 'a' * 3031 }))
          expect(response.code).to eq('400')
          expect(JSON.parse(response.body)['code']).to eq('max_size_reached')
          expect(JSON.parse(response.body)['message']).to eq('max_size_reached')
        end

        it 'should respond with status OK on successful communication to D42' do
          stub_req_resp_for_contact_api
          allow(CloudAdapter::Storage).to receive(:read).and_return('dummy certificate')
          get(:get_in_touch, construct_params({}, {content: 'test'}))
          expect(response).to be_successful
          parsed_resp = JSON.parse(response.body)
          expect(parsed_resp['status']).to eq('ok')
        end

        it 'should respond with status OK on successful communication to D42 when no content is sent' do
          stub_req_resp_for_contact_api
          allow(CloudAdapter::Storage).to receive(:read).and_return('dummy certificate')
          get(:get_in_touch, construct_params({}))
          expect(response).to be_successful
          parsed_resp = JSON.parse(response.body)
          expect(parsed_resp['status']).to eq('ok')
        end

        it 'should respond with 503 if there is error communicating to D42' do
          stub_req_resp_certificate_issue('contact')
          allow(CloudAdapter::Storage).to receive(:read).and_return('dummy certificate')
          get(:get_in_touch, construct_params({}))
          expect(response).not_to be_successful
          expect(response.code).to eq('503')
        end
      end
    end
  end
end
