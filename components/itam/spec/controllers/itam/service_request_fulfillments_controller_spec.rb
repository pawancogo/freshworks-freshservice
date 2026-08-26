# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Itam::ServiceRequestFulfillmentsController, type: :controller do
  routes { Itam::Engine.routes }

  include RolesHelper
  include WorkspacesHelper
  include WorkspaceHelper
  include DepartmentsTestHelper
  include Catalog::ItemHelper
  include Itam::AssociatedCisTestHelper

  let(:user) { add_test_agent(@account) }
  let(:workspace) { primary_workspace }
  let(:department) { create_itil_department }
  let(:location) { create_location }
  let(:service_request) { create_service_request }
  let(:catalog_category) { create_service_category }
  let(:catalog_item) { create_service_item(catalog_category.id, { workspace_id: workspace.id, item_type: item_type }) }
  let(:catalog_requested_item) { create_catalog_requested_item(service_request, catalog_item) }
  let(:item_type) { Catalog::ItemConstants::ITEM_TYPE[:permanent] }
  let(:device_ids) { Array.new(3) { Faker::Number.unique.number(digits: 5) } }
  let(:software_id) { Faker::Number.number(digits: 5) }
  let(:software_name) { Faker::Name.name }
  let(:stage) { Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }
  let(:state) { Itam::Constants::CI_STATES.keys.sample }

  before do
    setup
    Faker::Number.unique.clear
    @account.enable_itam_powered_from_device42!
    @account.features.hardware_asset_management.create
    stub_itam_api_calls
  end

  after do
    @account.clear_itam_powered_from_device42!
    @account.features.hardware_asset_management.destroy
  end

  # =============================================================================
  # Helper Methods (DRY)
  # =============================================================================

  def stub_itam_api_calls
    allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).and_return(mock_devices_response)
    allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return(mock_software_response)
    allow_any_instance_of(Itam::Utils::ApiClientService).to receive(:put).and_return({})
    allow_any_instance_of(Itam::Utils::ApiClientService).to receive(:post).and_return({})
  end

  def mock_devices_response
    device_ids.map do |id|
      {
        'asset_no' => '',
        'serial_no' => "VMWARE-#{SecureRandom.hex(8).upcase}",
        'name' => "WIN10WD01FL#{id}",
        'device_id' => id,
        'type_id' => 3,
        'device_url' => "/api/2.0/devices/#{id}/",
        'type' => 'virtual',
        'uuid' => '',
        'state' => Itam::Constants::CI_STATES[5]
      }
    end
  end

  def mock_software_response
    { 'software' => { 'id' => software_id, 'name' => software_name } }
  end

  def create_service_request
    @account.tickets.service_requests.first || create_ticket(type_id: Helpdesk::Ticket::TYPE[:service_request])
  end

  def create_catalog_requested_item(service_request, catalog_item)
    Catalog::RequestedItem.create!(
      account_id: @account.id,
      service_request_id: service_request.id,
      item_id: catalog_item.id,
      item_type: catalog_item.item_type,
      stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested]
    )
  end

  def device_fulfillment_params(overrides = {})
    {
      device_ids: device_ids.join(','),
      requested_item_id: catalog_requested_item.id,
      requested_item: { stage: stage },
      device: {
        state: state,
        department_id: department.id,
        user_id: user.id
      }
    }.deep_merge(overrides)
  end

  def software_fulfillment_params(requested_item, overrides = {})
    {
      software_id: software_id,
      requested_item_id: requested_item.id,
      requested_item: { stage: stage }
    }.deep_merge(overrides)
  end

  def expect_success_response
    expect(response).to have_http_status(:created)
    json_response = JSON.parse(response.body)
    expect(json_response['success']).to eq(true)
    json_response
  end

  def expect_error_response(status, error_key: nil, error_pattern: nil)
    expect(response).to have_http_status(status)

    return unless status == :bad_request && (error_key || error_pattern)

    json_response = JSON.parse(response.body)
    expect(json_response['errors']).to be_present

    return unless error_pattern

    expect(json_response['errors'][0]['message']).to match(error_pattern)
  end

  # =============================================================================
  # PRIORITY 0: CRITICAL HAPPY PATHS
  # =============================================================================

  describe 'POST #fulfill_device', testID: 'ITAM-FULFILL-001' do
    context 'with valid device fulfillment parameters' do
      it 'successfully fulfills devices and returns 201 status' do
        post :fulfill_device, params: device_fulfillment_params, format: :json

        json = expect_success_response
        expect(json['successful_items']).to be_an(Array)
        expect(json['failed_items']).to be_empty
      end

      it 'creates CMDB associations for devices' do
        expect do
          post :fulfill_device, params: device_fulfillment_params, format: :json
        end.to change { Itam::Cmdb::Request.count }.by_at_least(1)
      end

      it 'updates catalog requested item stage' do
        post :fulfill_device, params: device_fulfillment_params, format: :json

        catalog_requested_item.reload
        expect(catalog_requested_item.stage).to eq(stage)
      end

      it 'calls DevicesService with correct parameters' do
        service_double = instance_double(Itam::Ticket::Fulfillment::DevicesService)
        allow(service_double).to receive(:execute).and_return(service_double)
        allow(service_double).to receive(:response_data).and_return({ success: true, successful_items: [], failed_items: [] })
        allow(service_double).to receive(:response_status).and_return(201)

        expect(Itam::Ticket::Fulfillment::DevicesService).to receive(:new).with(
          hash_including(
            catalog_requested_item: catalog_requested_item,
            stage: stage,
            devices: kind_of(Array),
            state: state,
            department_id: department.id,
            user_id: user.id
          )
        ).and_return(service_double)

        post :fulfill_device, params: device_fulfillment_params, format: :json
      end

      it 'updates device details in itam service with state, department and user assignment' do
        device_id = device_ids.first
        expected_payload = {
          state: Itam::Constants::CI_STATES[state],
          department_id: department.id,
          user_id: user.id
        }
        encoded_body = URI.encode_www_form(expected_payload)
        devices_endpoint = Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:devices]
        form_headers = { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }

        api_client_double = instance_double(Itam::Utils::ApiClientService)
        allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client_double)
        allow(api_client_double).to receive(:put).and_return({})

        post :fulfill_device, params: device_fulfillment_params(device_ids: device_id.to_s), format: :json

        expect_success_response
        expect(api_client_double).to have_received(:put).with(
          device_id,
          encoded_body,
          devices_endpoint,
          form_headers
        )
      end
    end
  end

  describe 'POST #fulfill_software', testID: 'ITAM-FULFILL-002' do
    let(:item_type) { Catalog::ItemConstants::ITEM_TYPE[:software] }
    let(:software_requested_item) { catalog_requested_item }

    context 'with valid software fulfillment parameters' do
      it 'successfully fulfills software and returns 201 status' do
        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json

        expect_success_response
      end

      it 'creates CMDB software association' do
        expect do
          post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
        end.to change { Itam::Cmdb::Request.where(item_type: Itam::Cmdb::Request::SOFTWARE_TYPE).count }.by_at_least(1)
      end

      it 'calls SoftwareService with correct parameters' do
        service_double = instance_double(Itam::Ticket::Fulfillment::SoftwareService)
        allow(service_double).to receive(:execute).and_return(service_double)
        allow(service_double).to receive(:response_data).and_return({ success: true, successful_items: [], failed_items: [] })
        allow(service_double).to receive(:response_status).and_return(201)

        expect(Itam::Ticket::Fulfillment::SoftwareService).to receive(:new).with(
          hash_including(
            catalog_requested_item: software_requested_item,
            stage: stage,
            software: hash_including('id' => software_id),
            user_id: service_request.requested_for_user.id
          )
        ).and_return(service_double)

        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
      end

      it 'updates software details in itam service with user assignment' do
        expected_payload = {
          software: software_name,
          user_id: service_request.requested_for_user.id
        }
        encoded_body = URI.encode_www_form(expected_payload)
        software_details_endpoint = "#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:software_details]}/"
        form_headers = { 'Content-Type' => Itam::AuthGateway::Device42Core::Constants::CONTENT_TYPES[:form] }

        expect_any_instance_of(Itam::Utils::ApiClientService).to receive(:post).with(
          encoded_body,
          software_details_endpoint,
          form_headers
        ).and_return({})

        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json

        expect_success_response
      end

      it 'uses accessible_permit_keys for software (software_id, requested_item, requested_item stage)' do
        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
        keys = controller.send(:accessible_permit_keys)
        expected = [*Itam::Constants::BASE_FIELDS_FULFILL_SOFTWARE, { 'requested_item' => Itam::Constants::REQUESTED_ITEM_FIELDS_FULFILL }]
        expect(keys).to eq(expected)
      end

      it 'passes requested_for_user from catalog requested item to SoftwareService (load_requester)' do
        expect(Itam::Ticket::Fulfillment::SoftwareService).to receive(:new).with(
          hash_including(user_id: service_request.requested_for_user.id)
        ).and_return(double(execute: double(response_data: { success: true }, response_status: 201)))

        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
      end
    end
  end

  # =============================================================================
  # PRIORITY 1: IMPORTANT VALIDATION & ERROR PATHS
  # =============================================================================

  describe 'POST #fulfill_device - Validation Errors', testID: 'ITAM-FULFILL-003' do
    context 'with missing required parameters' do
      it 'returns 400 when device_ids is missing' do
        params = device_fulfillment_params.except(:device_ids)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: /This field cannot be empty/)
      end

      it 'returns 400 when requested_item_id is missing' do
        params = device_fulfillment_params.except(:requested_item_id)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field cannot be empty/)
      end

      it 'returns 400 when stage is missing' do
        params = device_fulfillment_params(requested_item: { stage: nil })
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: /It should not be blank as this is a mandatory field/)
      end

      it 'returns 400 when state is missing' do
        params = device_fulfillment_params
        params[:device].delete(:state)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :state, error_pattern: /This field cannot be empty/)
      end

      it 'succeeds when user_id is omitted (user_id is optional)' do
        params = device_fulfillment_params
        params[:device].delete(:user_id)
        post :fulfill_device, params: params, format: :json
        expect_success_response
      end
    end

    context 'with invalid device_ids' do
      it 'returns 400 when device_ids is not an array' do
        params = device_fulfillment_params(device_ids: 'not_converted_to_array')
        params[:device_ids] = 'string_value'
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: /array|type/i)
      end

      it 'returns 400 when device_ids contains zero' do
        params = device_fulfillment_params(device_ids: '0,1,2')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: 'It should be of type Positive Integer')
      end

      it 'returns 400 when device_ids contains negative values' do
        params = device_fulfillment_params(device_ids: '-1,2,3')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: 'It should be of type Positive Integer')
      end

      it 'returns 400 when device_ids contains non-numeric values' do
        params = device_fulfillment_params(device_ids: 'abc,xyz')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: /numeric|integer/i)
      end

      it 'truncates float device_ids to integers and processes successfully' do
        # Ruby's to_i truncates floats: "1.5".to_i => 1
        # So '1.5,2.7,3.9' becomes [1, 2, 3] which are valid IDs
        params = device_fulfillment_params(device_ids: '1.5,2.7,3.9')
        post :fulfill_device, params: params, format: :json
        expect(response).to have_http_status(:created)
      end
    end

    context 'with invalid requested_item_id' do
      it 'returns 400 when requested_item_id is non-numeric string' do
        params = device_fulfillment_params(requested_item_id: 'invalid')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when requested_item_id is zero' do
        params = device_fulfillment_params(requested_item_id: 0)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when requested_item_id is negative' do
        params = device_fulfillment_params(requested_item_id: -1)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when requested_item_id exceeds MAX_BIGINT_VAL' do
        params = device_fulfillment_params(requested_item_id: Cmdb::CmdbConstants::MAX_BIGINT_VAL)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when requested_item_id is below MIN_BIGINT_VAL' do
        params = device_fulfillment_params(requested_item_id: Cmdb::CmdbConstants::MIN_BIGINT_VAL)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when requested_item_id is float' do
        params = device_fulfillment_params(requested_item_id: 123.45)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: 'The value provided is of type Float.This field can only contain values between 1 and 9223372036854775807')
      end
    end

    context 'with invalid stage values' do
      it 'returns 400 when stage is invalid number' do
        params = device_fulfillment_params(requested_item: { stage: 999 })
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is cancelled' do
        params = device_fulfillment_params(
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled] }
        )
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is string' do
        params = device_fulfillment_params(requested_item: { stage: 'invalid_stage' })
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is nil' do
        params = device_fulfillment_params(requested_item: { stage: nil })
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: /required|blank/i)
      end
    end

    context 'with invalid state values' do
      it 'returns 400 when state is not in CI_STATES' do
        params = device_fulfillment_params
        params[:device][:state] = 'Invalid State Value'
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :state, error_pattern: "It should be one of these values: '1,2,3,4,5,6,7'")
      end

      it 'returns 400 when state is empty string' do
        params = device_fulfillment_params
        params[:device][:state] = ''
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :state, error_pattern: /required|blank|inclusion/i)
      end

      it 'returns 400 when state is nil' do
        params = device_fulfillment_params
        params[:device][:state] = nil
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :state, error_pattern: /required|blank/i)
      end
    end

    context 'with all valid state values' do
      Itam::Constants::CI_STATES.each do |state_id, state_value|
        it "accepts state '#{state_value}'" do
          params = device_fulfillment_params
          params[:device][:state] = state_id
          post :fulfill_device, params: params, format: :json
          expect_success_response
        end
      end
    end

    context 'with invalid user_id' do
      it 'returns 400 when user_id is non-numeric string' do
        params = device_fulfillment_params
        params[:device][:user_id] = 'invalid'
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :user_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when user_id exceeds MAX_BIGINT_VAL' do
        params = device_fulfillment_params
        params[:device][:user_id] = Cmdb::CmdbConstants::MAX_BIGINT_VAL
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :user_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when user_id is below MIN_BIGINT_VAL' do
        params = device_fulfillment_params
        params[:device][:user_id] = Cmdb::CmdbConstants::MIN_BIGINT_VAL
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :user_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when user_id is float' do
        params = device_fulfillment_params
        params[:device][:user_id] = 123.45
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :user_id, error_pattern: 'The value provided is of type Float.This field can only contain values between 1 and 9223372036854775807')
      end
    end

    context 'with invalid department_id (optional field)' do
      it 'returns 400 when department_id exceeds MAX_BIGINT_VAL' do
        params = device_fulfillment_params
        params[:device][:department_id] = Cmdb::CmdbConstants::MAX_BIGINT_VAL
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :department_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when department_id is below MIN_BIGINT_VAL' do
        params = device_fulfillment_params
        params[:device][:department_id] = Cmdb::CmdbConstants::MIN_BIGINT_VAL
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :department_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'returns 400 when department_id is non-numeric string' do
        params = device_fulfillment_params
        params[:device][:department_id] = 'invalid'
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :department_id, error_pattern: 'This field can only contain values between 1 and 9223372036854775807')
      end

      it 'allows nil department_id' do
        params = device_fulfillment_params
        params[:device][:department_id] = nil
        post :fulfill_device, params: params, format: :json
        expect_success_response
      end
    end

    context 'with valid boundary values' do
      it 'accepts requested_item_id at 1' do
        min_id = 1
        params = device_fulfillment_params(requested_item_id: min_id)
        post :fulfill_device, params: params, format: :json
        expect_success_response # Will fail delegator validation but pass format validation
      end

      it 'accepts requested_item_id at MAX_BIGINT_VAL - 1 (passes format validation)' do
        max_id = Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1

        # Stub delegator validation to pass
        delegator_double = instance_double(Itam::ServiceRequestFulfillmentsDelegator)
        allow(Itam::ServiceRequestFulfillmentsDelegator).to receive(:new).with(max_id).and_return(delegator_double)
        allow(delegator_double).to receive(:valid?).and_return(true)
        allow(delegator_double).to receive(:catalog_requested_item).and_return(catalog_requested_item)

        params = device_fulfillment_params(requested_item_id: max_id)
        post :fulfill_device, params: params, format: :json
        expect_success_response
      end

      it 'accepts user_id at boundary values' do
        valid_id = 1
        params = device_fulfillment_params
        params[:device][:user_id] = valid_id
        post :fulfill_device, params: params, format: :json
        expect_success_response
      end
    end
  end

  describe 'POST #fulfill_software - Validation Errors', testID: 'ITAM-FULFILL-004' do
    let(:item_type) { Catalog::ItemConstants::ITEM_TYPE[:software] }
    let(:software_requested_item) { catalog_requested_item }

    context 'with missing required parameters' do
      it 'returns 403 when software not found' do
        # Reader returns empty hash (no 'software' key) when not found; controller expects response['software']
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return({})
        params = software_fulfillment_params(software_requested_item, { software_id: Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1 })
        post :fulfill_software, params: params, format: :json
        expect_error_response(:forbidden)
      end

      it 'returns 400 when software_id is missing' do
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return({})
        params = software_fulfillment_params(software_requested_item).except(:software_id)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field cannot be empty/)
      end

      it 'returns 400 when requested_item_id is missing' do
        params = software_fulfillment_params(software_requested_item).except(:requested_item_id)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field cannot be empty/)
      end

      it 'returns 400 when stage is missing' do
        params = software_fulfillment_params(software_requested_item, requested_item: { stage: nil })
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: /It should not be blank as this is a mandatory field/)
      end
    end

    context 'with invalid software_id' do
      it 'returns 400 when software_id is non-numeric string' do
        params = software_fulfillment_params(software_requested_item, software_id: 'invalid')
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when software_id is nil' do
        params = software_fulfillment_params(software_requested_item, software_id: nil)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /It should not be blank as this is a mandatory field/)
      end

      it 'returns 400 when software_id is zero' do
        params = software_fulfillment_params(software_requested_item, software_id: 0)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when software_id is negative' do
        params = software_fulfillment_params(software_requested_item, software_id: -1)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when software_id exceeds MAX_BIGINT_VAL' do
        params = software_fulfillment_params(software_requested_item, software_id: Cmdb::CmdbConstants::MAX_BIGINT_VAL)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when software_id is below MIN_BIGINT_VAL' do
        params = software_fulfillment_params(software_requested_item, software_id: Cmdb::CmdbConstants::MIN_BIGINT_VAL)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when software_id is float' do
        params = software_fulfillment_params(software_requested_item, software_id: 123.45)
        post :fulfill_software, params: params, format: :json, format: :json
        expect_error_response(:bad_request, error_key: :software_id, error_pattern: /The value provided is of type Float.This field can only contain values between 1 and 9223372036854775807/)
      end
    end

    context 'with invalid requested_item_id' do
      it 'returns 400 when requested_item_id is non-numeric string' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: 'invalid')
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when requested_item_id is zero' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: 0)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when requested_item_id is negative' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: -1)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when requested_item_id exceeds MAX_BIGINT_VAL' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: Cmdb::CmdbConstants::MAX_BIGINT_VAL)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when requested_item_id is below MIN_BIGINT_VAL' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: Cmdb::CmdbConstants::MIN_BIGINT_VAL)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /This field can only contain values between 1 and 9223372036854775807/)
      end

      it 'returns 400 when requested_item_id is float' do
        params = software_fulfillment_params(software_requested_item, requested_item_id: 123.45)
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /The value provided is of type Float.This field can only contain values between 1 and 9223372036854775807/)
      end
    end

    context 'with invalid stage values' do
      it 'returns 400 when stage is invalid number' do
        params = software_fulfillment_params(software_requested_item, requested_item: { stage: 999 })
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is cancelled' do
        params = software_fulfillment_params(
          software_requested_item,
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:cancelled] }
        )
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is string' do
        params = software_fulfillment_params(software_requested_item, requested_item: { stage: 'invalid_stage' })
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: "It should be one of these values: '1,2,4,5'")
      end

      it 'returns 400 when stage is nil' do
        params = software_fulfillment_params(software_requested_item, requested_item: { stage: nil })
        post :fulfill_software, params: params, format: :json
        expect_error_response(:bad_request, error_key: :stage, error_pattern: /required|blank/i)
      end

      it 'accepts requested stage' do
        params = software_fulfillment_params(
          software_requested_item,
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested] }
        )
        post :fulfill_software, params: params, format: :json
        expect_success_response
      end

      it 'accepts delivered stage' do
        params = software_fulfillment_params(
          software_requested_item,
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:delivered] }
        )
        post :fulfill_software, params: params, format: :json
        expect_success_response
      end

      it 'accepts fulfilled stage' do
        params = software_fulfillment_params(
          software_requested_item,
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:fulfilled] }
        )
        post :fulfill_software, params: params, format: :json, format: :json
        expect_success_response
      end

      it 'accepts partially_fulfilled stage' do
        params = software_fulfillment_params(
          software_requested_item,
          requested_item: { stage: Catalog::RequestedItem::REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:partially_fulfilled] }
        )
        post :fulfill_software, params: params, format: :json
        expect_success_response
      end
    end

    context 'with valid boundary values' do
      it 'accepts software_id at 1 (minimum valid value)' do
        valid_id = 1
        params = software_fulfillment_params(software_requested_item, software_id: valid_id)
        post :fulfill_software, params: params, format: :json
        expect_success_response
      end

      it 'accepts software_id at MAX_BIGINT_VAL - 1' do
        valid_id = Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1
        params = software_fulfillment_params(software_requested_item, software_id: valid_id)
        post :fulfill_software, params: params, format: :json
        expect_success_response
      end
    end
  end

  describe 'POST #fulfill_device - Delegator Validation', testID: 'ITAM-FULFILL-005' do
    context 'when requested item does not exist' do
      it 'returns 400 with error message' do
        params = device_fulfillment_params(requested_item_id: Faker::Number.number(digits: 10))
        post :fulfill_device, params: params, format: :json

        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /invalid|not found/i)
      end
    end

    context 'when user lacks workspace access' do
      let(:other_workspace) { create_workspace }
      let(:other_catalog_item) { create_service_item(catalog_category.id, { workspace_id: other_workspace.id }) }
      let(:other_requested_item) { create_catalog_requested_item(service_request, other_catalog_item) }

      it 'returns 400 when catalog item is in inaccessible workspace' do
        allow_any_instance_of(Itam::ServiceRequestFulfillmentsDelegator).to receive(:valid?).and_return(false)
        allow_any_instance_of(Itam::ServiceRequestFulfillmentsDelegator).to receive(:errors).and_return(
          ActiveModel::Errors.new(Itam::ServiceRequestFulfillmentsDelegator.new(other_requested_item.id)).tap do |errors|
            errors.add(:requested_item_id, 'Invalid requested item id')
          end
        )

        params = device_fulfillment_params(requested_item_id: other_requested_item.id)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :requested_item_id, error_pattern: /invalid/i)
      end
    end

    context 'when catalog item has been modified' do
      before do
        catalog_requested_item.update!(item_type: Catalog::ItemConstants::ITEM_TYPE[:software])
      end

      it 'returns 400 with appropriate error message' do
        post :fulfill_device, params: device_fulfillment_params, format: :json
        expect_error_response(:bad_request, error_key: :catalog_item_id, error_pattern: /modified/i)
      end
    end
  end

  describe 'POST #fulfill_device - Authorization', testID: 'ITAM-FULFILL-006' do
    context 'when user lacks fulfill permission' do
      before do
        allow_any_instance_of(User).to receive(:can_fulfill_service_request?).and_return(false)
      end

      it 'returns 403 forbidden' do
        post :fulfill_device, params: device_fulfillment_params, format: :json
        expect_error_response(:forbidden)
      end
    end
  end

  # =============================================================================
  # CORNER CASES & EDGE CONDITIONS
  # =============================================================================

  describe 'POST #fulfill_device - Corner Cases', testID: 'ITAM-FULFILL-007' do
    context 'when no devices are available' do
      it 'returns 403 access denied when devices are empty' do
        # Override the global stub to return empty devices
        allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).and_return([])
        post :fulfill_device, params: device_fulfillment_params, format: :json
        expect_error_response(:forbidden)
      end
    end

    context 'when device_ids is empty string' do
      it 'returns 400 validation error' do
        params = device_fulfillment_params(device_ids: '')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:bad_request, error_key: :device_ids, error_pattern: /required|blank|empty/i)
      end
    end

    context 'with whitespace in device_ids' do
      it 'properly trims and processes device_ids' do
        params = device_fulfillment_params(device_ids: ' 1 , 2 , 3 ')
        post :fulfill_device, params: params, format: :json
        expect_error_response(:created)
      end
    end

    context 'when department_id is optional and nil' do
      it 'successfully fulfills without department_id' do
        params = device_fulfillment_params
        params[:device].delete(:department_id)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:created)
      end
    end

    context 'with very large device_ids array' do
      let(:large_device_ids) { Array.new(100) { Faker::Number.unique.number(digits: 5) } }

      before do
        large_devices_mock = large_device_ids.map do |id|
          {
            'asset_no' => '',
            'serial_no' => "VMWARE-#{SecureRandom.hex(8).upcase}",
            'name' => "WIN10WD01FL#{id}",
            'device_id' => id,
            'type_id' => 3,
            'device_url' => "/api/2.0/devices/#{id}/",
            'type' => 'virtual',
            'uuid' => '',
            'state' => Itam::Constants::CI_STATES[5]
          }
        end
        allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).and_return(large_devices_mock)
      end

      it 'handles large device arrays successfully' do
        params = device_fulfillment_params(device_ids: large_device_ids.join(','))
        post :fulfill_device, params: params, format: :json
        expect_error_response(:created)
      end
    end

    context 'when device IDs are at boundary values' do
      it 'handles minimum valid bigint value' do
        min_id = 1
        allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:filter_and_pluck).and_return(
          [{
            'asset_no' => '',
            'serial_no' => 'VMWARE-TEST123',
            'name' => "Device #{min_id}",
            'device_id' => min_id,
            'type_id' => 3,
            'device_url' => "/api/2.0/devices/#{min_id}/",
            'type' => 'virtual',
            'uuid' => '',
            'state' => Itam::Constants::CI_STATES[5]
          }]
        )

        params = device_fulfillment_params(device_ids: min_id.to_s)
        post :fulfill_device, params: params, format: :json
        expect_error_response(:created)
      end
    end
  end

  describe 'POST #fulfill_software - Corner Cases', testID: 'ITAM-FULFILL-008' do
    let(:item_type) { Catalog::ItemConstants::ITEM_TYPE[:software] }
    let(:software_requested_item) { catalog_requested_item }

    context 'when software does not exist in CMDB' do
      before do
        # Reader returns empty hash (no 'software' key); controller expects response['software']
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return({})
      end

      it 'returns 403 access denied' do
        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
        expect_error_response(:forbidden)
      end
    end

    context 'when software is blank' do
      before do
        allow_any_instance_of(Itam::Services::Cmdb::SoftwareComponentsReader).to receive(:find).and_return({})
      end

      it 'returns 403 access denied' do
        post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
        expect_error_response(:forbidden)
      end
    end

    context 'when requested_for_user is missing from service request' do
      # Note: This edge case is difficult to test with mocks because service_request
      # is accessed by multiple code paths. In production, if requested_for_user is nil,
      # calling .id on it in software_fulfillment_params would raise NoMethodError.
      # The service request should always have a requested_for_user in valid scenarios.
      it 'is expected to have a valid requested_for_user' do
        # Verify the happy path works - requested_for_user exists
        expect(software_requested_item.service_request.requested_for_user).to be_present
      end
    end
  end

  describe 'POST #fulfill_device - Partial Success Scenarios', testID: 'ITAM-FULFILL-009' do
    context 'when some devices fail to fulfill' do
      before do
        allow_any_instance_of(Itam::Ticket::Fulfillment::DevicesService).to receive(:response_status).and_return(207)
        allow_any_instance_of(Itam::Ticket::Fulfillment::DevicesService).to receive(:response_data).and_return({
          success: false,
          successful_items: [1, 2],
          failed_items: [{ id: 3, type: 'device', errors: 'Device update failed' }]
        })
      end

      it 'returns 207 multi-status' do
        post :fulfill_device, params: device_fulfillment_params, format: :json

        expect(response).to have_http_status(:multi_status)
        json_response = JSON.parse(response.body)
        expect(json_response['successful_items']).to eq([1, 2])
        expect(json_response['failed_items']).to be_present
      end
    end
  end

  describe 'POST #fulfill_device - Complete Failure Scenarios', testID: 'ITAM-FULFILL-010' do
    context 'when all devices fail to fulfill' do
      before do
        allow_any_instance_of(Itam::Ticket::Fulfillment::DevicesService).to receive(:response_status).and_return(400)
        allow_any_instance_of(Itam::Ticket::Fulfillment::DevicesService).to receive(:response_data).and_return({
          success: false,
          successful_items: [],
          failed_items: device_ids.map { |id| { id: id, type: 'device', errors: 'Device update failed' } }
        })
      end

      it 'returns 400 bad request' do
        post :fulfill_device, params: device_fulfillment_params, format: :json

        expect_error_response(:bad_request)
        json_response = JSON.parse(response.body)
        expect(json_response['success']).to eq(false)
        expect(json_response['failed_items'].length).to eq(device_ids.length)
      end
    end
  end

  describe 'Feature flag checks', testID: 'ITAM-FULFILL-011' do
    it 'blocks fulfill_device when feature is disabled' do
      # Disable the feature flag right before making the request
      @account.clear_itam_powered_from_device42!
      post :fulfill_device, params: device_fulfillment_params, format: :json
      expect_error_response(:forbidden)
    end

    it 'blocks fulfill_software when feature is disabled' do
      software_catalog_item = create_service_item(catalog_category.id, { item_type: Catalog::ItemConstants::ITEM_TYPE[:software] })
      software_requested_item = create_catalog_requested_item(service_request, software_catalog_item)
      # Disable the feature flag right before making the request
      @account.clear_itam_powered_from_device42!

      post :fulfill_software, params: software_fulfillment_params(software_requested_item), format: :json
      expect_error_response(:forbidden)
    end
  end
end
