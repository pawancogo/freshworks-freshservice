# frozen_string_literal: true

require_relative('../../../../spec_helper')
RSpec.describe Asset::Channel::Device42::MainApplianceController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }
  include(ResponseFormatHelper)
  include(JsonPattern)
  include(ControllerTestHelper)
  include(Asset::MainApplianceHelper)

  before_all do
    secret = Psych.load_file(
      Rails.root.join('config/service_configs.yml')
    )[Rails.env]['service_configs']['device_42']
    body = {
      iss: 'device_42',
      iat: (Time.now.utc.to_f * 1000).to_i,
      exp: ((Time.now.utc + 7.days).to_f * 1000).to_i,
      aud: 'Freshservice'
    }
    @token = JWT.encode(body, secret)
  end

  before(:each) do
    setup
    request.headers['Authorization'] = "Token #{@token}"
  end

  context 'success scenarios' do
    after(:each) do
      # Clean up if necessary
    end

    it('should store the device42 job creation urls in the configs table') do
      post(:register, construct_insert_record)
      assert_response(201)
      discovery_config_data = Config.send(:get_from_cache, :device42_discovery)
      endpoint_exists = discovery_config_data.config.key?(:device42_endpoint)
      discovery_jobs_exists = discovery_config_data.config.key?(:discovery_jobs)
      expect(endpoint_exists).to be_eql(true)
      expect(discovery_jobs_exists).to be_eql(true)
      expect(discovery_config_data.config[:device42_endpoint]).to_not(be_nil)
      expect(discovery_config_data.config[:discovery_jobs]).to_not(be_nil)
    end

    it('should store the device42 job creation urls in the configs table with main appliance IP address of type IPv6') do
      post(:register, construct_request_with_ma_ipv6)
      assert_response(201)
      discovery_config_data = Config.send(:get_from_cache, :device42_discovery)
      extracted_ip = discovery_config_data.config[:device42_endpoint].sub(%r{https?://}, '')
      expect(discovery_config_data.config[:device42_endpoint]).to_not(be_nil)
      expect(discovery_config_data.config[:discovery_jobs]).to_not(be_nil)
      expect(IPAddr.new(extracted_ip).ipv6?).to be_eql(true)
    end
  end

  context 'update scenario' do
    before(:each) do
      post(:register, construct_insert_record) # Create the record
    end

    it('should update the device42 job creation urls in the configs table') do
      updated_record = construct_update_record
      updated_device42_endpoint = updated_record[:params][:configuration][:device42_endpoint]
      updated_discovery_job_endpoints = updated_record[:params][:configuration][:discovery_jobs]

      post(:register, updated_record) # Updates the record
      assert_response(200)
      discovery_config_data = Config.send(:get_from_cache, :device42_discovery)
      expect(discovery_config_data.config[:device42_endpoint]).to be_eql(updated_device42_endpoint)
      expect(discovery_config_data.config[:discovery_jobs].deep_symbolize_keys).to be_eql(updated_discovery_job_endpoints)
    end
  end

  context 'failure scenarios' do
    it('should return internal server error if request payload is empty') do
      begin
        post(:register, construct_empty_request)
      rescue => e
        expect(e.message).to be_eql('param is missing or the value is empty: configuration')
      end
    end

    it('should return bad request if request payload contains invalid key instead of configuration') do
      begin
        post(:register, construct_request_with_incorrect_key)
      rescue => e
        expect(e.message).to be_eql('param is missing or the value is empty: configuration')
      end
    end

    it('should return bad request specifying missing request paramters if configuration is an empty hash') do
      begin
        post(:register, construct_request_with_absent_config)
      rescue => e
        expect(e.message).to be_eql('param is missing or the value is empty: configuration')
      end
    end

    it('should return bad request if main appliance IP address is absent from request') do
      post(:register, construct_request_with_absent_ma_ip)
      expected_response = JSON.parse("{\"description\":\"Validation failed\",\"errors\":[{\"field\":\"device42_endpoint\",\"message\":\"'device42_endpoint' is missing or empty\",\"code\":\"invalid_value\"}]}")
      assert_response(400)
      expect(response.message).to be_eql('Bad Request')
      expect(JSON.parse(response.body)).to be_eql(expected_response)
    end

    it('should return bad request if main appliance discovery job endpoints are absent from request') do
      post(:register, construct_request_with_absent_discovery_jobs)
      expected_response = JSON.parse("{\"description\":\"Validation failed\",\"errors\":[{\"field\":\"discovery_jobs\",\"message\":\"'discovery_jobs' is missing or empty\",\"code\":\"invalid_value\"}]}")
      assert_response(400)
      expect(response.message).to be_eql('Bad Request')
      expect(JSON.parse(response.body)).to be_eql(expected_response)
    end

    it('should return bad request if main appliance discovery job endpoint route is empty in the request') do
      post(:register, construct_request_with_absent_route)
      expected_response = JSON.parse("{\"description\":\"Validation failed\",\"errors\":[{\"field\":\"database\",\"message\":\"'database' in 'discovery_jobs' is empty\",\"code\":\"invalid_value\"}]}")
      assert_response(400)
      expect(response.message).to be_eql('Bad Request')
      expect(JSON.parse(response.body)).to be_eql(expected_response)
    end

    it('should handle exceptions when saving D42 configuration') do
      allow_any_instance_of(Asset::Channel::Device42::MainApplianceController).to receive(:insert).and_raise(ActiveRecord::ConnectionNotEstablished)
      post(:register, construct_insert_record)
      expected_response = JSON.parse('{"message":"We\'re sorry, but something went wrong."}')
      assert_response(500)
      expect(JSON.parse(response.body)).to be_eql(expected_response)
    end

    it('should handle exceptions when updating D42 configuration') do
      post(:register, construct_insert_record)
      allow_any_instance_of(Asset::Channel::Device42::MainApplianceController).to receive(:update).and_raise(ActiveRecord::ConnectionNotEstablished)
      expected_response = JSON.parse('{"message":"We\'re sorry, but something went wrong."}')
      post(:register, construct_insert_record)
      assert_response(500)
      expect(JSON.parse(response.body)).to be_eql(expected_response)
    end

    it('should return bad request if configuration key holds any invalid value') do
      begin
        post(:register, construct_request_with_incorrect_config_type)
      rescue => e
        expect(e.message).to be_eql("undefined method `permit' for \"invalid_config\":String")
      end
    end
  end
end
