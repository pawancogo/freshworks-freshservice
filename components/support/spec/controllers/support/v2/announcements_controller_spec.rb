# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::AnnouncementsController do
  include Itil::AnnouncementHelper
  include APIAuthHelper
  include Itil::RequesterGroupHelper
  include Itil::ItilModuleHelper
  include AnnouncementTestHelper

  setup :activate_authlogic

  describe 'When support_v2 feature is not enabled' do
    context 'Index Announcements' do
      context 'when request format is html' do
        it 'returns ok' do
          get :index, params: { page: 1 }, format: :html
          expect(response).to have_http_status(:ok)
        end
      end
      context 'when request format is json' do
        it 'returns ok' do
          get :index, params: { page: 1 }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

  describe 'When ally feature is enabled' do
    before_all do
      @user = create_dummy_customer
      @account.reload.itil_announcements.destroy_all
      @list = generate_announcements(15, 1)
    end

    before(:each) do
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
    end

    describe 'Non Logged in case' do

      # GET - Announcements List
      context 'Index Announcements' do
        it 'should render announcement list' do
          get :index, params: { page: 1, per_page: 10 }, format: :json
          expect(response).to have_http_status(:ok)
          json = parse_json(response)
          expect(json['announcements'].size).to eq(10)
        end

        it 'should render announcement list for html request' do
          get :index, params: { page: 1, per_page: 10 }, format: :html
          expect(response).to have_http_status(:ok)
          response.should render_template 'support_v2'
        end

        context 'when page is passed as a non-integer value' do
          it 'renders the announcement list and sanitizes the page number to default_page_number' do
            get :index, params: { page: 'dummy', per_page: 10 }, format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['meta']['current_page']).to eq(1)
          end
        end

        context 'when page is passed as a decimal value' do
          it 'renders the announcement list and sanitizes the page number to default_page_number' do
            get :index, params: { page: 2.2 , per_page: 10 }, format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['meta']['current_page']).to eq(2)
          end
        end

        context 'when page value higher than max value' do
          it 'renders the announcement list and sanitizes the page number to default_page_number' do
            get :index, params: { page: 1000000000000, per_page: 10 }, format: :json
            expect(response).to have_http_status(:ok)
            json = parse_json(response)
            expect(json['meta']['current_page']).to eq(1)
          end
        end
      end

      # GET - Announcement Show
      context 'Show Announcement' do
        it 'render announcement details if announcement visibility is everyone' do
          get :show, params: { id: @list.first.id }, format: :json
          expect(response).to have_http_status(:ok)
          json = parse_json(response)
          expect(json['title']).to eq(@list.first.title)
        end

        context 'announcement visibility is specific group or department' do
          it 'return unauthorized and render login page' do
            allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(nil)
            announcement = generate_announcements_with_grouped_visibility
            get :show, params: { id: announcement.id }, format: :json
            expect(response).to have_http_status(:unauthorized)
          end
        end

        context 'when login is required to see announcement' do
          it 'return the login page' do
            allow(Support::PortalFeatures).to receive(:portal_restricted_for_non_logged_in?).and_return(true)
            get :show, params: { id: @list.first.id }
            expect(response).to have_http_status(:found)
            expect(response).to redirect_to('/support/login')
          end
        end
      end

      # GET - Announcement show with invalid id
      context 'Show Announcement with invalid id' do
        it 'should say record not found' do
          log_in(@user)
          get :show, params: { id: "not_existing_#{Random.rand(10000)}" }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    describe 'Requester log_in' do
      before(:each) do
        log_in(@user)
      end

      # GET - Announcements List
      context 'Index Announcements' do
        it 'should render announcement list' do
          get :index, params: { page: 1 }, format: :json
          expect(response).to have_http_status(:ok)
          parse_json(response)
          json = parse_json(response)
          expect(json['announcements'].size).to eq(10)
        end
      end

      # GET - Announcement Show
      context 'Show Announcement' do
        it 'should render announcement details' do
          get :show, params: { id: @list.first.id }, format: :json
          expect(response).to have_http_status(:ok)
          json = parse_json(response)
          expect(json['title']).to eq(@list.first.title)
        end
      end

      # GET - Announcement show with invalid id
      context 'Show Announcement with invalid id' do
        it 'should say record not found' do
          get :show, params: { id: "not_existing_#{Random.rand(10000)}" }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end

      # GET - Announcement show of other group
      context 'Show Announcement of other group' do
        it 'should say record not found' do
          announcement = generate_announcements_with_grouped_visibility
          get :show, params: { id: announcement.id }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    describe 'Agent log_in' do
      context 'Show Announcement for agent' do
        it 'should redirect to Agent Announcement page' do
          log_in(@agent)
          get :show, params: { id: @list.first.id }
          expect(response.body).to redirect_to itil_announcement_path(@list.first.id)
        end
      end
    end

    describe 'Error Responses' do
      # GET - Announcement show with invalid id
      context 'Show Announcement with invalid id - JSON request' do
        it 'should say record not found' do
          log_in(@user)
          get :show, params: { id: "not_existing_#{Random.rand(10000)}" }, format: :json
          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'Show Announcements - HTML request' do
        it 'should render error template' do
          allow(controller).to receive(:check_agent).and_raise(StandardError)
          get :show, params: { id: "not_existing_#{Random.rand(10000)}" }
          expect(response).to have_http_status(:internal_server_error)
        end
      end
    end

    context 'when the account is an MSP', account_mode: :msp do
      let(:msp_client) { Client.msp_client }
      let!(:announcement) { announcement_with_active_default_client_workspace }

      before(:each) do
        @requester = add_new_user(@account, {})
        msp_client.make_current
        Workspace.current.workspace_users.create(user_id: @requester.id, workspace_id: msp_client.display_id)
      end

      describe '#index' do
        let!(:announcement) { announcement_with_active_default_client_workspace(nil, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

        context 'when requester is not logged in' do
          before { UserSession.find.destroy }

          it 'should not render specific clients announcement' do
            get :index, format: :json
            expect(response).to have_http_status(:found)
            expect(parsed_response).to be_empty
          end
        end

        context 'when requester is logged in' do
          before(:each) do
            log_in(@requester)
          end

          it 'should render announcement for specific clients' do
            get :index, format: :json
            expect(response).to have_http_status(:ok)
            expect(parsed_response['announcements']).to eq([announcement.as_blueprint(view: :support_index)])
            expect(parsed_response['announcements'][0]['title']).to eq(announcement.title)
          end
        end
      end
    end
  end
end
