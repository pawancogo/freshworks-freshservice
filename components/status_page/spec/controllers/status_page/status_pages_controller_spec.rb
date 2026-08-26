# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::StatusPagesController, type: :controller, v2_controller: true do
  routes { StatusPage::Engine.routes }
  include WorkspaceHelper
  include WorkspacesHelper
  include RolesHelper
  include ControllerTestHelper

  before do
    setup
    stub_private_api
  end

  let(:global_ws) { Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]) }
  let(:primary_ws) { Workspace.primary_workspace }

  let(:hr_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:hr] }) }
  describe '#create' do
    context 'without ESM feature' do
      before do
        log_in(@agent)
        @account.reload
        @account.features.status_page.create
        Config.destroy_status_page!
        @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
        BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
        allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(domain: Faker::Internet.domain_name, org_uid: Faker::Number.number(digits: 6)))
        allow_any_instance_of(StatusPage::CreateStatusPageService).to receive(:status_page_temp_flags).and_return({})
      end

      it 'does not create when feature is not present' do
        @account.features.status_page.destroy
        @account.reset_feature_from_cache_variable
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:forbidden)
        expect(Config.status_page(Workspace.current)).to be_nil
      ensure
        @account.features.status_page.create
      end

      it 'does not create when params are missing' do
        params = status_page_request_body
        params[:status_page].delete(:domain)
        post :create, params: params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(Config.status_page(Workspace.current)).to be_nil
        expect(JSON.parse(response.body)['description']).to eq('Validation failed')
      end

      it 'does not create when domain is invalid' do
        params = status_page_request_body
        params[:status_page][:domain] = 'test'
        post :create, params: params, format: :json
        expect(response).to have_http_status(:bad_request)
        expect(Config.status_page(Workspace.current)).to be_nil
        expect(parsed_response['errors'][0]['field']).to eq('domain')
        expect(parsed_response['description']).to eq('Validation failed')
      end

      it 'renders unauthorized response when status page throws unauthorized' do
        exception = RestClient::Unauthorized.new(build_exception(401))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:unauthorized)
      end

      it 'renders bad request response when status page throws bad request' do
        exception = RestClient::BadRequest.new(build_exception(400))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'renders unprocessable entity response when domain name already taken' do
        error_msg = {
          errors: {
              domain: [
                  'Domain already taken'
              ]
          }
        }
        exception = RestClient::UnprocessableEntity.new(build_exception(422, error_msg.to_json))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(JSON.parse(response.body)['errors']['domain'][0]).to eq('Domain already taken')
      end

      it 'renders unprocessable entity response when status page throws unprocessable entity' do
        exception = RestClient::UnprocessableEntity.new(build_exception(422))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'renders unprocessable entity response when response body is invalid' do
        exception = RestClient::UnprocessableEntity.new(build_exception(422), Faker::Lorem.word)
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
      end

      it 'renders 500 response when status page throws internal server error' do
        exception = RestClient::InternalServerError.new(build_exception(500))
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_raise(exception)
        post :create, params: status_page_request_body, format: :json
        expect(response).to have_http_status(:internal_server_error)
      end

      context 'with manage_status_page_configs privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_status_page_configs])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        it 'creates status page' do
          @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
          BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
          allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(domain: Faker::Internet.domain_name, org_uid: Faker::Number.number(digits: 6)))
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
          post :create, params: status_page_request_body, format: :json
          expect(response).to have_http_status(:created)
          expect(Config.status_page(Workspace.current)).not_to be_nil
        end

        it 'creates a new status page when one already exists' do
          @request.headers['authorization'] = 'Bearer fwoauth_tokenval'
          BaseRedis.set_key(Redis::RedisKeys::FID_OAUTH_SUPPORT, true)
          allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(domain: Faker::Internet.domain_name, org_uid: Faker::Number.number(digits: 6)))
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
          save_status_page_config
          expect(Config.status_page_config(Workspace.current)[:status_pages].size).to eq(1)
          post :create, params: status_page_request_body, format: :json
          expect(response).to have_http_status(:created)
          expect(Config.status_page_config(Workspace.current)[:status_pages].size).to eq(2)
        end
      end
    end

    context 'with ESM feature' do
      before do
        allow_any_instance_of(Account).to receive(:organisation_from_cache).and_return(Organisation.new(domain: Faker::Internet.domain_name, org_uid: Faker::Number.number(digits: 6)))
        @account.reload
        @account.features.status_page.create
        Config.destroy_status_page!
      end

      after do
        Config.destroy_status_page!
      end

      context 'when private is boolean' do
        let(:params) do
          status_page_request_body.tap do |hsh|
            hsh[:status_page][:private] = true
          end
        end

        it 'should create a new status page' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
          post :create, params: params, format: :json
          expect(response).to have_http_status(:created)
          expect(Config.status_page(Workspace.current)).not_to be_nil
        end
      end

      context 'when private is not boolean' do
        let(:params) do
          status_page_request_body.tap do |hsh|
            hsh[:status_page][:private] = Faker::Lorem.word
          end
        end

        it 'does not create a new status page' do
          post :create, params: params, format: :json
          expect(response).to have_http_status(:bad_request)
          response_data = JSON.parse(response.body)
          expect(response_data['errors'][0]).to eq({'field' => 'private', 'message' => 'The value provided is of type String.It should be of type Boolean', 'code' => 'datatype_mismatch'})
        end
      end

      it 'renders forbidden when we try to create a status page in non IT workspace' do
        post :create, params: status_page_request_body(hr_ws.display_id), format: :json
        expect(response).to have_http_status(:forbidden)
        expect(parsed_response['message']).to eq('The status_page feature(s) is/are not supported in this workspace')
      end

      it 'renders forbidden when we try to create a status page in global workspace' do
        post :create, params: status_page_request_body(global_workspace.display_id), format: :json
        expect(response).to have_http_status(:forbidden)
        expect(parsed_response['message']).to eq('The status_page feature(s) is/are not supported in this workspace')
      end

      it 'creates status page when we try to create a status page in IT workspace' do
        primary_workspace.make_current
        allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
        post :create, params: status_page_request_body(primary_workspace.display_id), format: :json
        expect(response).to have_http_status(:created)
        expect(Config.status_page(primary_workspace)).to be_present
      end

      context 'when an old status page is deleted' do
        before do
          primary_workspace.make_current
          save_status_page_config(count: 0)
        end
        after do
          Config.destroy_status_page!
        end
        it 'should create a new status page' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
          post :create, params: status_page_request_body, format: :json
          expect(response).to have_http_status(:created)
          expect(Config.status_page(primary_workspace)).to be_present
        end
      end

      context 'when a status page exists' do
        before do
          primary_workspace.make_current
        end

        it 'creates a new status page when one already exists' do
          allow_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(status_page_response_data)
          save_status_page_config
          expect(Config.status_page_config(primary_workspace)[:status_pages].size).to eq(1)
          post :create, params: status_page_request_body, format: :json
          expect(response).to have_http_status(:created)
          expect(Config.status_page_config(primary_workspace)[:status_pages].size).to eq(2)
        end
      end
    end
  end

  describe '#index' do
    shared_examples 'list status page' do
      it 'lists the status page for an account' do
        status_page_config = save_status_page_config
        get :index, params: controller_params(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)[:params]
        expect(response).to have_http_status(:ok)
        expect(status_page_config.config[:status_pages][0]).to eq(parsed_response['status_pages'][0].symbolize_keys!)
      end
    end

    context 'without ESM feature' do
      before do
        log_in(@agent)
        @account.reload
        @account.features.status_page.create
        Config.destroy_status_page!
      end

      include_examples 'list status page'
      context 'with manage_status_page_configs privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_status_page_configs])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        include_examples 'list status page'
      end

      context 'with manage_status_page_incidents privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_status_page_incidents])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        include_examples 'list status page'
      end

      context 'with manage_tickets privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        include_examples 'list status page'
      end

      context 'with view_changes privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_changes])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        include_examples 'list status page'
      end

      context 'with manage_change_lifecycle privilege' do
        before do
          test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_change_lifecycle])
          agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
          login_as(agent)
        end

        include_examples 'list status page'
      end
    end

    context 'with ESM feature' do
      before do
        @account.reload
        @account.features.status_page.create
        Config.destroy_status_page!
        primary_workspace.make_current
        save_status_page_config
      end

      it 'return empty array when there are no status pages available for a workspace' do
        Config.destroy_status_page!
        get :index, params: controller_params(workspace_id: primary_workspace.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['status_pages'].size).to eq(0)
      end

      it 'lists the status page for a workspace' do
        get :index, params: controller_params(workspace_id: primary_workspace.display_id)[:params]
        expect(response).to have_http_status(:ok)
        expect(Config.status_page_config(primary_workspace)[:status_pages][0]).to eq(parsed_response['status_pages'][0].symbolize_keys!)
      end

      it 'renders forbidden when we try to list status pages in non IT workspace' do
        post :create, params: status_page_request_body(hr_ws.display_id), format: :json
        expect(response).to have_http_status(:forbidden)
        expect(parsed_response['message']).to eq('The status_page feature(s) is/are not supported in this workspace')
      end
    end
  end
end
