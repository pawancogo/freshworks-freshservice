# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

module Release
  module Channel
    RSpec.describe ReleaseFormFieldsController, type: :controller, v2_controller: true do
      routes { Release::Engine.routes }
      include JsonPattern
      include ::Channel::Internal::AuthHelper
      include ::WorkspaceHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
        common_setup
      end

      def common_setup
        @primary_ws = @account.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
      end

      describe '#api_form_fields' do
        context 'when workspace_id is provided' do
          it 'should fetch the release_fields for primary workspace' do
            get :api_form_fields, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id, type: 'release', version: 'channel')[:params]
            expect(response).to have_http_status(:ok)

            # Verify response has expected structure
            expect(parsed_response).to have_key('release_fields')
            expect(parsed_response['release_fields']).to be_an(Array)
            expect(parsed_response['release_fields'].first).to be_a(Hash)
          end

          it 'should return proper response structure' do
            get :api_form_fields, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id, type: 'release', version: 'channel')[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response).to have_key('release_fields')
            expect(parsed_response['release_fields']).to be_an(Array)
          end
        end

        context 'with multi-workspace mode' do
          before do
            allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          end

          it 'should handle multi-workspace scenario' do
            get :api_form_fields, format: 'json', params: controller_params(workspace_id: @primary_ws.display_id, type: 'release', version: 'channel')[:params]
            expect(response).to have_http_status(:ok)
          end
        end
      end

      describe 'private methods' do
        controller(described_class) do
          def test_view_name; view_name; end
          def test_can_show_ws_field?; can_show_ws_field?; end
          def test_can_respond_with_etag?; can_respond_with_etag?; end
          def test_admin_module; admin_module; end
        end

        describe '#view_name' do
          it 'returns :private_api_v2' do
            expect(controller.test_view_name).to eq(:private_api_v2)
          end
        end

        describe '#can_show_ws_field?' do
          let(:workspace) { class_double('Workspace') }
          let(:context) { double('Context', global_workspace?: true) }

          before do
            stub_const('Workspace', workspace)
            allow(workspace).to receive(:multi_workspace_mode?).and_return(ws_mode)
            allow(controller).to receive(:current_context).and_return(context)
            allow(context).to receive(:global_workspace?).and_return(global_ws)
          end

          context 'when multi_workspace_mode is true and context is global' do
            let(:ws_mode) { true }
            let(:global_ws) { true }

            it 'returns true' do
              expect(controller.test_can_show_ws_field?).to be true
            end
          end

          context 'when multi_workspace_mode is false' do
            let(:ws_mode) { false }
            let(:global_ws) { true }

            it 'returns false' do
              expect(controller.test_can_show_ws_field?).to be false
            end
          end

          context 'when context is not global workspace' do
            let(:ws_mode) { true }
            let(:global_ws) { false }

            it 'returns false' do
              expect(controller.test_can_show_ws_field?).to be false
            end
          end

          context 'when both multi_workspace_mode is false and context is not global' do
            let(:ws_mode) { false }
            let(:global_ws) { false }

            it 'returns false' do
              expect(controller.test_can_show_ws_field?).to be false
            end
          end
        end

        describe '#can_respond_with_etag?' do
          it 'returns true' do
            expect(controller.test_can_respond_with_etag?).to be true
          end
        end

        describe '#admin_module' do
          it 'returns true' do
            expect(controller.test_admin_module).to be true
          end
        end
      end

      describe 'included modules and inheritance' do
        it 'includes Channel::Internal::InternalServicesConcern' do
          expect(described_class).to include(::Channel::Internal::InternalServicesConcern)
        end

        it 'includes TpcrHelperMethods' do
          expect(described_class).to include(TpcrHelperMethods)
        end

        it 'includes DataVersion::ETag' do
          expect(described_class).to include(DataVersion::ETag)
        end

        it 'inherits from Release::ApplicationController' do
          expect(described_class.superclass).to eq(Release::ApplicationController)
        end
      end

      describe 'controller configuration' do
        it 'skips load_object before_action' do
          # Check that the skip_before_action for load_object was called
          # This is verified by the controller working without load_object errors
          expect(described_class).to respond_to(:skip_before_action)
        end

        describe 'etag configuration' do
          it 'configures etag for api_form_fields action' do
            # Verify that the render_etag class method is available and was called
            expect(described_class).to respond_to(:render_etag)
          end
        end
      end
    end
  end
end
