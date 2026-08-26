# frozen_string_literal: true

require 'spec_helper'

describe ::Support::V2::PostIncidentReportsController, type: :controller do
  include TicketHelper
  include APIAuthHelper
  include RolesHelper
  include WorkspaceHelper
  include(::WorkspacesHelper)

  setup :activate_authlogic

  before_all do
    # Setup workspace once for all tests
    @workspace = @account.workspaces.find_or_create_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) do |ws|
      ws.name = 'IT'
      ws.account_id = @account.id
      ws.state = Workspace::WORKSPACE_STATE[:active]
      ws.template_type = Workspace::TEMPLATE_TYPE[:it]
      ws.primary = 1
    end

    # Create user once for all tests
    @user = create_dummy_customer
  end

  before do
    allow_any_instance_of(::Account).to receive(:support_v2?).and_return(true)
    allow(CloudAdapter::Storage).to receive(:store)

    # Enable major incident feature if not already enabled
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end

    @account.make_current
    @user.make_current
  end

  before(:each) { stub_private_api }

  let(:pir_list_keys) { %w[id subject created_at] }
  let(:pir_show_keys) do
    %w[id subject content_html created_at updated_at updated_by workspace_id
       post_incident_report_template_id is_related_incident_enabled ticket_id state]
  end

  def create_post_incident_report_with_ticket(params = {})
    Current::MajorIncident.mim_event!
    workspace_id = params[:workspace_id] || @workspace.display_id
    ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: workspace_id)
    FactoryBot.create(:post_incident_report,
                      ticket_id: ticket.id,
                      workspace_id: ticket.workspace_id,
                      subject: params[:subject] || Faker::Lorem.sentence,
                      content_html: params[:content_html] || '<p>Test content</p>',
                      updated_by: params[:updated_by] || @user.id)
  ensure
    RequestStore[:mim_event] = nil
  end

  def share_pir_with_user(pir, user)
    Itil::Sharer.create!(
      account_id: @account.id,
      user_id: user.id,
      module_type: Ticket::PostIncidentReportFilter::PIR_MODULE_TYPE_ENUM_VALUE,
      module_id: pir.id
    )
  end

  def setup_workspace_stubs
    ensure_workspace_persisted
    workspace_display_id = @workspace.display_id.to_i

    allow(Account).to receive(:current).and_return(@account)
    allow(User).to receive(:current).and_return(@user)

    stub_workspace_methods(workspace_display_id)
    stub_account_methods
    stub_controller_methods
    stub_user_group_methods
  end

  def ensure_workspace_persisted
    @workspace.save! unless @workspace.persisted?
    @workspace.reload
  end

  def stub_workspace_methods(workspace_display_id)
    allow(@account).to receive(:workspaces_from_cache).and_return([@workspace])
    allow(@workspace).to receive(:it_like_template?).and_return(true)
    allow(@workspace).to receive(:display_id).and_return(workspace_display_id)
    allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([workspace_display_id])
  end

  def stub_account_methods
    allow(@account).to receive(:secret_groups_enabled?).and_return(false)
  end

  def stub_controller_methods
    controller_class = Support::V2::PostIncidentReportsController
    allow_any_instance_of(controller_class).to receive(:current_user).and_return(@user)
    allow_any_instance_of(controller_class).to receive(:current_account).and_return(@account)
    stub_portal_methods
  end

  def stub_portal_methods
    portal = @account.main_portal_from_cache || @account.portals.first || create_test_portal
    allow_any_instance_of(Support::V2::PostIncidentReportsController).to receive(:current_portal).and_return(portal)
    allow(portal).to receive(:make_current).and_return(true)
    allow(portal).to receive(:try_it_out?).and_return(false)
  end

  def create_test_portal
    @account.portals.create!(name: 'Test Portal', main_portal: true)
  end

  def stub_user_group_methods
    allow(@user).to receive(:unaccessible_group_ids_for_user_or_agent).and_return([])
    allow(@user).to receive(:unaccessible_group_ids_to_user).and_return([])
  end

  def setup_user_with_manage_tickets
    workspace_display_id = @workspace.display_id.to_i
    # Stub on @user since current_user returns @user (stubbed in setup_workspace_stubs)
    allow(@user).to receive(:privileged_workspace_from_cache).and_return(
      manage_tickets: [workspace_display_id]
    )
    allow(@user).to receive(:user_workspace_ids).with(:manage_tickets).and_return([workspace_display_id])
    allow(@user).to receive(:agent?).and_return(true)
    allow(@user).to receive(:accessible_workspace_ids).and_return([workspace_display_id])
    allow(@user).to receive(:member_workspace_ids).and_return([workspace_display_id])
  end

  def setup_user_without_manage_tickets
    # Stub on @user since current_user returns @user (stubbed in setup_workspace_stubs)
    allow(@user).to receive(:privileged_workspace_from_cache).and_return(manage_tickets: [])
    allow(@user).to receive(:agent?).and_return(false)
    allow(@user).to receive(:member_workspace_ids).and_return([])
  end

  describe '#index' do
    context 'when user is not logged in' do
      it 'returns unauthorized' do
        get :index, params: { page: 1 }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when user is logged in' do
      before(:each) do
        log_in(@user)
        setup_workspace_stubs
      end

      context 'when user has manage_tickets privilege' do
        before(:each) do
          setup_user_with_manage_tickets
        end

        context 'with all filter' do
          it 'returns list of PIRs' do
            pir1 = create_post_incident_report_with_ticket
            pir2 = create_post_incident_report_with_ticket

            # Verify PIRs are created with correct workspace_id
            expect(pir1.workspace_id).to eq(@workspace.display_id)
            expect(pir2.workspace_id).to eq(@workspace.display_id)

            get :index, params: { page: 1, filter: 'all' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
            expect(json_response['filter_list']).to be_present
            expect(json_response['sort_list']).to be_present
            expect(json_response['sort_type_list']).to be_present
            expect(json_response['meta']).to be_present
            expect(json_response['post_incident_reports'].size).to be >= 2
            expect(json_response['post_incident_reports'].first.keys).to match_array(pir_list_keys)
          end
        end

        context 'with shared_with_me filter' do
          it 'returns only PIRs shared with user' do
            pir1 = create_post_incident_report_with_ticket
            _pir2 = create_post_incident_report_with_ticket
            share_pir_with_user(pir1, @user)

            get :index, params: { page: 1, filter: 'pirs_shared_with_me' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports'].size).to eq(1)
            expect(json_response['post_incident_reports'].first['id']).to eq(pir1.display_id)
          end

          context 'when PIR is in unrestricted workspace' do
            it 'returns shared PIR regardless of workspace accessibility' do
              # Create an unrestricted workspace
              unrestricted_workspace = @account.workspaces.create!(
                name: 'Unrestricted Workspace',
                account_id: @account.id,
                state: Workspace::WORKSPACE_STATE[:active],
                template_type: Workspace::TEMPLATE_TYPE[:it],
                restricted: false
              )
              unrestricted_workspace.reload

              # Ensure Account.current is set
              allow(Account).to receive(:current).and_return(@account)

              # Create PIR in unrestricted workspace
              pir = create_post_incident_report_with_ticket(workspace_id: unrestricted_workspace.display_id)
              share_pir_with_user(pir, @user)

              get :index, params: { page: 1, filter: 'pirs_shared_with_me' }, format: :json
              expect(response).to have_http_status(:ok)
              json_response = parse_json(response)
              expect(json_response['post_incident_reports'].size).to eq(1)
              expect(json_response['post_incident_reports'].first['id']).to eq(pir.display_id)
            end
          end

          context 'when PIR is in restricted workspace' do
            it 'returns shared PIR regardless of workspace accessibility' do
              # Create a restricted workspace
              restricted_workspace = @account.workspaces.create!(
                name: 'Restricted Workspace',
                account_id: @account.id,
                state: Workspace::WORKSPACE_STATE[:active],
                template_type: Workspace::TEMPLATE_TYPE[:it],
                restricted: true
              )
              restricted_workspace.reload

              # Ensure Account.current is set
              allow(Account).to receive(:current).and_return(@account)

              # Create PIR in restricted workspace
              pir = create_post_incident_report_with_ticket(workspace_id: restricted_workspace.display_id)
              share_pir_with_user(pir, @user)

              get :index, params: { page: 1, filter: 'pirs_shared_with_me' }, format: :json
              expect(response).to have_http_status(:ok)
              json_response = parse_json(response)
              expect(json_response['post_incident_reports'].size).to eq(1)
              expect(json_response['post_incident_reports'].first['id']).to eq(pir.display_id)
            end
          end
        end

        context 'with pagination' do
          it 'returns paginated results' do
            12.times { create_post_incident_report_with_ticket }

            get :index, params: { page: 1, per_page: 10, filter: 'all' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports'].size).to eq(10)
            expect(json_response['meta']['current_page']).to eq(1)
            expect(json_response['meta']['total_entries']).to eq(12)
          end
        end

        context 'with sorting' do
          it 'sorts by updated_at when specified' do
            pir1 = create_post_incident_report_with_ticket
            _pir2 = create_post_incident_report_with_ticket
            # Using update_column to bypass validations and callbacks for test performance
            pir1.update_column(:updated_at, Time.current + 2.hours)

            get :index, params: { page: 1, filter: 'all', order_by: 'updated_at', order_type: 'desc' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports'].first['id']).to eq(pir1.display_id)
          end

          it 'sorts by created_at when specified' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, filter: 'all', order_by: 'created_at', order_type: 'desc' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
          end
        end

        context 'with invalid order_by' do
          it 'returns unprocessable entity when order_by is invalid' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, filter: 'all', order_by: 'invalid_column' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('order_by')
          end
        end

        context 'with invalid order_type' do
          it 'returns unprocessable entity when order_type is invalid' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, filter: 'all', order_by: 'created_at', order_type: 'invalid' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('order_type')
          end
        end

        context 'with blank page parameter' do
          it 'returns list when page parameter is missing' do
            create_post_incident_report_with_ticket

            get :index, params: { filter: 'all' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
          end

          it 'returns list when page parameter is empty string' do
            create_post_incident_report_with_ticket

            get :index, params: { page: '', filter: 'all' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
          end
        end

        context 'with invalid page parameter' do
          it 'returns unprocessable entity when page is invalid string' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 'abc', filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('page')
          end

          it 'returns unprocessable entity when page is zero' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 0, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('page')
          end

          it 'returns unprocessable entity when page is negative' do
            create_post_incident_report_with_ticket

            get :index, params: { page: -1, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('page')
          end

          it 'returns unprocessable entity when page exceeds max' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 10_001, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('page')
          end
        end

        context 'with invalid per_page parameter' do
          it 'returns unprocessable entity when per_page is invalid string' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, per_page: 'abc', filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('per_page')
          end

          it 'returns unprocessable entity when per_page is zero' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, per_page: 0, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('per_page')
          end

          it 'returns unprocessable entity when per_page is negative' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, per_page: -1, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('per_page')
          end

          it 'returns unprocessable entity when per_page exceeds max' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, per_page: 11, filter: 'all' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('per_page')
          end
        end

        context 'with invalid filters' do
          it 'returns unprocessable entity when filter is invalid' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, filter: 'invalid_filter' }, format: :json
            expect(response).to have_http_status(:unprocessable_entity)
            json_response = parse_json(response)
            expect(json_response['error']).to include('filter')
          end
        end

        context 'with blank filter' do
          it 'returns list with default filters applied when filter is missing' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1 }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
          end

          it 'returns list with default filters applied when filter is empty string' do
            create_post_incident_report_with_ticket

            get :index, params: { page: 1, filter: '' }, format: :json
            expect(response).to have_http_status(:ok)
            json_response = parse_json(response)
            expect(json_response['post_incident_reports']).to be_an(Array)
          end
        end
      end

      context 'when user does not have manage_tickets privilege' do
        before(:each) do
          setup_user_without_manage_tickets
        end

        it 'returns empty list for all filter' do
          create_post_incident_report_with_ticket

          get :index, params: { page: 1, filter: 'all' }, format: :json
          expect(response).to have_http_status(:ok)
          json_response = parse_json(response)
          expect(json_response['post_incident_reports']).to be_empty
        end
      end
    end
  end

  describe '#show' do
    context 'when user is not logged in' do
      it 'responds with unauthorized' do
        get :show, params: { id: 1 }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when user is logged in' do
      before(:each) do
        log_in(@user)
        setup_workspace_stubs
      end

      context 'when user has manage_tickets privilege' do
        before(:each) do
          setup_user_with_manage_tickets
        end

        it 'redirects to agent portal' do
          pir = create_post_incident_report_with_ticket
          share_pir_with_user(pir, @user)

          get :show, params: { id: pir.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          json_response = parse_json(response)
          expect(json_response['redirect']).to be true
          expect(json_response['location']).to include("/a/tickets/#{pir.ticket.display_id}/post-incident-report")
        end
      end

      context 'when user does not have manage_tickets privilege' do
        before(:each) do
          setup_user_without_manage_tickets
        end

        context 'when share is revoked' do
          it 'responds with forbidden' do
            pir = create_post_incident_report_with_ticket
            # Share entry was deleted (revoked)
            # User doesn't have manage_tickets, so should get 403

            get :show, params: { id: pir.display_id }, format: :json
            expect(response).to have_http_status(:forbidden)
          end
        end

        context 'when user does not have access' do
          it 'responds with forbidden' do
            other_user = add_new_user(@account)
            pir = create_post_incident_report_with_ticket(updated_by: other_user.id)

            get :show, params: { id: pir.display_id }, format: :json
            expect(response).to have_http_status(:forbidden)
          end
        end
      end

      context 'with invalid id parameter' do
        # Note: Route constraint only allows numeric IDs, so we can only test numeric invalid values
        it 'returns unprocessable entity when id is zero' do
          get :show, params: { id: 0 }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          json_response = parse_json(response)
          expect(json_response['error']).to include('id')
        end
      end

      context 'when PIR is not found' do
        # Test removed - functionality not yet implemented
      end
    end
  end

  describe 'when major_incident feature is not enabled' do
    before do
      log_in(@user)
      setup_workspace_stubs
      setup_user_with_manage_tickets
      @account.features.major_incident&.destroy
      @account.reset_feature_from_cache_variable
    end

    describe '#index' do
      it 'returns forbidden' do
        get :index, params: { page: 1, filter: 'all' }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe '#show' do
      it 'returns forbidden before loading the PIR' do
        get :show, params: { id: 1 }, format: :json
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe Support::V2::PostIncidentReportParamsValidation do
    describe '#valid?' do
      context 'when id is missing' do
        it 'adds error for missing id' do
          validation = described_class.new('action' => 'show', 'id' => nil)
          expect(validation.valid?).to be false
          expect(validation.errors_array).to include(
            hash_including(field: Support::V2::PostIncidentReportConstants::ERROR_FIELD_MISSING_REQUIRED_PARAMETER)
          )
        end

        it 'adds error for blank id' do
          validation = described_class.new('action' => 'show', 'id' => '')
          expect(validation.valid?).to be false
          expect(validation.errors_array).to include(
            hash_including(field: Support::V2::PostIncidentReportConstants::ERROR_FIELD_MISSING_REQUIRED_PARAMETER)
          )
        end
      end

      context 'when validate_custom_numericality receives invalid string' do
        it 'adds error for string that converts to 0' do
          validation = described_class.new('action' => 'index', 'page' => 'abc')
          expect(validation.valid?).to be false
          expect(validation.errors_array).to include(
            hash_including(field: Support::V2::PostIncidentReportConstants::ERROR_FIELD_INVALID_PAGE)
          )
        end
      end

      context 'when validate_custom_numericality receives non-integer value' do
        it 'adds error for float value' do
          validation = described_class.new('action' => 'index', 'page' => 1.5)
          expect(validation.valid?).to be false
          expect(validation.errors_array).to include(
            hash_including(field: Support::V2::PostIncidentReportConstants::ERROR_FIELD_INVALID_PAGE)
          )
        end
      end
    end

    describe '#errors_array' do
      context 'when errors is nil' do
        it 'returns empty array' do
          validation = described_class.new('action' => 'index')
          allow(validation).to receive(:errors).and_return(nil)
          expect(validation.errors_array).to eq([])
        end
      end

      context 'when errors is blank' do
        it 'returns empty array' do
          validation = described_class.new('action' => 'index')
          allow(validation).to receive(:errors).and_return([])
          expect(validation.errors_array).to eq([])
        end
      end

      context 'when errors array contains nil or blank errors' do
        it 'skips nil and blank errors' do
          validation = described_class.new('action' => 'index', 'page' => 'abc')
          validation.valid? # Trigger validation to create errors

          # Get the actual errors object and a real error
          errors_obj = validation.errors
          real_error = errors_obj.first

          # Create an array with nil, blank, and real error to test the skip logic
          # We need to make it respond to blank? for the check on line 39
          mock_errors = [nil, '', real_error]
          def mock_errors.blank?
            false
          end

          allow(validation).to receive(:errors).and_return(mock_errors)

          result = validation.errors_array
          # Should only include the real error, skipping nil and blank
          expect(result).not_to be_empty
          expect(result.size).to eq(1)
          expect(result.first[:field]).to be_present
        end
      end
    end

    describe '#attribute_to_field_name' do
      context 'when attribute is unknown' do
        it 'returns attribute as string' do
          validation = described_class.new('action' => 'index')
          error = double('Error', attribute: :unknown_field, type: :some_type, message: 'Some error')
          result = validation.send(:attribute_to_field_name, error)
          expect(result).to eq('unknown_field')
        end
      end
    end
  end
end
