# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::Channel::MaintenanceWindowsController, type: :controller, v2_controller: true do
  include WorkspaceHelper
  include WorkspacesHelper
  include Change::ChangeWindowsTestHelper
  routes { StatusPage::Engine.routes }

  before(:each) do
    @account.features.status_page.create
  end

  describe '#update' do
    let(:maintenance_window) { create_change_window({ type: Itil::ChangeEvent::EVENT_TYPES[:maintenance_window], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }
    let(:ref_id) { Faker::Number.number(digits: 8).to_i }

    context 'with successful authentication' do
      before do
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'status_page', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('status_page'))}"
      end

      context 'with valid params' do
        it 'successfully sets status_page_ref_id' do
          put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:success)
          maintenance_window.reload
          expect(maintenance_window.status_page_ref_id).to eq(ref_id)
        end

        context 'when status_page_ref_id is null' do
          let(:maintenance_window) { create_change_window({ status_page_ref_id: ref_id, type: Itil::ChangeEvent::EVENT_TYPES[:maintenance_window], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }

          it 'successfully nullifies status_page_ref_id with ws id present in params' do
            put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
            expect(response).to have_http_status(:success)
            maintenance_window.reload
            expect(maintenance_window.status_page_ref_id).to be_nil
          end
        end
      end

      context 'with invalid params' do
        it 'responds not found for invalid maintenance_window id' do
          put :update, params: { id: -1, maintenance_window: { status_page_ref_id: ref_id } }, format: :json
          expect(response).to have_http_status(:not_found)
        end

        it 'responds bad request for invalid param' do
          put :update, params: { id: maintenance_window.id, maintenance_window: { priority: rand(1..4) } }, format: :json
          expect(response).to have_http_status(:bad_request)
        end

        it 'responds not found for invalid maintenance_window id and ws_id present' do
          put :update, params: { id: -1, maintenance_window: { status_page_ref_id: ref_id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:not_found)
        end

        it 'responds bad request for invalid param and ws_id present' do
          put :update, params: { id: maintenance_window.id, maintenance_window: { priority: rand(1..4), workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'for ESM enabled accounts' do
        before do

          @primary_workspace = Workspace.primary_workspace.make_current
          @it_ws = create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] })
          allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
          allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(true)
        end

        let(:ws_maintenance_window) { create_change_window({ type: Itil::ChangeEvent::EVENT_TYPES[:maintenance_window], workspace_id: @primary_workspace.display_id }) }

        it 'responds not found when given workspace id is not found' do
          put :update, params: { id: ws_maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id, workspace_id: Faker::Number.number(digits: 8) } }, format: :json
          expect(response).to have_http_status(:not_found)
          expect(parsed_response['errors']).to eq('Workspace not found')
        end

        it 'responds with forbidden when maintenance_window is not found in the current workspace' do
          put :update, params: { id: ws_maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id, workspace_id: @it_ws.display_id } }, format: :json
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['errors']).to eq('Provided workspace does not contain this disruption')
        end

        it 'successfully sets status_page_ref_id' do
          put :update, params: { id: ws_maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id, workspace_id: @primary_workspace.display_id } }, format: :json
          expect(response).to have_http_status(:success)
          expect(ws_maintenance_window.reload.status_page_ref_id).to eq(ref_id.to_i)
        end

        context 'when mw is in the same workspace as status page mw' do
          it 'successfully nullifies status_page_ref_id' do
            ws_maintenance_window.status_page_ref_id = Faker::Number.number(digits: 8)
            ws_maintenance_window.workspace = @it_ws
            ws_maintenance_window.save
            put :update, params: { id: ws_maintenance_window.id, maintenance_window: { status_page_ref_id: nil, workspace_id: @primary_workspace.display_id } }, format: :json
            expect(response).to have_http_status(:success)
            expect(ws_maintenance_window.reload.status_page_ref_id).to be_nil
          end
        end

        context 'when mw is in a different workspace as status page mw' do
          it 'successfully nullifies status_page_ref_id' do
            ws_maintenance_window.status_page_ref_id = Faker::Number.number(digits: 8)
            ws_maintenance_window.save
            put :update, params: { id: ws_maintenance_window.id, maintenance_window: { status_page_ref_id: nil, workspace_id: @it_ws.display_id } }, format: :json
            expect(response).to have_http_status(:ok)
            expect(ws_maintenance_window.reload.status_page_ref_id).to be_nil
          end
        end
      end

      context 'when status_page_ref_id is null' do
        let(:maintenance_window) { create_change_window({ status_page_ref_id: ref_id, type: Itil::ChangeEvent::EVENT_TYPES[:maintenance_window], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) }
        let!(:module_mapping) { StatusPage::ModuleMapping.create!(module: maintenance_window, status_page_id: 1, disruption_id: ref_id, account_id: @account.id) }

        it 'deletes module mappings and nullifies status_page_ref_id' do
          expect(StatusPage::ModuleMapping.count).to eq(1)
          put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }, format: :json
          expect(response).to have_http_status(:success)
          maintenance_window.reload
          expect(maintenance_window.status_page_ref_id).to be_nil
          expect(StatusPage::ModuleMapping.count).to eq(0)
        end
      end
    end

    context 'with invalid authentication' do
      it 'with nil responds forbidden' do
        request.headers['Authorization'] = nil
        put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id } }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'with non-token header responds forbidden' do
        request.headers['Authorization'] = "Bearer #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
        put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id } }, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      shared_examples 'invalid_token' do |label, auth_key|
        it "with #{label} responds Unauthorized" do
          request.headers['Authorization'] = auth_key
          put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id } }, format: :json
          expect(response).to have_http_status(:unauthorized)
        end
      end

      include_examples 'invalid_token', 'non jwt token', 'Token LoremIpsum'
      include_examples 'invalid_token', 'jwt with invalid secret', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc + 5.days }, 'abcd')}"
      include_examples 'invalid_token', 'jwt with invalid issuer', "Token #{JWT.encode({ iss: 'abcd', exp: Time.now.utc + 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
      include_examples 'invalid_token', 'expired token', "Token #{JWT.encode({ iss: 'status_page', exp: Time.now.utc - 5.days }, ::AuthHelper.get_service_secret('status_page'))}"
    end

    context 'when feature not present' do
      it 'renders forbidden when status page feature is not present' do
        @account.features.status_page.destroy!
        request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'status_page', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('status_page'))}"
        put :update, params: { id: maintenance_window.id, maintenance_window: { status_page_ref_id: ref_id } }, format: :json
        expect(response).to have_http_status(:forbidden)
      ensure
        @account.features.status_page.create
      end
    end

  end
end
