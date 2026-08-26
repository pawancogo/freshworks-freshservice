# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Software::SaasDiscoveryController, type: :controller, v2_controller: true do
  include JsonPattern
  include Software::SaasDiscoverySpecHelper

  routes { Software::Engine.routes }
  before { setup }

  def setup
    super
    stub_private_api
    @account.features.saas_app_management.create unless @account.features_included?(:saas_app_management)
  end

  describe 'index' do

    it 'test_index_without_saas_sam' do
      @account.features.saas_app_management.destroy
      @account.reload
      get :index
      assert_response 403
      expect(parse_response(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Cmdb,Saas App Management'))
    ensure
      @account.features.saas_app_management.create
    end

    it 'test_index_with_no_saas_integration_apps' do
      mock_response_body = {'result': {'integrations': [], 'data': [], 'status_count': {}}, 'meta': {}}
      mock_response = Faraday::Response.new(status: 200, body: mock_response_body)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params(version: 'private')
      assert_response 200
      expect(parse_response(response.body)).to match_json_expression(sync_statuses_pattern)
    end

    it 'test_index' do
      sync_status_sample = create_sync_statuses(2)
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params(version: 'private')
      assert_response 200
      response_json = parse_response(response.body)
      response_json['sync_statuses'].each do |status|
        status.delete('error_csv_path')
      end
      assert_equal sync_status_sample[:result][:data].count, response_json['sync_statuses'].count
      expect(response_json).to match_json_expression(sync_statuses_pattern(sync_status_sample))
    end

    it 'test_index_with_filters' do
      sync_status_sample = create_sync_statuses(2)
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params({version: 'private', status: Software::SaasDiscoveryConstants::STATUS_PARAMS.sample, integration: Software::SaasDiscoveryConstants::FO_APP_IDS.sample})
      assert_response 200
      response_json = parse_response(response.body)
      response_json['sync_statuses'].each do |status|
        status.delete('error_csv_path')
      end
      assert_equal sync_status_sample[:result][:data].count, response_json['sync_statuses'].count
      expect(response_json).to match_json_expression(sync_statuses_pattern(sync_status_sample))
    end

    it 'test_index_with_all_success_status' do
      args = {
        cerdential_verification_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:success],
        app_sync_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:success],
        app_user_sync_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:success],
        app_user_usage_sync_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:success],
        overall_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:success]
      }
      sync_status_sample = create_sync_statuses(1, args)
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params({version: 'private'})
      assert_response 200
      response_json = parse_response(response.body)
      response_json['sync_statuses'].each do |status|
        status.delete('error_csv_path')
      end
      assert_equal sync_status_sample[:result][:data].count, response_json['sync_statuses'].count
      expect(response_json).to match_json_expression(sync_statuses_pattern(sync_status_sample))
    end

    it 'test_index_with_error_report_unavailable' do
      args = {
        error_report_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:not_available],
        overall_status: Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete]
      }
      sync_status_sample = create_sync_statuses(1, args)
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params({version: 'private'})
      assert_response 200
      response_json = parse_response(response.body)
      response_json['sync_statuses'].each do |status|
        status.delete('error_csv_path')
      end
      assert_equal sync_status_sample[:result][:data].count, response_json['sync_statuses'].count
      expect(response_json).to match_json_expression(sync_statuses_pattern(sync_status_sample))
    end

    it 'test_index_with_invalid_filter_params' do
      sync_status_sample = create_sync_statuses(2)
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params({version: 'private', integration: 'invalid_value'})
      assert_response 400
      expect(parse_response(response.body)['errors']).to match_json_expression([bad_request_error_pattern('integration', "It should be one of these values: '#{Software::SaasDiscoveryConstants::FO_APP_IDS.join(',')}'", code: :invalid_value)])
    end

    it 'test_index_fo_endpoint_error' do
      allow(HttpProxy::Client).to receive(:request).and_raise(StandardError)
      get :index, controller_params(version: 'private')
      assert_response 500
    end

    it 'test_index_with_empty_response' do # this is for coverage.
      stub_request(:get, 'https://freshservice.stage.freshosr.com/api/v3/account/1/saas/syncstatus').
         to_return(status: 200, body: '', headers: {})
      get :index, controller_params(version: 'private')
      assert_response 500
    end

  end

  describe 'sync_now' do

    it 'test_sync_now' do
      sync_status_sample = create_sync_status
      mock_response = Faraday::Response.new(status: 200, body: sync_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      post :sync_now, construct_params({ integration: sync_status_sample[:result][:data][:integration], config_id: sync_status_sample[:result][:data][:config_id]})
      assert_response 200
      response_json = parse_response(response.body)
      response_json['sync_status'].delete('error_csv_path')
      expect(response_json).to match_json_expression(sync_status_pattern(sync_status_sample))
    end

    it 'test_sync_now_fo_endpoint_error' do
      allow(HttpProxy::Client).to receive(:request).and_raise(StandardError)
      sync_status_sample = create_sync_status
      get :sync_now, construct_params({ integration: sync_status_sample[:result][:data][:integration], config_id: sync_status_sample[:result][:data][:config_id]})
      assert_response 500
    end

    it 'test_sync_now_with_invalid_params' do
      post :sync_now, construct_params({ integration: 'invalid_integration', config_id: 'invalid_config_id'})
      assert_response 400
      expect(parse_response(response.body)['errors']).to match_json_expression([bad_request_error_pattern('integration', "It should be one of these values: '#{Software::SaasDiscoveryConstants::FO_APP_IDS.join(',')}'", code: :invalid_value)])
    end

  end

  describe 'overview' do

    it 'should not render without saas sam feature' do
      @account.features.saas_app_management.destroy
      @account.reload
      get :overview, controller_params(version: 'private')
      assert_response 403
      expect(parse_response(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Cmdb,Saas App Management'))
    ensure
      @account.features.saas_app_management.create
    end

    it 'should render overview' do
      overview_sample = create_sync_overviews(2)
      mock_response = Faraday::Response.new(status: 200, body: overview_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :overview, controller_params(version: 'private')
      assert_response 200
      response_json = parse_response(response.body)
      assert_equal overview_sample[:result][:data].count, response_json['overview'].count / 2
      expect(response_json).to match_json_expression(overview_pattern(overview_sample))
    end

    it 'should render empty response if there is no integration installed' do
      overview_sample = create_sync_overviews(0)
      mock_response = Faraday::Response.new(status: 200, body: overview_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :overview, controller_params(version: 'private')
      assert_response 200
      response_json = parse_response(response.body)
      expect(response_json).to match_json_expression(overview_pattern(overview_sample))
    end

    it 'should throw 500 if any unexpected error while getting overview' do
      allow(HttpProxy::Client).to receive(:request).and_raise(StandardError)
      get :overview, controller_params(version: 'private')
      assert_response 500
    end

  end

end
