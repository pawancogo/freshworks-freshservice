# frozen_string_literal: true

require_relative '../../spec_helper'

module PostIncidentReport
  RSpec.describe TemplatesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include TicketHelper
    include ControllerTestHelper
    include WorkspaceHelper
    include AttachmentHelper

    before do
      Helpdesk::PostIncidentReportTemplate.where(account_id: @account.id).delete_all
      setup
      User.first.make_current
      @account.clear_account_features_cache
      unless @account.features.major_incident?
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
      end
    end

    let(:template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active) }

    let(:tickets) do
      2.times.map do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      end
    end

    let(:templates_with_pir) do
      tickets.map do |ticket|
        FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, post_incident_report_template_id: template.id)
      end
    end

    describe 'GET #index' do
      let(:pir_templates) do
        2.times.map do
          FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active)
        end
      end

      it 'should return 200 with valid params' do
        template
        get :index , params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_templates']
        expect(response_body.first['id']).to eq(template.id)
        expect(response_body.pluck('workspace_id')).to match_array([template.workspace_id])
      end

      it 'templates count should be equal to the table count' do
        pir_templates
        get :index , params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_templates']
        expected_response = PostIncidentReport::TemplateBlueprint.render_as_json(pir_templates, view: :table_ui_private)
        expect(response_body.count).to eq(expected_response.count)
      end

      it 'pir count associated to a template' do
        templates_with_pir
        get :index , params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_templates'][0]['post_incident_reports']['count']
        expect(response_body).to eq(2)
      end

      context 'pagination' do
        it 'returns pir_templates based on per_page and page' do
          pir_templates
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, per_page: 1, page: 1)[:params]
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body['post_incident_report_templates'].count).to eq(1)
          expect(response_body['meta']['current']).to eq(1)
          expect(response_body['meta']['prev']).to be_nil
          expect(response_body['meta']['next']).to eq(2)
          expect(response_body['meta']['last']).to eq(2)
          expect(response_body['meta']['total_count']).to eq(pir_templates.count)
        end

        it 'returns pir_templates with meta' do
          pir_templates
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body['meta']).not_to be_nil
          expect(response_body['meta']['total_count']).to eq(pir_templates.count)
        end

        it 'returns 0 when templates are not found' do
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)
          expect(response_body['meta']).not_to be_nil
          expect(response_body['meta']['total_count']).to eq(0)
        end

        it 'returns validation error when per_page is 0' do
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, per_page: 0)[:params]
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:per_page, 'It should be a Positive Integer less than or equal to 100', code: :invalid_value)]))
        end
      end

      it 'passes with manage_pir_templates privilege' do
        manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates manage_post_incident_report))
        @manage_ci_agent = add_test_agent(@account, role: manage_user_role.id)
        login_as(@manage_ci_agent)
        get :index , params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:ok)
      end

      context 'permit_params' do
        it 'permit only valid params' do
          template
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, page: 1, per_page: 1)[:params]
          expect(response).to have_http_status(:ok)
        end

        it 'raises error for invalid query params' do
          template
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, invalid_param: Faker::Name.name)[:params]
          expect(response).to have_http_status(:bad_request)
        end

        it 'does not permit invalid params' do
          template
          get :index, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, per_page: 'invalid', page: 'invalid')[:params]
          match_json([bad_request_error_pattern('page', :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value), bad_request_error_pattern('per_page', :per_page_invalid, max_value: 100, code: :invalid_value)])
          expect(response).to have_http_status(:bad_request)
        end
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :index , params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:forbidden)
      end

      it 'throws forbidden when queried for global workspace ID' do
        template
        get :index , params: controller_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)[:params]
        expect(response).to have_http_status(:forbidden)
      end

      context 'when private_api? is false for index API' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'returns all pir templates with public_api_index view' do
          get :index, controller_params(workspace_id: Workspace.primary_workspace_display_id)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_report_templates']
          response_body.each do |report|
            expect(report).to include('related_incident_enabled')
            expect([true, false]).to include(report['related_incident_enabled'])
            expect([true, false]).to include(report['primary'])
            expect(report).not_to include('is_related_incident_enabled')
            expect(report).not_to include('post_incident_reports')
            expect(report).not_to include('content_html')
            expect(report).not_to include('created_by')
          end
        end

        it 'returns pir templates for primary workspace ID' do
          get :index, controller_params(workspace_id: nil)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response).to eq({'description' => 'Validation failed', 'errors' => [ { 'field' => 'workspace_id', 'message' => "can't be blank", 'code' => 'invalid_value'}]})
        end

        it 'returns 403 for global workspace ID' do
          get :index, controller_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          expect(response).to have_http_status(:forbidden)
        end

        it 'returns 400 for invalid workspace id' do
          get :index, controller_params(workspace_id: Faker::Lorem.word)
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    describe 'GET #all_templates' do
      let(:pir_templates) do
        2.times.map do
          FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active)
        end
      end

      it 'returns 200 with valid params' do
        template
        get :all_templates , params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_templates']
        expect(response_body.first['id']).to eq(template.id)
      end

      it 'templates count should be equal to the table count' do
        pir_templates
        get :all_templates , params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_templates']
        expected_response = PostIncidentReport::TemplateBlueprint.render_as_json(pir_templates, view: :list_view)
        expect(response_body.count).to eq(expected_response.count)
      end

      it 'throws forbidden for not to allow access' do
        template
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :all_templates , params: controller_params[:params]
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'POST #create' do
      let(:attachment) { Account.current.attachments.create(description: Faker::Lorem.characters(number: 10), account_id: Account.current.id) }

      context 'when creating a template with attachments' do
        let(:params) do
          {
            title: Faker::Lorem.word,
            attachment: { id: attachment.id, channel_name: Faker::Lorem.word, ti: SecureRandom.uuid }
          }
        end

        it 'returns accepted with valid attachment params' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:accepted)
          response_body = JSON.parse(response.body)
          expect(response_body['success']).to eq true
        end

        it 'passes with manage_pir_templates privilege' do
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates))
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:accepted)
        end

        it 'returns bad_request when params have no title' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.except(:title))
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns bad_request when params have nil title' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.merge(title: nil))
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:name, :blank, code: :invalid_value)]))
        end

        it 'returns bad_request when params have no attachment' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.except(:attachment))
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, :missing_content_html_or_attachment, code: :invalid_value)]))
        end

        it 'throws forbidden when access is not provided' do
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
          agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when creating a template from scratch' do
        let(:params) do
          {
            title: Faker::Lorem.word,
            content_html: Faker::Lorem.sentence,
            state: 1
          }
        end

        it 'returns created with valid params' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:created)
          response_body = JSON.parse(response.body)['post_incident_report_template']
          expect(response_body['title']).to eq(params[:title])
          expect(response_body['content_html']).to eq(params[:content_html])
          expect(response_body['state']).to eq(params[:state])
          expect(response_body['created_by']).to eq(User.current.id)
          expect(response_body['updated_by']).to eq(User.current.id)
        end

        context 'when the valid params without the state' do
          let(:params) { { title: Faker::Lorem.word, content_html: Faker::Lorem.sentence } }

          it 'returns created with valid params' do
            post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
            expect(response).to have_http_status(:created)
            response_body = JSON.parse(response.body)['post_incident_report_template']
            expect(response_body['state']).to eq(0)
            expect(response_body['created_by']).to eq(User.current.id)
            expect(response_body['updated_by']).to eq(User.current.id)
          end
        end

        it 'passes with manage_pir_templates privilege' do
          role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates))
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
          login_as(agent)
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:created)
        end

        it 'returns error when params include invalid data' do
          invalid_params = params.merge(invalid_key: Faker::Lorem.sentence)
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: invalid_params)
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns bad_request when params have no title' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.except(:title))
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns bad_request when params have no content_html' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.except(:content_html))
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, :missing_content_html_or_attachment, code: :invalid_value)]))
        end

        it 'returns bad_request when title is empty' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.merge(title: ''))
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:name, :blank, code: :invalid_value)]))
        end

        it 'returns bad_request when title becomes empty after HTML sanitization' do
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params.merge(title: '<img src=1 href=1 onerror="javascript:alert(1)"></img>'))
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:name, :blank, code: :invalid_value)]))
        end

        it 'does not allow creation of a template for global workspace' do
          workspace = Workspace.new(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE, state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
          workspace.save!
          expect(workspace.non_global_it_like_template?).to be_falsey
          post :create, construct_params(workspace_id: workspace.display_id, template: params)
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, :require_workspace_feature, feature: :major_incident)]))
        end

        it 'does not allow creation of a template for non-IT workspace' do
          workspace = Workspace.new(template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::ACTIVE_STATE, name: "Test #{Time.zone.now}", account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
          workspace.save!
          expect(workspace.non_global_it_like_template?).to be_falsey
          post :create, construct_params(workspace_id: workspace.display_id, template: params)
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:base, :require_workspace_feature, feature: :major_incident)]))
        end

        it 'returns errors if template creation fails' do
          failure_response = double('Response', success?: false, item: template)
          allow_any_instance_of(MajorIncident::PostIncidentReport::Template::CreateService).to receive(:save_template).and_return(failure_response)
          allow_any_instance_of(Helpdesk::PostIncidentReportTemplate).to receive(:errors).and_return(ActiveModel::Errors.new(Helpdesk::PostIncidentReportTemplate.new).tap { |e| e.add(:name, 'cannot be blank') })
          post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:name, 'cannot be blank', code: :invalid_value)]))
        end

        context 'when private_api? is false for post API' do
          before { allow(controller).to receive(:private_api?).and_return(false) }
          before { allow(controller).to receive(:public_api?).and_return(true) }

          it 'returns all pir templates with public_api_index view' do
            params[:related_incident_enabled] = true
            post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
            expect(response).to have_http_status(:created)
            response_body = JSON.parse(response.body)['post_incident_report_template']
            expect(response_body['title']).to eq(params[:title])
            expect(response_body['content_html']).to eq(params[:content_html])
            expect(response_body['state']).to eq(params[:state])
            expect(response_body['updated_by']).to eq(User.current.id)
            expect(response_body).to include('related_incident_enabled')
            expect(response_body['related_incident_enabled']).to be_truthy
            expect([true, false]).to include(response_body['primary'])
            expect(response_body).not_to include('is_related_incident_enabled')
            expect(response_body).not_to include('post_incident_reports')
            expect(response_body).not_to include('created_by')
          end

          it 'returns 400 for global workspace ID' do
            post :create, construct_params(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, template: params)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns 400 for invalid workspace id' do
            post :create, construct_params(workspace_id: Faker::Lorem.word, template: params)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns errors if template creation fails' do
            failure_response = double('Response', success?: false, item: template)
            allow_any_instance_of(MajorIncident::PostIncidentReport::Template::CreateService).to receive(:save_template).and_return(failure_response)
            allow_any_instance_of(Helpdesk::PostIncidentReportTemplate).to receive(:errors).and_return(ActiveModel::Errors.new(Helpdesk::PostIncidentReportTemplate.new).tap { |e| e.add(:name, 'cannot be blank') })
            post :create, construct_params(workspace_id: Workspace.primary_workspace_display_id, template: params)
            expect(response).to have_http_status(:bad_request)
            match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:title, 'cannot be blank', code: :invalid_value)]))
          end
        end
      end
    end

    describe 'GET #show' do
      before do
        template
      end

      it 'renders a template with valid params' do
        get :show, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)['post_incident_report_template']
        expect(response_body['id']).to eq(template.id)
        expect(response_body['title']).to eq(template.name)
      end

      it 'passes with manage_pir_templates privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates create_post_incident_report))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :show, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:ok)
      end

      it 'responds with 404 for invalid id' do
        get :show, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: Faker::Lorem.name)
        expect(response).to have_http_status(:not_found)
      end

      it 'responds with 403 for invalid workspace_id' do
        get :show, controller_params(workspace_id: Faker::Lorem.name, id: template.id)
        expect(response).to have_http_status(:forbidden)
      end

      it 'responds with status code 403 for random id and workspace id' do
        get :show, controller_params(workspace_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 8))
        expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:access_denied))
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :show, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:forbidden)
      end

      context 'when private_api? is false for show API' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'returns all pir templates with public_api_index view' do
          get :show, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_report_template']
          expect(response_body['id']).to eq(template.id)
          expect(response_body['title']).to eq(template.name)
          expect(response_body).to include('related_incident_enabled')
          expect([true, false]).to include(response_body['related_incident_enabled'])
          expect([true, false]).to include(response_body['primary'])
          expect(response_body).not_to include('is_related_incident_enabled')
          expect(response_body).not_to include('post_incident_reports')
          expect(response_body).not_to include('created_by')
        end

        it 'returns 400 for invalid workspace id' do
          post :show, construct_params(workspace_id: Faker::Lorem.word, id: template.id)
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    describe 'PUT #update' do
      before do
        template
      end

      let(:valid_params) { { title: 'Updated Name', content_html: 'Updated template Data', state: 1} }

      context 'with valid parameters' do
        it 'updates the template and renders the response' do
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_report_template']
          expect(response_body['title']).to eq(valid_params[:title])
          expect(response_body['content_html']).to eq(valid_params[:content_html])
          expect(response_body['state']).to eq(valid_params[:state])
          expect(response_body['created_by']).to eq(User.current.id)
          expect(response_body['updated_by']).to eq(User.current.id)
        end
      end

      it 'passes with manage_pir_templates privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
        expect(response).to have_http_status(:ok)
      end

      context 'when the template is marked as primary' do
        let(:valid_params) { { title: 'Updated Name', content_html: 'Updated template Data'} }

        it 'updates the template and renders the response' do
          template = FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, primary: true)
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when the template is marked as primary' do
        let(:invalid_params) { { state: 0} }

        it 'does not update the state of template and returns an error' do
          template = FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, primary: true)
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: invalid_params)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:state, :cannot_perform_this_action_template, type: 'primary', code: :invalid_value)]))
        end
      end

      context 'when the template is default' do
        let(:valid_params) { { title: 'Updated Name', content_html: 'Updated template Data'} }

        it 'does not update the template and returns an error' do
          template = FactoryBot.create(:post_incident_report_template, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME, account_id: @account.id, state: :active)
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:default, :cannot_perform_this_action_template, type: 'default', code: :invalid_value)]))
        end
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
        expect(response).to have_http_status(:forbidden)
      end

      context 'with invalid parameters' do
        it 'does not update invalid template id' do
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: Faker::Number.number, template: valid_params)
          expect(response).to have_http_status(:not_found)
        end

        it 'does not update the template with invalid state' do
          invalid_params = valid_params.merge(state: 'invalid')
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: invalid_params)
          expect(response).to have_http_status(:bad_request)
        end

        it 'does not update the template with invalid params' do
          invalid_params = valid_params.merge(invalid: Faker::Number.number)
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: invalid_params)
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns errors if template update fails' do
          failure_response = double('Response', success?: false, item: template)
          allow_any_instance_of(MajorIncident::PostIncidentReport::Template::UpdateService).to receive(:save_template).and_return(failure_response)
          allow_any_instance_of(Helpdesk::PostIncidentReportTemplate).to receive(:errors).and_return(ActiveModel::Errors.new(template).tap { |e| e.add(:state, 'cannot be nil') })
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
          expect(response).to have_http_status(:bad_request)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:state, 'cannot be nil', code: :invalid_value)]))
        end
      end

      it 'returns bad_request when title is empty' do
        put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params.merge(title: ''))
        expect(response).to have_http_status(:bad_request)
        match_json([bad_request_error_pattern('name', :too_long_too_short, current_count: 0, element_type: 'characters', max_count: 255, min_count: 1)])
      end

      it 'returns bad_request when title becomes empty after HTML sanitization' do
        put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params.merge(title: '<img src=1 href=1 onerror="javascript:alert(1)"></img>'))
        expect(response).to have_http_status(:bad_request)
        match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:name, :blank, code: :invalid_value)]))
      end

      context 'when private_api? is false for put API' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'returns all pir templates with public_api_index view' do
          put :update, construct_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, template: valid_params)
          expect(response).to have_http_status(:ok)
          response_body = JSON.parse(response.body)['post_incident_report_template']
          expect(response_body['title']).to eq(valid_params[:title])
          expect(response_body['content_html']).to eq(valid_params[:content_html])
          expect(response_body['state']).to eq(valid_params[:state])
          expect(response_body['updated_by']).to eq(User.current.id)
          expect(response_body).to include('related_incident_enabled')
          expect([true, false]).to include(response_body['related_incident_enabled'])
          expect([true, false]).to include(response_body['primary'])
          expect(response_body).not_to include('is_related_incident_enabled')
          expect(response_body).not_to include('post_incident_reports')
          expect(response_body).not_to include('created_by')
        end

        it 'returns 400 for invalid workspace id' do
          post :update, construct_params(workspace_id: Faker::Lorem.word, id: template.id, template: valid_params)
          expect(response).to have_http_status(:bad_request)
        end
      end
    end

    describe 'GET #download_sample_file' do
      it 'should download the sample document' do
        get :download_sample_file, format: 'json', params: { workspace_id: Workspace.primary_workspace_display_id }
        expect(response).to have_http_status(:found)
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :download_sample_file, format: 'json', params: { workspace_id: Workspace.primary_workspace_display_id }
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'GET #fetch_transformed_content' do
      before do
        allow(CloudAdapter::Storage).to receive(:read).and_return('<p>Hello World</p>')
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:delete)
      end

      it 'should fetch the transformed html content' do
        get :fetch_transformed_content, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, token: 'sample_output.html')[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['content_html']).to eq('<p>Hello World</p>')
        expect(CloudAdapter::Storage).to have_received(:delete)
      end

      it 'should throw item not found if file doesnt exist' do
        allow(CloudAdapter::Storage).to receive(:exists?).and_return(false)
        get :fetch_transformed_content, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, token: 'sample_output.html')[:params]
        expect(response).to have_http_status(:bad_request)
      end

      it 'should throw bad_request if error is raised while reading the file' do
        allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError)
        get :fetch_transformed_content, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, token: 'sample_output.html')[:params]
        expect(response).to have_http_status(:bad_request)
      end

      it 'should throw error if token is missing' do
        get :fetch_transformed_content, params: controller_params(workspace_id: Workspace.primary_workspace_display_id)[:params]
        expect(response).to have_http_status(:bad_request)
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        get :fetch_transformed_content, params: controller_params(workspace_id: Workspace.primary_workspace_display_id, token: 'sample_output.html')[:params]
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'POST #mark_as_primary' do
      let(:primary_template) { FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, primary: true) }

      before do
        template
      end

      it 'marks the template as primary and renders the response' do
        primary_template
        post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:ok)
        template.reload
        expect(template.primary).to eq(1)
        response_body = JSON.parse(response.body)
        expected_response = PostIncidentReport::TemplateBlueprint.render_as_json(template, view: :private_api, root: :post_incident_report_template)
        expect(response_body).to match_json_expression(expected_response)
      end

      context 'when the template is active' do
        it 'marks the template as primary and renders the response' do
          primary_template
          template = FactoryBot.create(:post_incident_report_template, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME, account_id: @account.id, state: :active)
          post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          expect(response).to have_http_status(:ok)
          template.reload
          expect(template.primary).to eq(1)
        end
      end

      it 'passes with manage_pir_templates privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        primary_template
        post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:ok)
      end

      it 'only template should be primary at a time' do
        primary_template
        post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        primary_template.reload
        template.reload
        expect(primary_template.primary).to eq(0)
        expect(template.primary).to eq(1)
      end

      context 'when the template is inactive' do
        it 'does not update the template and returns an error' do
          primary_template
          template = FactoryBot.create(:post_incident_report_template, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME, account_id: @account.id, state: :inactive)
          post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:state, :cannot_perform_this_action_template, type: 'inactive', code: :invalid_value)]))
        end
      end

      it 'returns errors if template mark as primary fails' do
        primary_template
        failure_response = double('Response', success?: false, item: template)
        allow_any_instance_of(MajorIncident::PostIncidentReport::Template::UpdateService).to receive(:save_template).and_return(failure_response)
        allow_any_instance_of(Helpdesk::PostIncidentReportTemplate).to receive(:errors).and_return(ActiveModel::Errors.new(template).tap { |e| e.add(:primary, 'cannot be nil') })
        post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:bad_request)
      end

      context 'returns a not_found status' do
        it 'when the template ID is invalid' do
          post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: Faker::Number.number(digits: 8))
          expect(response).to have_http_status(:not_found)
        end
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        primary_template
        post :mark_as_primary, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:forbidden)
      end
    end

    describe 'POST #export' do
      before do
        template
      end

      it 'enqueues the worker with expected_template_export_params' do
        expect(SidekiqWorker).to receive(:enqueue).with(Export::Base, hash_including({
          exporter_type: 'pir_template',
          export_type: 'pir_template',
          format: 'docx',
          export_object_id: template.id
        }))
        post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, type: 'docx')
        expect(response).to have_http_status(:accepted)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to eq true
      end

      it 'exports template with default type' do
        post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:accepted)
        response_body = JSON.parse(response.body)
        expect(response_body['success']).to eq true
      end

      it 'responds with error for invalid type' do
        post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, type: 'invalid')
        assert_response 400
        match_json([bad_request_error_pattern('type', :not_included, list: Ticket::PostIncidentReport::Constants::ALLOWED_TEMPLATE_EXPORT_FORMAT.join(','))])
      end

      it 'responds 403 when flag is not enabled' do
        post :export, controller_params(workspace_id: Faker::Number.number(digits: 8), id: Faker::Number.number(digits: 8), type: 'docx')
        expect(JSON.parse(response.body)).to match_json_expression(request_error_pattern(:access_denied))
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:forbidden)
      end

      context 'when private_api? is false for export API' do
        before { allow(controller).to receive(:private_api?).and_return(false) }
        before { allow(controller).to receive(:public_api?).and_return(true) }

        it 'returns accepted status with no response body for public API' do
          expect(SidekiqWorker).to receive(:enqueue).with(Export::Base, hash_including({
            exporter_type: 'pir_template',
            export_type: 'pir_template',
            format: 'docx',
            export_object_id: template.id
          }))
          post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id, type: 'docx')
          expect(response).to have_http_status(:accepted)
          expect(response.body).to be_empty
        end

        it 'returns accepted status with no response body for public API with default type' do
          post :export, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          expect(response).to have_http_status(:accepted)
          expect(response.body).to be_empty
        end
      end
    end

    describe 'DELETE #destroy' do
      before do
        template
      end

      context 'when deleting a post incident report template' do
        it 'marks the template as deleted' do
          delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          expect(response).to have_http_status(:no_content)
          template.reload
          expect(template.deleted).to eq(1)
        end
      end

      it 'passes with manage_pir_templates privilege' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_pir_templates))
        agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:no_content)
      end

      context 'when the template is marked as primary' do
        it 'does not delete the template and returns an error' do
          template = FactoryBot.create(:post_incident_report_template, account_id: @account.id, state: :active, primary: true)
          delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:primary, :cannot_perform_this_action_template, type: 'primary', code: :invalid_value)]))
          template.reload
          expect(template.deleted).to eq(0)
        end
      end

      context 'when the template is default' do
        it 'does not delete the template and returns an error' do
          template = FactoryBot.create(:post_incident_report_template, name: Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME, account_id: @account.id, state: :active)
          delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
          match_json(description: 'Validation failed', errors: ([bad_request_error_pattern(:default, :cannot_perform_this_action_template, type: 'default', code: :invalid_value)]))
          template.reload
          expect(template.deleted).to eq(0)
        end
      end

      it 'throws forbidden when access is not provided' do
        role = create_role(name: Faker::Name.name, privilege_list: %w(manage_post_incident_report))
        agent = add_test_agent(@account, { role: role.id, user_roles_attributes: [{ role_id: role.id }] })
        login_as(agent)
        delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: template.id)
        expect(response).to have_http_status(:forbidden)
      end

      context 'returns a not_found status' do
        it 'when the template ID is invalid' do
          delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: Faker::Number.number(digits: 8))
          expect(response).to have_http_status(:not_found)
        end

        it 'when the template is already deleted' do
          template.deleted = 1
          template.save
          delete :destroy, controller_params(workspace_id: Workspace.primary_workspace_display_id, id: Faker::Number.number(digits: 8))
          expect(template.deleted).to eq(1)
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end
end
