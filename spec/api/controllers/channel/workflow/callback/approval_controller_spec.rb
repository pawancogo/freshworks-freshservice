# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
require(Rails.root.join('spec/support/channel/approvals/associations_helper.rb'))
module Channel
  module Workflow
    module Callback
      RSpec.describe ApprovalController, type: :controller, v2_controller: true do
        include ::Channel::Internal::AuthHelper
        include ::Channel::Approvals::AssociationsHelper

        before do
          setup
          stub_private_api
          @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
          allow(CloudAdapter::Storage).to receive(:store).and_return(true)
          allow(SidekiqWorker).to receive(:enqueue).and_return(true)
          allow(Rails.logger).to receive(:info)
        end

        describe '#handle_callback' do
          let(:params) do
            {
              approval_groups: [{id: 527, name: 'group 1'}],
              meta_info:
                {
                  account_id: 1741958620,
                  pod: 'poduseast1',
                  region: 'us-east-1',
                  entity_id: 18,
                  entity_type: 'Helpdesk::Ticket',
                  wf_process_id: 'e18e37a7-f460-4992-9fbf-d4e739d793a4',
                  exec_wf_count: 4,
                  wf_jid: '452b5996881a1cd8398a953034130cad',
                  wf_event_trigger_ids: [34],
                  workflow_id: 34,
                  observer_doer_id: @agent.id,
                  observer_type: nil,
                  can_trigger_callback: true,
                  request_id: SecureRandom.uuid
               },
              version: 'private'
            }
          end

          context 'when callback is received' do
            before do
              allow_any_instance_of(described_class).to receive(:validate_idempotency).and_return(nil)
              allow_any_instance_of(described_class).to receive(:get_others_redis_key).and_return(nil)
            end

            it 'stores the meta_info in S3 and enqueues the worker' do
              expect(CloudAdapter::Storage).to receive(:store).with(anything, params[:meta_info].to_json, S3_CONFIG[:bucket])
              expect(SidekiqWorker).to receive(:enqueue).with(::Workflow::ApprovalCallbackWorker, { acts_as_tenant: true, file_key: anything })

              post :handle_callback, params: params, format: :json

              expect(response).to have_http_status(:accepted)
            end

            it 'logs the callback information' do
              expect(Rails.logger).to receive(:info).with("[APPROVAL_CALLBACK] callback for the request_id #{params[:meta_info][:request_id]}")

              post :handle_callback, params: params, format: :json
            end
          end

          context 'when duplicate callback is received' do
            before do
              allow_any_instance_of(described_class).to receive(:validate_idempotency).and_call_original
              allow_any_instance_of(described_class).to receive(:meta_data).and_return(request_id: 'test-id')
              allow_any_instance_of(described_class).to receive(:get_others_redis_key).with(
                Redis::RedisKeys::WORKFLOW_CALLBACK_VALIDATOR % { account_id: Account.current.id, request_id: 'test-id' }
              ).and_return(true)
              allow_any_instance_of(described_class).to receive(:render_request_error).with(:duplicate_callback, :conflict).and_call_original
            end

            it 'returns conflict status' do
              post :handle_callback, params: params, format: :json

              expect(response).to have_http_status(:conflict)
            end
          end
        end

        describe '#allowed_permit_action?' do
          it 'returns false' do
            expect(controller.send(:allowed_permit_action?)).to be_falsey
          end
        end

        describe '#validate_idempotency' do
          it 'checks for duplicate callbacks using Redis' do
            meta_info = { request_id: 'test-id' }
            allow(controller).to receive(:meta_data).and_return(meta_info)
            redis_key = Redis::RedisKeys::WORKFLOW_CALLBACK_VALIDATOR % { account_id: Account.current.id, request_id: 'test-id' }

            expect(controller).to receive(:get_others_redis_key).with(redis_key).and_return(nil)
            expect(controller).to receive(:set_others_redis_key).with(redis_key, true, 900)

            controller.send(:validate_idempotency)
          end
        end

        describe '#meta_data' do
          it 'returns meta_info from params' do
            meta_info = { request_id: 'test-request-id', workflow_id: 123 }
            controller.params = { 'approval': { meta_info: meta_info } }
            expect(JSON.parse(controller.send(:meta_data).to_json).symbolize_keys).to eq(meta_info)
          end
        end

        # BaseController specs
        describe 'BaseController behavior' do
          it 'inherits from ApiApplicationController' do
            expect(described_class.superclass).to eq(BaseController)
            expect(BaseController.superclass).to eq(ApiApplicationController)
          end

          it 'includes InternalServicesConcern' do
            expect(BaseController.included_modules).to include(Channel::Internal::InternalServicesConcern)
          end

          context 'when validate_idempotency is called in BaseController' do
            it 'raises NotImplementedError' do
              base_controller = BaseController.new
              expect { base_controller.send(:validate_idempotency) }.to raise_error(NotImplementedError)
            end
          end

          context 'when allowed_permit_action? is called in BaseController' do
            it 'returns true by default' do
              base_controller = BaseController.new
              expect(base_controller.send(:allowed_permit_action?)).to be_truthy
            end
          end
        end
      end
    end
  end
end
