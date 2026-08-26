# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/work_schedule_helper'

RSpec.describe ApiAgentsBulkActionsController, type: :controller, v2_controller: true do
  include ApiV2Helper
  include UsersHelper
  include ControllerHelper
  include BusinessCalendarsHelper
  include WorkScheduleHelper

  setup :activate_authlogic

  before do
    login_admin
    stub_private_api
    @account.features.route_iq.create
  end

  let(:agent) { add_test_agent(@account) }
  let(:valid_agent_ids) { [agent.id] }
  let(:invalid_agent_ids) { [999999] }
  let(:mixed_agent_ids) { [agent.id, 999999] }
  let(:work_schedule) { create_work_schedule }

  describe '#bulk_update' do
    context 'with valid parameters' do
      let(:valid_params) do
        {
          ids: valid_agent_ids,
          work_schedule_id: work_schedule.id
        }
      end

      it 'should successfully update agents' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )
        put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['success']).to be true
      end

      it 'should return 200 status when all updates succeed' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )

        put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json

        expect(response).to have_http_status(:ok)
      end

      it 'should return 207 status when some updates fail' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [agent.id] } }
        )

        put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json

        expect(response).to have_http_status(:multi_status)
        expect(JSON.parse(response.body)['success']).to eq('partial')
      end
    end

    context 'with invalid agent IDs' do
      let(:invalid_params) do
        {
          ids: invalid_agent_ids,
          work_schedule_id: 1
        }
      end

      it 'should handle invalid agent IDs gracefully' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )
        put :bulk_update, params: { ids: invalid_agent_ids, work_schedule_id: 1 }, as: :json

        expect(response).to have_http_status(207)
        expect(JSON.parse(response.body)['success']).to eq('partial')
      end

      it 'should include access denied errors for invalid IDs' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )

        put :bulk_update, params: { ids: invalid_agent_ids, work_schedule_id: 1 }, as: :json

        response_body = JSON.parse(response.body)
        expect(response_body['errors']).to be_present
        expect(response_body['errors'].any? { |error| error['code'] == 'access_denied' }).to be true
      end
    end

    context 'with mixed valid and invalid agent IDs' do
      let(:mixed_params) do
        {
          ids: mixed_agent_ids,
          work_schedule_id: 1
        }
      end

      it 'should process valid IDs and handle invalid ones' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )

        put :bulk_update, params: { ids: mixed_agent_ids, work_schedule_id: 1 }, as: :json

        expect(response).to have_http_status(207)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to eq('partial')
        expect(response_body['errors']).to be_present
      end
    end

    context 'with workload configs' do
      let(:workload_params) do
        {
          ids: valid_agent_ids,
          workload_configs: [
            {
              module_name: 'ticket',
              load_limit: 50
            }
          ]
        }
      end

      it 'should handle workload config updates' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: true, item: { update_failed_ids: [] } }
        )

        put :bulk_update, params: workload_params, as: :json

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['success']).to be true
      end
    end

    context 'when service object fails validation' do
      let(:validation_error) { double('validation_error', invalid?: true, errors: { base: ['Validation failed'] }) }

      it 'should render custom errors when validation fails' do
        put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 9999 }, as: :json

        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors']).to be_present
      end
    end

    context 'when service object raises an exception' do
      it 'should handle service object exceptions gracefully' do
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_raise(StandardError, 'Service error')

        expect { put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json }
          .to raise_error(StandardError)
      end
    end
  end

  describe 'private methods' do
    describe '#load_objects_for_bulk_update' do
      it 'should load agents for valid IDs' do
        controller.params = ActionController::Parameters.new(ids: valid_agent_ids)
        controller.send(:load_objects_for_bulk_update)

        expect(controller.instance_variable_get(:@agents)).to be_present
        expect(controller.instance_variable_get(:@agents).first.user_id).to eq(agent.id)
        expect(controller.instance_variable_get(:@invalid_ids)).to be_empty
      end

      it 'should identify invalid IDs' do
        controller.params = ActionController::Parameters.new(ids: mixed_agent_ids)
        controller.send(:load_objects_for_bulk_update)

        expect(controller.instance_variable_get(:@invalid_ids)).to include(999999)
        expect(controller.instance_variable_get(:@agents)).to be_present
      end

      it 'should handle empty IDs array' do
        controller.params = ActionController::Parameters.new(ids: [])
        controller.send(:load_objects_for_bulk_update)

        expect(controller.instance_variable_get(:@agents)).to be_empty
        expect(controller.instance_variable_get(:@invalid_ids)).to be_empty
      end
    end

    describe '#accessible_permit_keys' do
      it 'should return bulk update parameters' do
        expect(controller.send(:accessible_permit_keys)).to eq(AgentConstants::BULK_UPDATE_PARAMS)
      end
    end

    describe '#allowed_permit_action?' do
      it 'should return true for bulk_update action' do
        allow(controller).to receive(:action_name).and_return('bulk_update')
        expect(controller.send(:allowed_permit_action?)).to be true
      end

      it 'should return false for other actions' do
        allow(controller).to receive(:action_name).and_return('index')
        expect(controller.send(:allowed_permit_action?)).to be false
      end
    end

    describe '#build_response_data' do
      it 'should return success response for zero failures' do
        response_data = controller.send(:build_response_data, 0)
        expect(response_data[:success]).to be true
        expect(response_data[:status]).to eq(200)
      end

      it 'should return partial success response for failures' do
        response_data = controller.send(:build_response_data, 2)
        expect(response_data[:success]).to eq('partial')
        expect(response_data[:status]).to eq(207)
      end
    end

    describe '#admin_module' do
      it 'should return true' do
        expect(controller.send(:admin_module)).to be true
      end
    end
  end

  describe 'before_action callbacks' do
    it 'should skip before_load_object, load_object, and after_load_object' do
      callbacks = controller.class._process_action_callbacks
      skipped_filters = [:before_load_object, :load_object, :after_load_object]
      skip_callbacks = callbacks.select { |c| skipped_filters.include?(c.filter) }

      skip_callbacks.each do |callback|
        expect(callback.instance_variable_get(:@if)).to be_present
      end
    end

    it 'should call load_objects_for_bulk_update before bulk_update' do
      callbacks = controller.class._process_action_callbacks
      load_callback = callbacks.find { |c| c.filter == :load_objects_for_bulk_update }

      expect(load_callback).to be_present
      expect(load_callback.kind).to eq(:before)
    end
  end

  describe 'error handling' do
    context 'when BulkUserUpdateFailureResponse raises an error' do
      it 'should handle BulkUserUpdateFailureResponse errors gracefully' do
        allow(BulkUserUpdateFailureResponse).to receive(:get_failed_agents_hash).and_raise(StandardError, 'Bulk response error')

        expect { put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json }
          .to raise_error(StandardError)
      end
    end

    context 'when render_custom_errors is called' do
      it 'should call render_custom_errors with proper parameters' do
        validation_error = double('validation_error', invalid?: true, errors: { base: ['Validation failed'] })
        allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
          { success: false, item: validation_error }
        )

        expect(controller).to receive(:render_custom_errors).with(validation_error, true)

        put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json
      end
    end
  end

  describe 'response format' do
    it 'should set proper response data' do
      allow_any_instance_of(ServiceObjects::User::UserBulkUpdate).to receive(:call).and_return(
        { success: true, item: { update_failed_ids: [] } }
      )

      put :bulk_update, params: { ids: valid_agent_ids, work_schedule_id: 1 }, as: :json

      expect(controller.instance_variable_get(:@response_data)).to be_present
      expect(controller.instance_variable_get(:@response_data)[:success]).to be true
    end
  end

  describe 'parameter handling' do
    it 'should handle permitted parameters correctly' do
      controller.params = ActionController::Parameters.new(
        api_agents_bulk_action: { ids: valid_agent_ids, work_schedule_id: 1, workload_configs: [] }
      )
      expect { controller.send(:permit_params) }.not_to raise_error
    end

    it 'should handle permitted parameters if in correct param passed' do
      controller.params = ActionController::Parameters.new(
        api_agents_bulk_action: { ids: valid_agent_ids, invalid_param: 1, work_schedule_id: 1, workload_configs: [] }
      )
      expect { controller.send(:permit_params) }.to raise_error
    end

    it 'should handle empty parameters' do
      controller.params = ActionController::Parameters.new(api_agents_bulk_action: {})

      expect { controller.send(:permit_params) }.not_to raise_error
    end
  end
end
