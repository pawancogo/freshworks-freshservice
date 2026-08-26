# frozen_string_literal: true

require 'spec_helper'
require 'support/channel/internal/auth_helper'

RSpec.describe Channel::Internal::EmailConfigsController, type: :controller, v2_controller: true do
  include Channel::Internal::AuthHelper
  include WorkspaceHelper
  include EmailConfigsTestHelper

  before do
    setup
    stub_private_api
    @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
  end
  let(:expected_response_keys) { %w[id name to_email reply_email active primary_role group_id department_id workspace_id custom_mailbox created_at updated_at] }

  describe 'GET #index' do
    it 'returns a success response' do
      3.times { create_email_config }
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['email_configs'].size).to eq(4)
      expect(parsed_response['email_configs'].first.keys).to match_array(expected_response_keys)
    end

    context 'when workspace_id is not given' do
      it 'returns email_configs of primary workspace' do
        primary_email_config = Workspace.primary_workspace.primary_email_config
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(1)
        expect(parsed_response['email_configs'].first['id']).to eq(primary_email_config.id)
      end
    end

    context 'when workspace_id is given' do
      let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
      before do
        create_email_config(workspace_id: new_it_ws.display_id)
      end

      it 'returns email_configs of given workspace' do
        get :index, params: controller_params(workspace_id: new_it_ws.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(2)
        expect(parsed_response['email_configs'].first['workspace_id']).to eq(new_it_ws.display_id)
      end

      context 'when workspace_id is invalid' do
        it 'returns email_configs of primary workspace' do
          get :index, params: controller_params(workspace_id: Faker::Number.number(digits: 8).to_i)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['email_configs'].size).to eq(1)
          expect(parsed_response['email_configs'].first['workspace_id']).to eq(Workspace.primary_workspace.display_id)
        end
      end
    end

    context 'when all_workspaces is set' do
      let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
      before do
        create_email_config(workspace_id: new_it_ws.display_id)
      end

      it 'returns email_configs of all workspaces when all_workspaces is set as true' do
        get :index, params: controller_params(all_workspaces: true)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(3)
        workspace_ids = parsed_response['email_configs'].collect { |email_config| email_config['workspace_id'] }
        expect(workspace_ids.include?(new_it_ws.display_id)).to eq(true)
        expect(workspace_ids.include?(Workspace.primary_workspace.display_id)).to eq(true)
      end

      it 'returns email_configs of primary workspace when all_workspaces is set as false' do
        get :index, params: controller_params(all_workspaces: false)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(1)
        expect(parsed_response['email_configs'].first['workspace_id']).to eq(Workspace.primary_workspace.display_id)
      end

      it 'returns email_configs of primary workspace when all_workspaces is set as nil' do
        get :index, params: controller_params(all_workspaces: nil)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(1)
        expect(parsed_response['email_configs'].first['workspace_id']).to eq(Workspace.primary_workspace.display_id)
      end
    end

    context 'Fetch Email Configs for all workspaces' do
      let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
      before do
        create_email_config(workspace_id: new_it_ws.display_id)
      end

      it 'should return only unarchived workspaces email_configs when all_workspaces is set as true' do
        new_it_ws.update(state: Workspace::WORKSPACE_STATE[:archived])
        get :index, params: controller_params(all_workspaces: true)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_configs'].size).to eq(1)
        expect(parsed_response['email_configs'].first['workspace_id']).to eq(Workspace.primary_workspace.display_id)
      end
    end

    context 'with filter params' do
      context 'with invalid params' do
        shared_examples 'bad request' do |params, field, value, params_hash = {}|
          it 'should return 400' do
            get :index, params: controller_params(params)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern(field, value, params_hash)])
          end
        end

        include_examples 'bad request', { invalid_param: Faker::Name.name }, 'invalid_param', 'invalid_field'
        include_examples 'bad request', { query_hash: Faker::Number.number }, 'query_hash', 'invalid_value'
        include_examples 'bad request', { query_hash: [Faker::Number.number.to_i] }, 'query_hash', 'invalid_value'
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is', value: nil }].to_json }, 'value', 'blank'
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is' }].to_json }, 'value', 'missing_field'
        include_examples 'bad request', { query_hash: [{ condition: nil, operator: 'is', value: true }].to_json }, 'condition', 'blank'
        include_examples 'bad request', { query_hash: [{ operator: 'is', value: true }].to_json }, 'condition', 'missing_field'
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: nil, value: true }].to_json }, 'operator', 'blank'
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', value: true }].to_json }, 'operator', 'missing_field'
        include_examples 'bad request', { query_hash: [{ condition: Faker::Lorem.word, operator: 'is', value: true }].to_json }, 'condition', 'not_included', { list: EmailConfigFilterConstants::CONDITION_TYPES.join(',') }
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: Faker::Lorem.word, value: true }].to_json }, 'operator', 'not_included', { list: EmailConfigFilterConstants::OPERATORS_LIST.join(',') }
        include_examples 'bad request', { query_hash: [{ condition: 'primary_role', operator: 'is', value: Faker::Lorem.word }].to_json }, 'value', 'datatype_mismatch', { given_data_type: 'String', expected_data_type: 'Boolean', prepend_msg: :input_received }
      end

      context 'with valid params' do
        context 'when primary_role is given' do
          context 'when value is true' do
            it 'should return primary role email configs' do
              query_hash = [{ condition: 'primary_role', operator: 'is', value: true }].to_json
              get :index, params: controller_params(query_hash: query_hash)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['email_configs'].size).to eq(1)
            end
          end

          context 'when value is false' do
            before do
              3.times { create_email_config }
            end

            it 'should return non primary role email configs' do
              query_hash = [{ condition: 'primary_role', operator: 'is', value: false }].to_json
              get :index, params: controller_params(query_hash: query_hash)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['email_configs'].size).to eq(3)
            end
          end
        end

        context 'when active is given' do
          context 'when value is true' do
            it 'should return active email configs' do
              query_hash = [{ condition: 'active', operator: 'is', value: true }].to_json
              get :index, params: controller_params(query_hash: query_hash)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['email_configs'].size).to eq(1)
            end
          end

          context 'when value is false' do
            before do
              email_configs = 3.times.map { create_email_config }
              email_configs.each { |ec| ec.update(active: false) }
            end

            it 'should return inactive email configs' do
              query_hash = [{ condition: 'active', operator: 'is', value: false }].to_json
              get :index, params: controller_params(query_hash: query_hash)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['email_configs'].size).to eq(3)
            end
          end
        end
      end

      context 'with multiple conditions' do
        before do
          3.times { create_email_config }
        end

        it 'should return email configs matching all conditions' do
          query_hash = [
            { condition: 'primary_role', operator: 'is', value: false },
            { condition: 'active', operator: 'is', value: true }
          ].to_json
          get :index, params: controller_params(query_hash: query_hash)[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['email_configs'].size).to eq(3)
        end
      end
    end

    it 'returns email configs within paginated limit' do
      3.times { create_email_config }
      stub_const('EmailConfigFilterConstants::PER_PAGE_LIMIT', 2)
      get :index, params: controller_params[:params]
      expect(response).to have_http_status(:ok)
      expect(parsed_response['email_configs'].size).to eq(2)
    end
  end

  describe 'GET #show' do
    context 'when valid email config id is given' do
      let(:email_config) { create_email_config }

      it 'returns success response' do
        get :show, params: controller_params(id: email_config.id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_config'].keys).to match_array(expected_response_keys)
      end

      context 'when invalid params are given' do
        it 'should return 400' do
          get :show, params: controller_params(id: email_config.id, invalid_param: Faker::Name.name)[:params]
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors']).to match_json_expression([bad_request_error_pattern('invalid_param', 'invalid_field')])
        end
      end
    end

    context 'when invalid email config id is given' do
      it 'returns not found response' do
        get :show, params: controller_params(id: Faker::Number.number(digits: 8).to_i)[:params]
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when workspace_id is given' do
      let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }
      let(:email_config) { create_email_config(workspace_id: new_it_ws.display_id) }

      it 'returns email config of given workspace' do
        get :show, params: controller_params(id: email_config.id, workspace_id: new_it_ws.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['email_config']['workspace_id']).to eq(new_it_ws.display_id)
      end

      context 'when workspace_id is invalid' do
        it 'return not found response' do
          get :show, params: controller_params(id: email_config.id, workspace_id: Faker::Number.number(digits: 8).to_i)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'when email config is not found' do
        it 'returns not found response' do
          get :show, params: controller_params(id: Faker::Number.number(digits: 8).to_i, workspace_id: new_it_ws.display_id)[:params]
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end

  describe '#force_jwt_auth?' do
    context 'when channel_api_jwt_enforced? is true' do
      before do
        allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(true)
      end

      it 'delegates to super (base class behavior)' do
        result = @controller.safe_send(:force_jwt_auth?)
        expect(result).to eq(false)
      end
    end

    context 'when channel_api_jwt_enforced? is false (legacy flow)' do
      before do
        allow(@controller).to receive(:channel_api_jwt_enforced?).and_return(false)
      end

      it 'forces JWT auth' do
        expect(@controller.safe_send(:force_jwt_auth?)).to be true
      end
    end
  end

  context 'JWT Authentication' do
    context 'when no JWT token is provided' do
      before do
        @controller.request.env['HTTP_AUTHORIZATION'] = nil
      end

      it 'returns unauthorized' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when invalid JWT token is provided' do
      before do
        @controller.request.env['HTTP_AUTHORIZATION'] = 'Token invalid-token'
      end

      it 'returns unauthorized' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when blank JWT token is provided' do
      before do
        @controller.request.env['HTTP_AUTHORIZATION'] = ''
      end

      it 'returns unauthorized' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when valid JWT token is provided' do
      it 'allows access and returns success' do
        get :index, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
