# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('spec/support/channel/internal/auth_helper.rb')

module Channel
  module Internal
    RSpec.describe OrchestrationMeteringController, type: :controller, v2_controller: true do
      include Channel::Internal::AuthHelper

      shared_context 'permitted metering handler' do
        before do
          @metering_handler_double = instance_double(Handler::MeteringHandler)
          allow(Handler::MeteringHandler).to receive(:new).with(:orchestration).and_return(@metering_handler_double)
          allow(@metering_handler_double).to receive(:permitted?).and_return(true)
        end
      end

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        @controller.request.headers['Accept'] = 'application/json'
      end

      describe 'POST #increment_orchestration_usage' do
        context 'when the transaction is permitted' do
          include_context 'permitted metering handler'
          before do
            allow(@metering_handler_double).to receive(:orchestration_increment_count)
          end

          it 'increments the transaction and returns a success response' do
            post :increment_orchestration_usage, params: {}, as: :json
            expect(response).to have_http_status(:ok)
            parsed_body = JSON.parse(response.body)
            expect(parsed_body).to eq(
                                     'status'  => 'success',
                                     'message' => 'Transaction counted successfully'
                                   )
          end
        end

        context 'when the transaction is not permitted' do
          before do
            metering_handler_double = instance_double(Handler::MeteringHandler)
            allow(Handler::MeteringHandler).to receive(:new).with(:orchestration).and_return(metering_handler_double)
            allow(metering_handler_double).to receive(:permitted?).and_return(false)
            expect(metering_handler_double).not_to receive(:orchestration_increment_count)
          end

          it 'returns a denied response' do
            post :increment_orchestration_usage, params: {}, as: :json
            expect(response).to have_http_status(:ok)
            parsed_body = JSON.parse(response.body)
            expect(parsed_body).to eq(
                                     'status'  => 'denied',
                                     'message' => 'Transaction limit reached'
                                   )
          end
        end
      end

      describe 'GET #check_orchestration_allowed' do
        context 'when the transaction is permitted' do
          include_context 'permitted metering handler'

          it 'returns an allowed response' do
            get :check_orchestration_allowed, params: {}, as: :json
            expect(response).to have_http_status(:ok)
            parsed_body = JSON.parse(response.body)
            expect(parsed_body).to eq(
                                     'status'  => 'allowed',
                                     'message' => 'Transaction allowed'
                                   )
          end
        end

        context 'when the transaction is not permitted' do
          before do
            metering_handler_double = instance_double(Handler::MeteringHandler)
            allow(Handler::MeteringHandler).to receive(:new).with(:orchestration).and_return(metering_handler_double)
            allow(metering_handler_double).to receive(:permitted?).and_return(false)
          end

          it 'returns a denied response' do
            get :check_orchestration_allowed, params: {}, as: :json
            expect(response).to have_http_status(:ok)
            parsed_body = JSON.parse(response.body)
            expect(parsed_body).to eq(
                                     'status'  => 'denied',
                                     'message' => 'Transaction limit reached'
                                   )
          end
        end
      end
    end
  end
end
