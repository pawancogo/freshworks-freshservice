# frozen_string_literal: true
require 'rspec'
require 'spec_helper'
module Channel
  RSpec.describe CentralPayloadController, type: :controller, v2_controller: true do
    include Itil::ChangeHelper

    before do
      setup
    end

    describe '#callback' do
      before_all do
        @change = create_change
      end

      def payload
        {
          applied_action: 'disassociate',
          applied_entity: 'pull_request',
          data: [
            {
              id: 141,
              url: 'https://azurecom/work-item/141'
            },
            {
              id: 142,
              url: 'https://azurecom/work-item/142'
            }
          ]
        }
      end

      context 'when original-user is present in the headers' do
        it 'should set original user' do
          request.headers['original-user'] = Account.current.users.last.id
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id,
                                                            version: 'channel', central_payload: payload })
          assert_response(:accepted)
          expect(Current.original_user).to eq(Account.current.users.last.id)
        end
      end

      context 'when original-user is not present in the headers' do
        it 'should not set original user' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id,
                                                            version: 'channel', central_payload: payload })
          assert_response(:accepted)
          expect(Current.original_user).to be_nil
        end
      end

      context 'when proper parameters are provided' do
        it 'should return accepted response' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id, version: 'channel', central_payload: payload })
          assert_response(:accepted)
        end

        context 'but item does not respond to devops_push_to_central' do
          it 'should return accepted response' do
            allow_any_instance_of(Itil::Change).to receive(:respond_to?).and_call_original
            allow_any_instance_of(Itil::Change).to receive(:respond_to?).with(:devops_push_to_central).and_return(false)
            allow(Bullet::Detector::NPlusOneQuery).to receive(:add_impossible_object).and_return(false)
            post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id, version: 'channel', central_payload: payload })
            assert_response(:accepted)
          end
        end
      end

      context 'when extra parameters are provided' do
        it 'should return error response' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id, version: 'channel', central_payload: payload.merge(extra_param: 'extra_param') })
          assert_response(:bad_request)
        end
      end

      context 'when parameters are invalid' do
        it 'should return error response' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id, version: 'channel', central_payload: { some_param: 'dummy' } })
          assert_response(:bad_request)
        end

        it 'should return error response' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: @change.id, version: 'channel', central_payload: payload.except(:applied_action) })
          assert_response(:bad_request)
        end
      end

      context 'when module object is not found' do
        it 'should return error response' do
          post :callback, params: controller_params.merge({ format: :json, module: 'change', id: 12345, version: 'channel', central_payload: payload })
          assert_response(:not_found)
        end
      end
    end
  end
end
