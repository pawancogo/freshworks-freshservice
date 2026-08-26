# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe PostIncidentReportsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include ::Ticket::TicketsTestHelper
    include PostIncidentReportHelper
    include ControllerTestHelper
    include WorkspaceTestHelper
    include Cmdb::CmdbTestHelper

    before { setup }
    before do
      Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
      @account.clear_account_features_cache
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
      allow(CloudAdapter::Storage).to receive(:store)
      allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
    end

    before(:each) { stub_private_api }

    let(:params) { post_incident_report_params(ticket.display_id) }
    let(:ticket) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
    end
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }
    let(:post_incident_report_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, workspace_id: ticket.workspace_id, state: :active) }

    describe 'POST #create' do

      context 'with invalid params' do
        it 'renders errors if the post incident report is not saved' do
          post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(is_related_incident_enabled: true, post_incident_report_template_id: post_incident_report_template.id).tap { |hsh| hsh[:subject] = Faker::Lorem.characters(number: 256) })
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern('subject', :too_long_too_short, current_count: 256, element_type: 'characters', max_count: 255, min_count: 1)])
        end

        it 'renders  errors if post incident report already present' do
          post_incident_report
          post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(is_related_incident_enabled: true, post_incident_report_template_id: post_incident_report_template.id))
          expect(response).to have_http_status(:conflict)
          match_json([bad_request_error_pattern('ticket_id', :"has already been taken")])
        end
      end

      context 'with itom_pir_templates flag enabled' do

        context 'with valid params' do
          it 'creates a new post incident report' do
            expect do
              post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(is_related_incident_enabled: true, post_incident_report_template_id: post_incident_report_template.id))
            end.to change(Helpdesk::PostIncidentReport, :count).by(1)
          end

          it 'renders the created post incident report' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true))
            expect(response).to have_http_status(:created)
            expect(parsed_response['post_incident_report']['ticket_id']).to eq(ticket.display_id)
            expect(parsed_response['post_incident_report']['subject']).to eq(params[:subject])
            expect(parsed_response['post_incident_report']['content_html']).to eq(params[:content_html])
            expect(parsed_response['post_incident_report']['updated_by']).to eq(@agent.id)
            expect(parsed_response['post_incident_report']['state']).to eq(Helpdesk::PostIncidentReport.states['draft'])
            expect(parsed_response['post_incident_report']['post_incident_report_template_id']).to eq(post_incident_report_template.id)
            expect(parsed_response['post_incident_report']['is_related_incident_enabled']).to be_truthy
          end
        end

        context 'with invalid params' do
          it 'renders errors if the post incident report is not saved' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true).tap { |hsh| hsh[:subject] = Faker::Lorem.characters(number: 256) })
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('subject', :too_long_too_short, current_count: 256, element_type: 'characters', max_count: 255, min_count: 1)])
          end

          it 'renders errors if post incident report template id is not present' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(is_related_incident_enabled: true))
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('post_incident_report_template_id', 'It should be of type Integer', code: 'missing_field')])
          end

          it 'renders errors if is_related_incident_enabled is not valid' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: 'invalid'))
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('is_related_incident_enabled', nil, append_msg: 'The value provided is of type String.It should be of type Boolean', code: :datatype_mismatch)])
          end

          it 'renders  errors if post incident report already present' do
            post_incident_report
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true))
            expect(response).to have_http_status(:conflict)
            match_json([bad_request_error_pattern('ticket_id', :"has already been taken")])
          end
        end

        context 'when private_api? is false for POST call' do
          before { allow(controller).to receive(:private_api?).and_return(false) }
          before { allow(controller).to receive(:public_api?).and_return(true) }

          it 'renders the created post incident report with public_api view' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, related_incident_enabled: true))
            expect(response).to have_http_status(:created)
            expect(parsed_response['post_incident_report']['ticket_id']).to eq(ticket.display_id)
            expect(parsed_response['post_incident_report']['subject']).to eq(params[:subject])
            expect(parsed_response['post_incident_report']['content_html']).to eq(params[:content_html])
            expect(parsed_response['post_incident_report']['updated_by']).to eq(@agent.id)
            expect(parsed_response['post_incident_report']['state']).to eq(Helpdesk::PostIncidentReport.states['draft'])
            expect(parsed_response['post_incident_report']['post_incident_report_template_id']).to eq(post_incident_report_template.id)
            expect(parsed_response['post_incident_report']['related_incident_enabled']).to be_truthy
            expect(parsed_response['post_incident_report']).not_to include('is_related_incident_enabled')
          end

          it 'renders errors if is_related_incident_enabled is not valid' do
            post :create, construct_params(ticket_id: ticket.display_id, post_incident_report: params.merge(post_incident_report_template_id: post_incident_report_template.id, related_incident_enabled: 'invalid'))
            expect(response).to have_http_status(:bad_request)
            match_json([bad_request_error_pattern('related_incident_enabled', nil, append_msg: 'The value provided is of type String.It should be of type Boolean', code: :datatype_mismatch)])
          end
        end
      end
    end

    describe 'GET #show' do
      it 'renders the requested post incident report' do
        get :show, controller_params(ticket_id: ticket.display_id, id: post_incident_report.display_id)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to match_json_expression(Ticket::PostIncidentReportBlueprint.render_as_json(post_incident_report, view: :private_api, root: :post_incident_report))
      end

      it 'renders the reviewers post incident report' do
        get :reviewers, controller_params(ticket_id: ticket.display_id)
        expect(response).to have_http_status(:ok)
      end

      it 'renders not found if user doesnt have access to other ws pir' do
        ticket
        it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
        it_ws_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: it_workspace.display_id)
        it_ws_pir = FactoryBot.create(:post_incident_report, ticket_id: it_ws_ticket.display_id, updated_by: @agent.id, workspace_id: it_workspace.display_id)
        it_supervisor_role = Role.find_by(name: 'IT Supervisor')
        agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: it_supervisor_role.id}]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
        get :show, controller_params(ticket_id: ticket.display_id, id: it_ws_pir.display_id)
        expect(response).to have_http_status(:not_found)
      end

      context 'when private_api? is false for GET call' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'renders the created post incident report with public_api view' do
          get :show, controller_params(ticket_id: ticket.display_id, id: post_incident_report.display_id)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['post_incident_report']['ticket_id']).to eq(ticket.display_id)
          expect([true, false]).to include(parsed_response['post_incident_report']['related_incident_enabled'])
          expect(parsed_response['post_incident_report']).not_to include('is_related_incident_enabled')
        end
      end
    end

    describe 'PUT #update' do
      let(:new_content) { '<p>Updated Content</p>' }

      context 'with valid params' do
        before { allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Updated Content</p>' }.to_json) }

        it 'updates the post incident report' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { content_html: new_content, subject: 'Updated' })

          pir = @account.post_incident_reports.find(post_incident_report.id)
          expect(pir.subject).to eq('Updated')
        end

        it 'renders the updated post incident report' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { content_html: new_content })
          expect(response).to have_http_status(:ok)
          expect(parsed_response['post_incident_report']['content_html']).to eq(new_content)
        end

        it 'updates the state of the PIR' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { state: Helpdesk::PostIncidentReport.states['published'] })
          expect(response).to have_http_status(:ok)
          expect(parsed_response['post_incident_report']['state']).to eq(Helpdesk::PostIncidentReport.states['published'])
        end

        it 'renders not found if user doesnt have access to other ws pir' do
          ticket
          it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
          it_ws_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: it_workspace.display_id)
          it_ws_pir = FactoryBot.create(:post_incident_report, ticket_id: it_ws_ticket.display_id, updated_by: @agent.id, workspace_id: it_workspace.display_id)
          it_supervisor_role = Role.find_by(name: 'IT Supervisor')
          agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: it_supervisor_role.id}]) }]))
          @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
          put :update, construct_params(ticket_id: ticket.display_id, id: it_ws_pir.display_id, post_incident_report: { subject: 'updated PIR' })
          expect(response).to have_http_status(:not_found)
        end
      end

      context 'with invalid params' do
        it 'renders errors if the post incident report is not saved' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { subject: '' })
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern('subject', :too_long_too_short, current_count: 0, element_type: 'characters', max_count: 255, min_count: 1)])
        end

        it 'renders errors if ticket_id is passed in body' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { subject: Faker::Lorem.characters(number: 100), ticket_id: ticket.display_id })
          expect(response).to have_http_status(:bad_request)
          match_json([bad_request_error_pattern('ticket_id', 'Unexpected/invalid field in request', code: 'invalid_field')])
        end
      end

      context 'when private_api? is false for PUT call' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }
        before { allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Updated Content</p>' }.to_json) }

        it 'renders the updated post incident report with public_api view' do
          put :update, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { content_html: new_content })
          expect(response).to have_http_status(:ok)
          expect(parsed_response['post_incident_report']['content_html']).to eq(new_content)
          expect([true, false]).to include(parsed_response['post_incident_report']['related_incident_enabled'])
          expect(parsed_response['post_incident_report']).not_to include('is_related_incident_enabled')
        end
      end
    end

    describe 'DELETE #destroy' do
      before { allow(CloudAdapter::Storage).to receive(:delete) }

      it 'destroys the post incident report' do
        delete :destroy, construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id)
        expect(response).to have_http_status(:no_content)
        expect(Helpdesk::PostIncidentReport.exists?(post_incident_report.id)).to be_falsey
      end

      it 'renders not found if user doesnt have access to other ws pir' do
        ticket
        it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
        it_ws_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: it_workspace.display_id)
        it_ws_pir = FactoryBot.create(:post_incident_report, ticket_id: it_ws_ticket.display_id, updated_by: @agent.id, workspace_id: it_workspace.display_id)
        it_supervisor_role = Role.find_by(name: 'IT Supervisor')
        agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: it_supervisor_role.id}]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
        delete :destroy, construct_params(ticket_id: ticket.display_id, id: it_ws_pir.display_id)
        expect(response).to have_http_status(:not_found)
      end
    end

    describe 'GET #templates' do
      after { @account.clear_custom_pir_templates! }

      it 'not renders the default template data if custom_pir_templates flag enabled' do
        account.enable_custom_pir_templates!
        post_incident_report_template
        get :templates, construct_params(ticket_id: ticket.display_id)
        expect(response).to have_http_status(:ok)
        res = JSON.parse(response.body)
        expect(JSON.parse(response.body)).to_not eq({
          'templates' => [{ 'id' => nil, 'template' => TemplateParser.new(ticket, PostIncidentReport::Constants.default_template).call }]
        })
        custom_template = Helpdesk::PostIncidentReportTemplate.active.find_by(workspace_id: ticket.workspace_id)
        expect(custom_template)

        expected_template = '<div><strong>Incident details</strong></div>'
        actual_template = res['templates'].first['template']
        expect(actual_template).to eq(expected_template)
      end

      it 'renders the default template data if custom_pir_templates flag enabled but no template configured at workspace level' do
        account.enable_custom_pir_templates!
        allow_any_instance_of(described_class).to receive(:default_template).once
        get :templates, construct_params(ticket_id: ticket.display_id)
        expect(response).to have_http_status(:ok)

        expect(JSON.parse(response.body)).to include({ 'templates' => [hash_including({ 'id' => nil })] })
      end

      it 'renders the default template data if template is configured at workspace level but flag is not enabled' do
        post_incident_report_template
        allow_any_instance_of(described_class).to receive(:default_template).once
        get :templates, construct_params(ticket_id: ticket.display_id)
        expect(response).to have_http_status(:ok)

        expect(JSON.parse(response.body)).to include({ 'templates' => [hash_including({ 'id' => nil })] })
      end

      it 'renders the default template if flag is not enabled' do
        allow_any_instance_of(described_class).to receive(:default_template).once
        get :templates, construct_params(ticket_id: ticket.display_id)
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to include({ 'templates' => [hash_including({ 'id' => nil })] })
      end
    end

    describe 'POST #export' do

      it 'enqueues the worker with expected_export_params' do
        expect(SidekiqWorker).to receive(:enqueue).with(Export::Base, hash_including({
          exporter_type: 'pir',
          export_type: 'pir',
          format: 'pdf',
          export_object_id: post_incident_report.display_id
        }))

        post :export, controller_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, type: 'pdf')
        expect(response).to have_http_status(:accepted)
      end

      it 'responds with error for missing export type param' do
        post :export, controller_params(ticket_id: ticket.display_id, id: post_incident_report.display_id)
        assert_response 400
        match_json([bad_request_error_pattern('type', :missing_field)])
      end

      it 'responds with error for invalid type' do
        post :export, controller_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, type: 'invalid')
        assert_response 400
        match_json([bad_request_error_pattern('type', :not_included, list: Ticket::PostIncidentReport::Constants::ALLOWED_EXPORT_FORMAT.join(','))])
      end

      it 'responds with status code 403' do
        @account.features.major_incident.destroy
        post :export, controller_params(ticket_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 8), type: 'pdf')
        expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:require_feature, feature: 'Major Incident'))
      end

      it 'renders not found if user doesnt have access to other ws pir' do
        ticket
        it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
        it_ws_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: it_workspace.display_id)
        it_ws_pir = FactoryBot.create(:post_incident_report, ticket_id: it_ws_ticket.display_id, updated_by: @agent.id, workspace_id: it_workspace.display_id)
        it_supervisor_role = Role.find_by(name: 'IT Supervisor')
        agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.primary_workspace.display_id, roles: ([{ role_id: it_supervisor_role.id}]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
        post :export, controller_params(ticket_id: ticket.display_id, id: it_ws_pir.display_id, type: 'pdf')
        expect(response).to have_http_status(:not_found)
      end
    end

    describe 'GET #index' do
      let(:tickets) do
        3.times.map do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end
      end

      let(:post_incident_reports) do
        tickets.map do |ticket|
          FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, subject: ticket.id.even? ? 'Even Ticket PIR' : 'Odd Ticket PIR')
        end
      end

      before do
        post_incident_reports
      end

      context 'permit_params' do
        it 'should permit only valid params' do
          valid_params = { only: 'count', page: 1, per_page: 1, order_by: 'created_at', order_type: 'asc', query_hash: [], filter: 'all_reports' }
          get :index, controller_params(valid_params)
          expect(response).to have_http_status(:ok)
        end

        it 'should raise error for invalid params' do
          invalid_params = { invalid_param: Faker::Name.name }
          get :index, controller_params(invalid_params)
          expect(response).to have_http_status(:bad_request)
        end
      end

      it 'should return only count' do
        get :index, controller_params(only: 'count')
        expect(response).to have_http_status(:ok)
        expected_response = { post_incident_reports: [], count: post_incident_reports.count }.to_json
        expect(response.body).to eq(expected_response)
      end

      it 'should return all pirs' do
        get :index, controller_params
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(post_incident_reports.count)
        expect(response_body.map { |hsh| hsh['id'] }).to match_array(post_incident_reports.map(&:display_id))
      end

      it 'should return pirs ordered by created_at' do
        get :index, controller_params(order_by: 'created_at')
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(post_incident_reports.count)
        # If no order_type mentioned it will be default desc (order by latest). So reversing it
        expect(response_body.map { |hsh| hsh['created_at'].in_time_zone('Asia/Kolkata').utc.iso8601 }).to eq(post_incident_reports.map { |pir| pir.created_at.in_time_zone('Asia/Kolkata').utc.iso8601 }.reverse)
      end

      it 'should return pirs ordered by state' do
        mi_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        pir_with_state = FactoryBot.create(:post_incident_report, ticket_id: mi_ticket.id, updated_by: @agent.id, workspace_id: mi_ticket.workspace_id, state: :published)
        post_incident_reports << pir_with_state
        get :index, controller_params(order_by: 'state')
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(post_incident_reports.count)
        # If no order_type mentioned it will be default desc (order by high). So reversing it
        expect(response_body.map { |hsh| hsh['state'] }).to eq(post_incident_reports.map { |pir| pir.state_before_type_cast }.reverse)
      end

      it 'should return pirs as per order_type' do
        get :index, controller_params(order_by: 'created_at', order_type: 'desc')
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(post_incident_reports.count)
        expect(response_body.map { |hsh| hsh['created_at'].in_time_zone('Asia/Kolkata').utc.iso8601 }).to eq(post_incident_reports.map { |pir| pir.created_at.in_time_zone('Asia/Kolkata').utc.iso8601 }.reverse)
      end

      it 'should return pirs based on filter' do
        get :index, controller_params(filter: 'all_reports')
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(post_incident_reports.count)
      end

      context 'when private_api? is true' do
        it 'returns all post incident reports' do
          allow(controller).to receive(:private_api?).and_return(true)
          get :index, controller_params(order_by: 'created_at', order_type: 'desc')
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(3)
        end
      end

      context 'when private_api? is false for index API' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'returns all post incident reports with valid query params' do
          get :index, controller_params(order_by: 'created_at', order_type: 'desc')
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(3)
          response_body.each do |report|
            expect(report).to include('related_incident_enabled')
            expect(report).not_to include('is_related_incident_enabled')
            expect(report).not_to include('user')
          end
        end

        it 'returns and error when query param is not valid' do
          get :index, controller_params(only: 'count')
          expect(response).to have_http_status(:bad_request)
          expect(JSON.parse(response.body)).to eq({ 'description' => 'Validation failed', 'errors' => [{'code' => 'invalid_field', 'field' => 'only', 'message' => 'Unexpected/invalid field in request'}] })
        end
      end

      it 'should return pirs based on per_page and page' do
        get :index, controller_params(per_page: 2, page: 1)
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_reports']
        expect(response_body.count).to eq(2)
      end

      it 'should return pirs with meta' do
        get :index, controller_params
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)
        expect(response_body['meta']).not_to be_nil
        expect(response_body['meta']['total_count']).to eq(post_incident_reports.count)
      end

      context 'filters' do
        it 'should return pirs based on given state' do
          post_incident_reports.first.update(state: 2)
          get :index, controller_params(query_hash: [{ "value": ['1'], "condition": 'state', "operator": 'is_in', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(2)
          expect(response_body.pluck('state')).to match_array(2.times.map { post_incident_report.state_before_type_cast })
        end

        it 'should return pirs based on given workspace_id' do
          it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
          new_role = create_role({name: "New Role#{(Time.zone.now.to_f * 1000).to_i}", privilege_list: [:manage_tickets, :create_post_incident_report]})
          RoleAssignmentService::Create.new({role_hash: { role_id: new_role.id, workspace_id: it_workspace.display_id }, user_obj: current_user}).call
          current_user.workspace_privileges.create(workspace_id: it_workspace.display_id)
          Current::MajorIncident.mim_event!
          ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: it_workspace.display_id)
          post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
          get :index, controller_params(query_hash: [{ "value": [it_workspace.display_id.to_s], "condition": 'workspace_id', "operator": 'is_in', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(1)
          expect(response_body.first['id']).to be_eql(post_incident_report.display_id)
          expect(response_body.pluck('workspace_id')).to match_array([it_workspace.display_id])
        end

        it 'should return pirs based on given created_at' do
          post_incident_reports.first.update(created_at: (DateTime.now + 1.day).utc.iso8601)
          get :index, controller_params(query_hash: [{ "value": { "from": (DateTime.now - 1.day).utc.iso8601, "to": (DateTime.now).utc.iso8601 }, "condition": 'created_at', "operator": 'is_greater_than', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(2)
          expect(response_body.pluck('created_at').map { |datetime| DateTime.parse(datetime).utc.to_date.to_s }).to include(DateTime.now.utc.to_date.to_s)
        end

        it 'should return pirs based on given impacted_services' do
          serv1 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
          serv2 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
          Current::MajorIncident.mim_event!
          ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
          ticket.cmdb_impacted_services.create(item_id: serv1.id)
          ticket.cmdb_impacted_services.create(item_id: serv2.id)
          post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
          get :index, controller_params(query_hash: [{ "value": [{ "id": serv1.display_id.to_s, "name": serv1.name }, {"id":serv2.display_id.to_s, "name": serv2.name }], "condition": 'impacted_services', "operator": 'is_in', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(1)
          expect(response_body.first['id']).to be_eql(post_incident_report.display_id)
          expect(response_body.pluck('impacted_services').flatten).to match_array([serv1.name, serv2.name])
        end

        it 'should return pirs based on given updated_by' do
          new_agent = add_test_agent(@account)
          post_incident_reports.first.update(updated_by: new_agent.id)
          get :index, controller_params(query_hash: [{ "value": [new_agent.id.to_s], "condition": 'updated_by', "operator": 'is_in', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(1)
          expect(response_body.pluck('updated_by')).to match_array([new_agent.id])
        end

        it 'should return pirs created by current user (Me)' do
          get :index, controller_params(query_hash: [{ "value": ['0'], "condition": 'updated_by', "operator": 'is_in', "type": 'default' }].to_json)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(3)
          expect(response_body.pluck('updated_by')).to match_array(post_incident_reports.map(&:updated_by))
        end

        it 'should return pirs based on given state, workspace_id, created_at, impacted_services, updated_by' do
          serv1 = create_config_item(ci_type_id: Account.current.ci_types.services.id)
          Current::MajorIncident.mim_event!
          ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
          ticket.cmdb_impacted_services.create(item_id: serv1.id)
          post_incident_report = FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
          query_hash = [
            { "value": ['1'], "condition": 'state', "operator": 'is_in', "type": 'default' },
            { "value": [ticket.workspace_id.to_s], "condition": 'workspace_id', "operator": 'is_in', "type": 'default' },
            { "value": { "from": (DateTime.now - 1.day).utc.iso8601, "to": (DateTime.now).utc.iso8601 }, "condition": 'created_at', "operator": 'is_greater_than', "type": 'default' },
            { "value": ['0'], "condition": 'updated_by', "operator": 'is_in', "type": 'default' },
            { "value": [{ "id": serv1.display_id.to_s, "name": serv1.name }], "condition": 'impacted_services', "operator": 'is_in', "type": 'default' }
          ].to_json
          get :index, controller_params(query_hash: query_hash)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_reports']
          expect(response_body.count).to eq(1)
          expect(response_body.first['id']).to be_eql(post_incident_report.display_id)
        end

        context 'approval_status filtering' do
          before do
            @account.reload
          end

          it 'should return pirs based on given approval_status' do
            # Set specific approval statuses for testing - use update_column to bypass callbacks
            post_incident_reports[0].update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            post_incident_reports[1].update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
            post_incident_reports[2].update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])

            query_hash = [{
              "value": [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested].to_s],
              "condition": 'approval_status',
              "operator": 'is_in',
              "type": 'default'
            }].to_json

            get :index, controller_params(query_hash: query_hash)
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)['post_incident_reports']
            expect(response_body.count).to eq(1)  # PIRs with requested status
            response_body.each do |pir|
              expect(pir['approval_status']).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
            end
          end

          it 'should handle multiple approval statuses' do
            post_incident_reports[0].update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
            post_incident_reports[1].update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])

            query_hash = [{
              "value": [
                Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved].to_s,
                Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected].to_s
              ],
              "condition": 'approval_status',
              "operator": 'is_in',
              "type": 'default'
            }].to_json

            get :index, controller_params(query_hash: query_hash)
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)['post_incident_reports']
            expect(response_body.count).to eq(2)
            approval_statuses = response_body.pluck('approval_status')
            expect(approval_statuses).to include(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
            expect(approval_statuses).to include(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
          end

          it 'should handle single approval_status filter' do
            post_incident_reports.first.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])

            query_hash = [{
              "value": [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved].to_s],
              "condition": 'approval_status',
              "operator": 'is_in',
              "type": 'default'
            }].to_json

            get :index, controller_params(query_hash: query_hash)
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)['post_incident_reports']
            expect(response_body.count).to eq(1)
            expect(response_body.first['approval_status']).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
          end

          it 'should validate approval_status values' do
            query_hash = [{
              "value": ['999'], # Invalid approval status
              "condition": 'approval_status',
              "operator": 'is_in',
              "type": 'default'
            }].to_json

            get :index, controller_params(query_hash: query_hash)
            expect(response).to have_http_status(:bad_request)
            expect(JSON.parse(response.body)['errors'].first['message']).to include('invalid_value')
          end

          it 'should handle combination of approval_status and other filters' do
            # Set up PIRs with specific approval statuses and states
            post_incident_reports[0].update_columns(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], state: 1)  # This should match both conditions
            post_incident_reports[1].update_columns(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], state: 2)  # Matches approval but not state
            post_incident_reports[2].update_columns(approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected], state: 1)   # Matches state but not approval

            query_hash = [
              { "value": [Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved].to_s], "condition": 'approval_status', "operator": 'is_in', "type": 'default' },
              { "value": ['1'], "condition": 'state', "operator": 'is_in', "type": 'default' }
            ].to_json

            get :index, controller_params(query_hash: query_hash)
            expect(response).to have_http_status(:ok)
            response_body = JSON.parse(response.body)['post_incident_reports']
            expect(response_body.count).to eq(1)  # Only the one with approved status AND state 1
            expect(response_body.first['approval_status']).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved])
            expect(response_body.first['state']).to eq(1)
          end
        end
      end
    end

    describe 'PUT #set_view_preference' do

      it 'should set view preference as table view' do
        put :set_view_preference, construct_params({ view_preference: 'table'})
        assert_response 204
      end

      it 'should set view preference as compact view' do
        put :set_view_preference, construct_params({ view_preference: 'compact'})
        assert_response 204
      end

      it 'should not set view preference as table view' do
        put :set_view_preference, construct_params({ view_preference: nil})
        assert_response 422
      end
    end

    describe 'GET #freddy_report_state' do
      before do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report freddy_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
      end

      it 'should return state as completed if PIR is present for the ticket' do
        post_incident_report
        get :freddy_report_state, controller_params(ticket_id: ticket.display_id)
        assert_response 200
        expect(JSON.parse(response.body)['post_incident_report']['report_state']).to eq(3)
      end

      it 'should return state as not_initiated if PIR is not present for the ticket' do
        get :freddy_report_state, controller_params(ticket_id: ticket.display_id)
        assert_response 200
        expect(JSON.parse(response.body)['post_incident_report']['report_state']).to eq(1)
      end

      it 'should return state as in_progress if PIR is generation is in progress for the ticket' do
        redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:post_incident_report] % { account_id: Account.current.id, ticket_display_id: ticket.display_id }
        BaseRedis.set_key(redis_key, true)
        get :freddy_report_state, controller_params(ticket_id: ticket.display_id)
        assert_response 200
        expect(JSON.parse(response.body)['post_incident_report']['report_state']).to eq(2)
        ensure
          BaseRedis.remove_key(redis_key)
      end

      it 'should return unauthorized if agent doesnt have freddy_post_incident_report privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :freddy_report_state, controller_params(ticket_id: ticket.display_id)
        assert_response 403
      end

      it 'should return unauthorized if agent doesnt have create_post_incident_report privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets freddy_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :freddy_report_state, controller_params(ticket_id: ticket.display_id)
        assert_response 403
      end
    end

    describe 'POST #generate_summary' do
      # Can be cleaned up once itom_pir_templates is GA
      before do
        allow(Account.current.features).to receive(:major_incident?).and_return(true)
        allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(true)

        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report freddy_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        agent.make_current
      end

      it 'should return unauthorized if agent doesnt have freddy_post_incident_report privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        agent.make_current
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' }
        assert_response 403
      ensure
        User.reset_current
      end

      it 'should return unauthorized if agent doesnt have create_post_incident_report privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets freddy_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        agent.make_current
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' }
        assert_response 403
      ensure
        User.reset_current
      end

      it 'should render error if validation failed for generate_summary action if FreddyConfigs not enabled' do
        allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(false)
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' }
        expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:require_feature, feature: 'freddy_copilot'))
      end

      it 'should enqueue GenerateSummaryWorker if FreddyConfigs enabled' do
        expect(SidekiqWorker).to receive(:enqueue).at_least(:once)
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' }
        expect(response).to have_http_status(:accepted)
      end

      it 'should validate the permitted params for generate_summary action' do
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en', invalid_param: 'invalid'}
        expect(response).to have_http_status(:bad_request)
        expected_pattern = {
          description: 'Validation failed',
          errors: [
            {
              field: 'invalid_param',
              message: 'Unexpected/invalid field in request',
              code: 'invalid_field'
            }
          ]
        }

        expect(JSON.parse(response.body)).to match_json_expression(expected_pattern)
      end

      it 'should renders the correct response if FreddyConfigs enabled' do
        post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid }, target_lang: 'en' }
        expect(response).to have_http_status(:accepted)
        expect(response.body).to eq({ success: true }.to_json)
      end

      context 'when itom_pir_templates flag is enabled' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(true)
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report freddy_post_incident_report))
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          agent.make_current
        end

        it 'should return unauthorized if agent doesnt have freddy_post_incident_report privilege' do
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets create_post_incident_report))
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          agent.make_current
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true }, target_lang: 'en' }
          assert_response 403
        ensure
          User.reset_current
        end

        it 'should return unauthorized if agent doesnt have create_post_incident_report privilege' do
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets freddy_post_incident_report))
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          agent.make_current
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true }, target_lang: 'en' }
          assert_response 403
        ensure
          User.reset_current
        end

        it 'should render error if validation failed for generate_summary action if FreddyConfigs not enabled' do
          allow(FreddyConfigs).to receive(:freddy_post_incident_report_enabled?).and_return(false)
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true }, target_lang: 'en' }
          expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:require_feature, feature: 'freddy_copilot'))
        end

        it 'should enqueue GenerateSummaryWorker if FreddyConfigs enabled' do
          expect(SidekiqWorker).to receive(:enqueue).at_least(:once)
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true }, target_lang: 'en' }
          expect(response).to have_http_status(:accepted)
        end

        it 'should validate the permitted params for generate_summary action' do
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id }, target_lang: 'en', invalid_param: 'invalid'}
          expect(response).to have_http_status(:bad_request)
          expected_pattern = {
            description: 'Validation failed',
            errors: [
              {
                field: 'invalid_param',
                message: 'Unexpected/invalid field in request',
                code: 'invalid_field'
              }
            ]
          }

          expect(JSON.parse(response.body)).to match_json_expression(expected_pattern)
        end

        it 'should renders the correct response if FreddyConfigs enabled' do
          post :generate_summary, format: 'json', params: { ticket_id: ticket.display_id, regenerate: false, context: { channel_name: Faker::Lorem.word, ti: Random.uuid, post_incident_report_template_id: post_incident_report_template.id, is_related_incident_enabled: true }, target_lang: 'en' }
          expect(response).to have_http_status(:accepted)
          expect(response.body).to eq({ success: true }.to_json)
        end
      end
    end

    context 'when MI feature is not present' do
      it 'responds with status code 403' do
        @account.features.major_incident.destroy
        post :create, construct_params(ticket_id: Faker::Number.number(digits: 8), post_incident_report: params)
        expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:require_feature, feature: 'Major Incident'))
      end
    end

    # ACL Cases
    shared_examples 'no PIR privileges' do |http_method, action_name, privilege_list, params|
      before do
        role = create_role(name: Faker::Name.name, privilege_list: privilege_list)
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
      end

      it "responds with status forbidden for #{action_name} with #{privilege_list.join(', ')}" do
        args = [action_name]
        args << instance_exec(&params) if params.present?
        send(http_method, *args)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when PIR privileges are not present' do
      # We're passing as lambdas as ticket, post_incident_report, params are defined as let blocks which can be invoked from 'it' blocks only.
      # Lambdas allow these to be passed as a Proc and these can be executed when the spec is run dynamically.
      include_examples 'no PIR privileges', :post, :create, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, post_incident_report: params) }
      include_examples 'no PIR privileges', :put, :update, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { content_html: '<p>Updated Content</p>', subject: 'Updated' }) }
      include_examples 'no PIR privileges', :get, :templates, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }
      include_examples 'no PIR privileges', :delete, :destroy, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }
      include_examples 'no PIR privileges', :get, :show, %w(view_ci), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }
      include_examples 'no PIR privileges', :post, :export, %w(view_ci), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, type: 'pdf') }
    end

    context 'when agent doesnt have PIR privilege for a other workspace ticket' do
      before do
        primary_workspace = Workspace.primary_workspace.make_current
        @it_workspace = create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false, template_type: Workspace::TEMPLATE_TYPE[:it])
        with_pir_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets, :create_post_incident_report])
        without_pir_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
        agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: primary_workspace.display_id, roles: ([{ role_id: with_pir_role.id}]) }, { workspace_id: @it_workspace.display_id, roles: ([{ role_id: without_pir_role.id}]) }]))
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
      end

      it 'return access denied' do
        Current::MajorIncident.mim_event!
        it_ws_ticket = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: @it_workspace.display_id)
        post :create, construct_params(ticket_id: it_ws_ticket.display_id, post_incident_report: post_incident_report_params(it_ws_ticket.display_id))
        expect(response).to have_http_status(:forbidden)
      end
    end

    shared_examples 'scoped PIR privileges' do |http_method, action_name, privilege_list, params, options|
      before do
        primary_workspace = Workspace.primary_workspace.make_current
        role = create_role(name: Faker::Name.name, privilege_list: privilege_list)
        role_attribute = { role_id: role.id }.tap { |hsh| hsh[:scope] = options[:scope] if options && options[:scope] }
        agent = add_test_agent(@account, workspace_info: ([{ workspace_id: primary_workspace.display_id, roles: ([role_attribute]) }]))
        login_as(agent)
      end

      it "responds with status not found for #{action_name} with #{privilege_list.join(', ')}" do
        args = [action_name]
        args << instance_exec(&params) if params.present?
        send(http_method, *args)
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'when PIR privileges are present at scope level' do
      # We're passing as lambdas as ticket, post_incident_report, params are defined as let blocks which can be invoked from 'it' blocks only.
      # Lambdas allow these to be passed as a Proc and these can be executed when the spec is run dynamically.

      include_examples 'scoped PIR privileges', :post, :create, %w(manage_tickets create_post_incident_report), lambda { construct_params(ticket_id: ticket.display_id, post_incident_report: params) }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
      include_examples 'scoped PIR privileges', :put, :update, %w(manage_tickets create_post_incident_report), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, post_incident_report: { content_html: '<p>Updated Content</p>', subject: 'Updated' }) }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
      include_examples 'scoped PIR privileges', :get, :templates, %w(manage_tickets create_post_incident_report), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
      include_examples 'scoped PIR privileges', :delete, :destroy, %w(manage_tickets manage_post_incident_report), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
      include_examples 'scoped PIR privileges', :get, :show, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id) }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
      include_examples 'scoped PIR privileges', :post, :export, %w(manage_tickets), lambda { construct_params(ticket_id: ticket.display_id, id: post_incident_report.display_id, type: 'pdf') }, { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
    end

    # 404 Cases
    shared_examples 'item not found' do |http_method, action_name, params|
      it 'responds with status not found' do
        args = [action_name]
        args << instance_exec(&params) if params.present?
        send(http_method, *args)
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when ticket is not found' do
      include_examples 'item not found', :post, :create, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i, post_incident_report: params) }
      include_examples 'item not found', :put, :update, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i, id: post_incident_report.display_id, post_incident_report: { content_html: '<p>Updated Content</p>', subject: 'Updated' }) }
      include_examples 'item not found', :delete, :destroy, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i, id: post_incident_report.display_id) }
      include_examples 'item not found', :get, :show, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i, id: post_incident_report.display_id) }
      include_examples 'item not found', :get, :templates, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i) }
      include_examples 'item not found', :post, :export, lambda { construct_params(ticket_id: Faker::Number.number(digits: 8).to_i, id: post_incident_report.display_id, type: 'pdf') }
    end

    context 'when PIR is not found' do
      include_examples 'item not found', :put, :update, lambda { construct_params(ticket_id: ticket.display_id, id: Faker::Number.number(digits: 8).to_i, post_incident_report: { content_html: '<p>Updated Content</p>', subject: 'Updated' }) }
      include_examples 'item not found', :delete, :destroy, lambda { construct_params(ticket_id: ticket.display_id, id: Faker::Number.number(digits: 8).to_i) }
      include_examples 'item not found', :get, :show, lambda { construct_params(ticket_id: ticket.display_id, id: Faker::Number.number(digits: 8).to_i) }
      include_examples 'item not found', :post, :export, lambda { construct_params(ticket_id: ticket.display_id, id: Faker::Number.number(digits: 8).to_i, type: 'pdf') }
    end
  end
end
