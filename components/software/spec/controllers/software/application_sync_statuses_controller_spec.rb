# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')
require Rails.root.join('spec/support/users_helper.rb')

RSpec.describe Software::ApplicationSyncStatusesController, type: :controller, v2_controller: true do
  routes { Software::Engine.routes }
  include(Software::ApplicationsTestHelper)
  include(Software::ApplicationUsersTestHelper)
  include Software::SaasDiscoverySpecHelper
  include(JsonPattern)
  include RolesHelper
  include UsersHelper

  before(:each) { setup }

  def setup
    super
    stub_private_api
    @account.features.cmdb.create unless @account.features_included?(:cmdb)
    @account.features.saas_app_management.create unless @account.features_included?(:saas_app_management)
  end

  describe 'index' do
    it 'should not render without saas sam feature for sync_status index' do
      @account.features.saas_app_management.destroy
      @account.reload
      get :index, controller_params(version: 'private')
      assert_response 403
      expect(parse_response(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Cmdb,Saas App Management'))
    end

    it 'should render sync status for the given application ids' do
      software_status_sample = create_software_statuses(2)
      mock_response = Faraday::Response.new(status: 200, body: software_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :index, controller_params({ ids: software_status_sample[:result][:data].map { |status| status[:application_id] } })
      assert_response 200
      response_json = parse_response(response.body)
      assert_equal software_status_sample[:result][:data].count, response_json['application_sync_statuses'].count
      expect(response_json).to match_json_expression(software_status_pattern(software_status_sample))
    end

    it 'should not render with invalid params' do
      get :index, controller_params({ invalid_field: 'invalid_value' })
      assert_response 400
      expect(parse_response(response.body)['errors']).to match_json_expression([bad_request_error_pattern('invalid_field', :invalid_field)])
    end

    it 'should not render without ids field' do
      get :index, controller_params
      assert_response 400
      expect(parse_response(response.body)['errors']).to match_json_expression([bad_request_error_pattern(:ids, :missing_field)])
    end

    it 'should not render when more values received for ids than allowed' do
      ids = (1..(Software::ApplicationConstants::MAX_SYNC_STATUS_ITEMS + 1)).to_a
      get :index, controller_params({ ids: ids })
      assert_response 400
      match_json(code: 'max_application_sync_status', message: "Atmost 50 Application's sync status can only be fetched")
    end
  end

  describe 'show' do

    it 'should not render without saas sam feature for sync_status_show' do
      @account.reload.features.saas_app_management.destroy
      @account.reload
      get :show, controller_params({ version: 'private', id: 1 })
      assert_response 403
      expect(parse_response(response.body)).to match_json_expression(request_error_pattern('require_feature', feature: 'Cmdb,Saas App Management'))
    end

    it 'should render sync status for the given application id' do
      software_status_sample = create_software_statuses
      mock_response = Faraday::Response.new(status: 200, body: software_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      get :show, controller_params({ id: software_status_sample[:result][:data][0][:application_id] })
      assert_response 200
      response_json = parse_response(response.body)
      expect(response_json).to match_json_expression(software_status_show_pattern(software_status_sample))
    end

    it 'should render non-sync status for non-saas application id' do
      software_status_sample = create_software_statuses
      software_status_sample[:result][:data] = []
      mock_response = Faraday::Response.new(status: 200, body: software_status_sample)
      allow(HttpProxy::Client).to receive(:request).and_return(mock_response)
      app_id = Faker::Number.number(digits: 5)
      get :show, controller_params({ id: app_id })
      assert_response 200
      response_json = parse_response(response.body)
      software_status_sample[:result][:data] << { application_id: app_id.to_i }
      expect(response_json).to match_json_expression(software_status_show_pattern(software_status_sample))
    end
  end
end
