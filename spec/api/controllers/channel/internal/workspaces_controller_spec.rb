# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe WorkspacesController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include Itil::AttachmentHelper
      include WorkspacesHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'WorkspacesController core logic' do
        let(:account) { double('Account', workspaces: double('Workspaces')) }
        let(:controller_instance) { described_class.new }
        let(:visible_scope) { double('VisibleScope') }
        let(:workspace) { double('Workspace', display_id: 'abc123') }

        before do
          allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(params_hash))
          allow(controller_instance).to receive(:current_account).and_return(account)
          allow(account.workspaces).to receive(:visible).and_return(visible_scope)
        end

        describe '#determine_view_name' do
          subject { controller_instance.send(:determine_view_name) }

          context 'when field_name param is present' do
            let(:params_hash) { { field_name: 'id' } }
            it { is_expected.to eq(:channel_api_workflow_workspace) }
          end

          context 'when field_name param is absent' do
            let(:params_hash) { {} }
            it { is_expected.to eq(:public_api_v2) }
          end
        end

        describe '#load_object' do
          let(:params_hash) { { id: 'abc123' } }
          it 'assigns @item if found' do
            expect(visible_scope).to receive(:find_by).with(display_id: 'abc123').and_return(workspace)
            controller_instance.send(:load_object)
            expect(controller_instance.instance_variable_get(:@item)).to eq(workspace)
          end

          it 'calls log_and_render_404 if not found' do
            expect(visible_scope).to receive(:find_by).with(display_id: 'abc123').and_return(nil)
            expect(controller_instance).to receive(:log_and_render_404) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
            controller_instance.send(:load_object)
          end
        end

        describe '#scoper' do
          let(:params_hash) { {} }
          it 'returns current_account.workspaces' do
            expect(controller_instance.send(:scoper)).to eq(account.workspaces)
          end
        end

        describe '#fetch_by_ids' do
          context 'when field_name is present and is id' do
            let(:params_hash) { { field_name: 'id', ids: '1,2,3' } }
            it 'queries by id' do
              expect(visible_scope).to receive(:where).with(id: %w[1 2 3])
              controller_instance.send(:fetch_by_ids)
            end
          end

          context 'when field_name is present and is id but ids is empty' do
            let(:params_hash) { { field_name: 'id', ids: '' } }
            it 'returns empty array' do
              expect(controller_instance.send(:fetch_by_ids)).to eq([])
            end
          end

          context 'when field_name is absent' do
            let(:params_hash) { { ids: 'abc,def' } }
            it 'queries by display_id' do
              expect(visible_scope).to receive(:where).with(display_id: %w[abc def])
              controller_instance.send(:fetch_by_ids)
            end
          end

          context 'when ids param is empty' do
            let(:params_hash) { { ids: '' } }
            it 'returns empty array' do
              expect(controller_instance.send(:fetch_by_ids)).to eq([])
            end
          end
        end

        describe '#validate_field_name_param' do
          context 'when field_name param is present with valid value' do
            let(:params_hash) { { field_name: 'id' } }
            it 'calls super to validate field name' do
              # Should not raise any errors for valid field_name
              expect { controller_instance.send(:validate_field_name_param) }.to_not raise_error
            end
          end

          context 'when field_name param is present with invalid value' do
            let(:params_hash) { { field_name: 'invalid_field' } }
            it 'calls super and renders error for invalid field name' do
              expect(controller_instance).to receive(:render_error_and_return).with(:invalid_field_name, :bad_request)
              controller_instance.send(:validate_field_name_param)
            end
          end

          context 'when field_name param is not present' do
            let(:params_hash) { {} }
            it 'does not call super validation' do
              expect(controller_instance).to_not receive(:render_error_and_return)
              expect { controller_instance.send(:validate_field_name_param) }.to_not raise_error
            end
          end
        end

        describe '#fetch_workspaces' do
          let(:params_hash) { { ids: 'ws1,ws2' } }

          before do
            allow(controller_instance).to receive(:params).and_return(ActionController::Parameters.new(params_hash))
            allow(controller_instance).to receive(:current_account).and_return(account)
            allow(account.workspaces).to receive(:visible).and_return(visible_scope)
          end

          context 'when field_name is present and is id' do
            let(:params_hash) { { field_name: 'id', ids: '1,2' } }
            let(:workspaces_result) { [double('Workspace')] }

            it 'calls fetch_by_ids and renders with channel_api_workflow_workspace view' do
              expect(controller_instance).to receive(:fetch_by_ids).and_return(workspaces_result)
              expect(WorkspaceBlueprint).to receive(:render_as_hash)
                .with(workspaces_result, { view: :channel_api_workflow_workspace, root: :workspaces })
                .and_return({ workspaces: [] })
              expect(controller_instance).to receive(:render).with('/response')

              controller_instance.send(:fetch_workspaces)
            end
          end

          context 'when field_name is absent' do
            let(:params_hash) { { ids: 'ws1,ws2' } }
            let(:workspaces_result) { [double('Workspace')] }

            it 'calls fetch_by_ids and renders with public_api_v2 view' do
              expect(controller_instance).to receive(:fetch_by_ids).and_return(workspaces_result)
              expect(WorkspaceBlueprint).to receive(:render_as_hash)
                .with(workspaces_result, { view: :public_api_v2, root: :workspaces })
                .and_return({ workspaces: [] })
              expect(controller_instance).to receive(:render).with('/response')

              controller_instance.send(:fetch_workspaces)
            end
          end
        end

        describe '#index' do
          let(:params_hash) { {} }

          context 'when user-context is not present' do

            it 'should return all workspaces in account' do
              get :index, params: controller_params({})[:params]
              assert_response 200
              actual_response = parse_response(response.body)
              expected_response = channel_index_api_response_pattern(@account.workspaces)
              expect(actual_response).to eq(JSON.parse(expected_response.to_json))
            end

          end

          context 'when user-context is present' do

            it 'should return all workspaces for admin user' do
              @request.headers['run-as-user'] = @agent&.id # admin user
              get :index, params: controller_params({})[:params]
              assert_response 200
              actual_response = parse_response(response.body)
              expected_workspaces = @account.workspaces.where.not(display_id: Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID)
              expected_response = channel_index_api_response_pattern(expected_workspaces)
              expect(actual_response).to eq(JSON.parse(expected_response.to_json))
            end

            it 'should return only workspaces which agent is not part of' do
              new_hr_ws = @account.workspaces.create({ name: Faker::Name.name, account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr]})
              role = Role.find_by(name: 'IT Agent')
              new_user = add_agent_to_account(@account, { first_name: Faker::Name.first_name, last_name: Faker::Name.last_name, email: Faker::Internet.email, active: true, user_roles_attributes: [{role_id: role.id, workspace_id: new_hr_ws.display_id }]}).user
              new_user.workspace_privileges.new({ user_id: new_user.id, workspace_id: new_hr_ws.display_id }).save!
              @request.headers['run-as-user'] = new_user.id
              get :index, params: controller_params({})[:params]
              assert_response 200
              actual_response = parse_response(response.body)
              expected_response = channel_index_api_response_pattern([new_hr_ws])
              expect(actual_response).to eq(JSON.parse(expected_response.to_json))
            end
          end

        end
      end
    end
  end
end
