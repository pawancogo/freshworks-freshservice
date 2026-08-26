# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TimeOff::RequestsController, type: :controller do
  routes { TimeOff::Engine.routes }

  let(:user) { @agent }
  let(:mock_service) { instance_double('TimeOff::RequestsService') }

  let(:valid_params) { { start_date: Time.zone.today, end_date: Time.zone.today + 5 } }
  let(:invalid_params) { { start_date: nil, end_date: nil } }
  let(:time_off_request) { TimeOff::Request.create(start_date: Time.zone.today, end_date: Time.zone.today + 5, user_id: @agent.id, requested_by_id: @agent.id) }
  let(:mock_errors) do
    errors = ActiveModel::Errors.new(TimeOff::Request.new)
    errors.add(:user_id, :invalid)
    errors
  end

  before do
    setup
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:initialize_service).and_return(mock_service)
    allow(controller).to receive(:requires_temp_feature).and_return(true)
    allow(TimeOff::RequestsService).to receive(:new).and_return(mock_service)
    allow(AgentAvailability::Logger).to receive(:error)
    allow(controller).to receive(:render_request_error)
  end

  describe 'GET #index' do
    before(:each) do
      stub_private_api
    end

    it 'returns a successful response' do
      allow(mock_service).to receive(:process_request).and_return({ success: true, items: [] })
      get :index, controller_params
      expect(response).to have_http_status(:ok)
    end

    it 'returns a JSON response with items' do
      allow(mock_service).to receive(:process_request).and_return({ success: true, items: [time_off_request] })
      allow(controller).to receive(:scoper).and_return(TimeOff::Request.where(id: time_off_request.id))
      get :index, controller_params
      expect(response).to have_http_status(:ok)
      expected_response = JSON.parse(TimeOff::RequestBlueprint.render([time_off_request], view: :private_api, root: :time_off_requests))
      expect(JSON.parse(response.body)).to eq(expected_response)
    end

    it 'uses scoper to get current user time off requests' do
      expect(TimeOff::Request).to receive(:timeoff_requests_by_current_user).and_return(TimeOff::Request.none)
      get :index, controller_params
    end

    context 'when an exception occurs' do
      it 'logs the exception and renders error response' do
        allow(controller).to receive(:render_time_off_request).and_raise(StandardError.new('Test error'))

        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in INDEX action for user: #{user.id}, account: #{Account.current.id}",
          exception: instance_of(StandardError)
        )
        expect(controller).to receive(:render_request_error).with(:internal_error, 500)

        get :index, controller_params
      end
    end
  end

  describe 'GET #show' do
    before(:each) do
      stub_private_api
    end

    it 'returns a successful response' do
      get :show, controller_params({id: time_off_request.id })
      expect(response).to have_http_status(:ok)
    end

    it 'renders the show view' do
      get :show, controller_params({id: time_off_request.id })
      expect(response).to have_http_status(:ok)
      expected_response = JSON.parse(TimeOff::RequestBlueprint.render(time_off_request, view: :private_api, root: :time_off_request))
      expect(JSON.parse(response.body)).to eq(expected_response)
    end

    context 'when an exception occurs' do
      it 'logs the exception and renders error response' do
        allow(controller).to receive(:render_time_off_request).and_raise(StandardError.new('Test error'))

        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in SHOW action for user: #{user.id}, account: #{Account.current.id}",
          exception: instance_of(StandardError)
        )
        expect(controller).to receive(:render_request_error).with(:internal_error, 500)

        get :show, controller_params({id: time_off_request.id })
      end
    end
  end

  describe 'POST #create' do
    context 'with valid params' do
      it 'creates a new time off request' do
        allow(mock_service).to receive(:process_request).and_return({ success: true, item: time_off_request })
        post :create, controller_params({ request: valid_params }, false)
        expect(response).to have_http_status(:created)
        expected_response = JSON.parse(TimeOff::RequestBlueprint.render(time_off_request, view: :private_api, root: :time_off_request))
        expect(JSON.parse(response.body)).to eq(expected_response)
      end

      it 'handles successful request processing' do
        result = { success: true, item: time_off_request }
        allow(mock_service).to receive(:process_request).with(:create).and_return(result)
        post :create, controller_params({ request: valid_params }, false)
        expect(response).to have_http_status(:created)
      end
    end

    context 'with invalid params' do
      it 'renders errors when request processing fails' do
        failed_request = TimeOff::Request.new
        allow(failed_request).to receive(:errors).and_return(mock_errors)
        allow(failed_request).to receive(:error_options).and_return({})

        result = { success: false, item: failed_request }
        allow(mock_service).to receive(:process_request).with(:create).and_return(result)

        post :create, controller_params({ request: invalid_params }, false)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when an exception occurs' do
      it 'logs the exception and renders error response' do
        allow(mock_service).to receive(:process_request).and_raise(StandardError.new('Test error'))

        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in CREATE action for user: #{user.id}, account: #{Account.current.id}",
          exception: instance_of(StandardError)
        )
        expect(controller).to receive(:render_request_error).with(:internal_error, 500)

        post :create, controller_params({ request: valid_params }, false)
      end
    end
  end

  describe 'PUT #update' do
    before(:each) do
      stub_private_api
    end

    context 'with valid params' do
      it 'updates the time off request' do
        allow(mock_service).to receive(:process_request).and_return({ success: true, item: time_off_request })
        put :update, controller_params({ id: time_off_request.id, request: valid_params }, false)
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        expected_response = JSON.parse(TimeOff::RequestBlueprint.render(time_off_request, view: :private_api, root: :time_off_request))
        expect(JSON.parse(response.body)).to eq(expected_response)
      end

      it 'handles successful request processing' do
        result = { success: true, item: time_off_request }
        allow(mock_service).to receive(:process_request).with(:update).and_return(result)
        put :update, controller_params({ id: time_off_request.id, request: valid_params }, false)
        expect(response).to have_http_status(:created)
      end
    end

    context 'with invalid params' do
      it 'renders errors when request processing fails' do
        failed_request = TimeOff::Request.new
        allow(failed_request).to receive(:errors).and_return(mock_errors)
        allow(failed_request).to receive(:error_options).and_return({})

        result = { success: false, item: failed_request }
        allow(mock_service).to receive(:process_request).with(:update).and_return(result)

        put :update, controller_params({ id: time_off_request.id, request: invalid_params }, false)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when an exception occurs' do
      it 'logs the exception and renders error response' do
        allow(mock_service).to receive(:process_request).and_raise(StandardError.new('Test error'))

        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in UPDATE action for user: #{user.id}, account: #{Account.current.id}",
          exception: instance_of(StandardError)
        )
        expect(controller).to receive(:render_request_error).with(:internal_error, 500)

        put :update, controller_params({ id: time_off_request.id, request: valid_params }, false)
      end
    end
  end

  describe 'DELETE #destroy' do
    context 'when the service processes successfully' do
      it 'returns a 204 status code' do
        delete :destroy, params: { id: time_off_request.id }
        expect(response).to have_http_status(:no_content)
      end
    end
  end

  describe '#load_objects' do
    context 'when an exception occurs' do
      it 'logs the exception and renders error response' do
        test_error = StandardError.new('Test error')

        expect(AgentAvailability::Logger).to receive(:error).with(
          tag: 'TIME-OFF-AVAILABILITY-UPDATE',
          message: "Error in LOAD_OBJECTS action for user: , account: #{Account.current.id}",
          exception: test_error
        )
        expect(controller).to receive(:render_request_error).with(:internal_error, 500)

        controller.send(:log_exception, test_error, 'LOAD_OBJECTS')
      end
    end
  end
end
