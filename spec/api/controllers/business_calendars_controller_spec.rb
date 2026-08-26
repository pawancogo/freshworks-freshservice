# frozen_string_literal: true
require 'spec_helper'
RSpec.describe BusinessCalendarsController, type: :controller, v2_controller: true do
  include ControllerTestHelper
  include WorkspaceHelper
  include BusinessCalendarsHelper

  before(:each) do
    setup
    stub_private_api
  end

  after(:each) do
    stub_public_api
  end

  context 'public #index' do
    before do
      @account.business_calendar.delete_all
      stub_public_api
      create_business_calendar
    end
    it 'should render only default business_calendar if multiple_business_hours is not enabled' do
      allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
      get :index, params: controller_params(scope: :account)[:params]
      assert_response(200)
      match_json(business_calendar_index_pattern(@account.business_calendar.default))
    end
    it 'index' do
      get :index, params: controller_params[:params]
      assert_response(200)
    end

    it 'index for listing business calendars' do
      stub_private_api
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      get :index, params: controller_params[:params]
      assert_response(200)
      match_json(business_calendar_index_pattern(@account.business_calendar.all))
    end

    it 'index with link header' do
      per_page = 30
      (per_page + 1).times { create_business_calendar }
      get :index, params: controller_params(per_page: per_page)[:params]
      assert_response(200)
      expect((JSON.parse(response.body)['business_hours'].count == per_page)).to be_truthy
      expect(response.headers['Link']).to(eq("<http://#{@request.host}/api/v2/business_hours?per_page=#{per_page}&page=2>; rel=\"next\""))
      get :index, params: controller_params(per_page: per_page, page: 2)[:params]
      assert_response(200)
      expect((JSON.parse(response.body)['business_hours'].count == 2)).to be_truthy
      expect(response.headers['Link']).to(be_nil)
    end

    it 'index with scope' do
      stub_private_api
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      get :index, params: controller_params(scope: :account)[:params]
      assert_response(200)
      match_json(business_calendar_index_pattern(@account.business_calendar.all))
    end
  end

  context 'when account mode is msp, public #index', account_mode: :msp do
    before do
      stub_public_api
      create_business_calendar
    end
    it 'index api should have workspace ids key in the response' do
      get :index, params: controller_params[:params]
      assert_response(200)
      response_body = JSON.parse(response.body)
      expect(response_body['business_hours'].all? { |h| h.key?('workspace_ids') }).to be true
    end
  end

  context '#show' do
    before(:each) do
      stub_public_api
    end
    it 'show business calendar' do
      stub_private_api
      primary_workspace = Workspace.primary_workspace
      test_role = @account.roles.find_by(name: 'Account Admin')
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      bc = create_business_calendar
      get :show, params: controller_params(id: bc.id)[:params]
      assert_response(200)
      match_json(business_calendar_pattern(bc))
    end

    it 'handle show request for missing business calendar' do
      get :show, params: controller_params(id: Faker::Number.number(digits: 10))[:params]
      assert_response(404)
      expect(response.body).to(eq(''))
    end

    it 'handle show request for invalid business calendar id' do
      get :show, params: controller_params(id: Faker::Number.number(digits: 10))[:params]
      assert_response(404)
      expect(response.body).to(eq(''))
    end
  end

  describe 'Private API' do

    context '#create business calendar' do
      it 'should create business calendar with valid params' do
        post :create, params: construct_params(business_calendar_params)[:params]
        expect(response).to have_http_status(:created)
      end

      it 'should create in esm account' do
        esm_before
        post :create, params: construct_params(business_calendar_params({ workspace_id: @primary_ws.display_id }))[:params]
        expect(response).to have_http_status(:created)
      end

      it 'should render errors if item.save is false' do
        bc = create_business_calendar
        post :create, params: construct_params(business_calendar_params(name: bc.name))[:params]
        expect(response).to have_http_status(:conflict)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
      end

      it 'should render 500 if item.errors is empty and item.save is false' do
        allow_any_instance_of(RecordNotUnique::InstanceMethods).to receive(:save).and_return(false)
        bc = create_business_calendar
        post :create, params: construct_params(business_calendar_params(name: bc.name))[:params]
        expect(response).to have_http_status(:internal_server_error)
      end
    end

    context '#update business calendar' do
      it 'should update business calendar with valid params' do
        bc = create_business_calendar
        put :update, params: construct_params(business_calendar_params.merge({ id: bc.id }))[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'should update business calendar in esm account' do
        esm_before
        bc = create_business_calendar({ workspace_id: @primary_ws.display_id })
        put :update, params: construct_params(business_calendar_params.merge({ id: bc.id, workspace_id: @primary_ws.display_id }))[:params]
        expect(response).to have_http_status(:ok)
      end

      it 'should render errors if item.save is false' do
        bc = create_business_calendar
        bc1 = create_business_calendar
        put :update, params: construct_params(business_calendar_params(name: bc.name).merge({ id: bc1.id }))[:params]
        expect(response).to have_http_status(:conflict)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
      end

      it 'should render 500 if item.errors is empty and item.save is false' do
        bc = create_business_calendar
        bc1 = create_business_calendar
        allow_any_instance_of(RecordNotUnique::InstanceMethods).to receive(:save).and_return(false)
        put :update, params: construct_params(business_calendar_params(name: bc.name).merge({ id: bc1.id }))[:params]
        expect(response).to have_http_status(:internal_server_error)
      end
    end

    context '#destroy business calendar' do
      it 'should destroy business calendar with valid params' do
        bc = create_business_calendar
        delete :destroy, params: controller_params({ id: bc.id })[:params]
        expect(response).to have_http_status(:no_content)
      end

      it 'should not destroy business calendar with invalid params' do
        delete :destroy, params: controller_params({ id: Faker::Number.number(digits: 10) })[:params]
        expect(response).to have_http_status(:not_found)
      end

      it 'should destroy business calendar in esm account' do
        esm_before
        bc = create_business_calendar({ workspace_id: @primary_ws.display_id })
        delete :destroy, params: controller_params({ id: bc.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:no_content)
      end
    end

    context '#validate' do
      it 'should not create without name' do
        post :create, params: construct_params(business_calendar_params.except(:name))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
      end

      it 'should not create with invalid data type as name' do
        post :create, params: construct_params(business_calendar_params({ name: Faker::Number.number(digits: 10).to_i }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
      end

      it 'should not create name with more than 255 characters' do
        post :create, params: construct_params(business_calendar_params({ name: Faker::Lorem.characters(number: 256) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('name')
      end

      it 'should not create with invalid data type as description' do
        post :create, params: construct_params(business_calendar_params({ description: Faker::Number.number(digits: 10).to_i }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('description')
      end

      it 'should not create description with more than 255 characters' do
        post :create, params: construct_params(business_calendar_params({ description: Faker::Lorem.characters(number: 256) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('description')
      end

      it 'should not create without working_hours' do
        params = business_calendar_params
        params[:business_time_data][:working_hours] = nil
        post :create, params: construct_params(params)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('working_hours')
      end

      it 'should not create with invalid data type as working_hours' do
        post :create, params: construct_params(business_calendar_params({ working_hours: Faker::Lorem.characters(number: 256) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('working_hours')
      end

      it 'should not create with more than 7 working_hours' do
        post :create, params: construct_params(business_calendar_params({ working_hours: {}.tap { |h| 8.times { |i| h[i] = [] } } }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('7')
      end

      it 'should not create without week_days' do
        params = business_calendar_params
        params[:business_time_data][:weekdays] = nil
        post :create, params: construct_params(params)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('weekdays')
      end

      it 'should not create with invalid data type as week_days' do
        post :create, params: construct_params(business_calendar_params({ weekdays: Faker::Lorem.characters(number: 256) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('weekdays')
      end

      it 'should not create with more than 7 week_days' do
        post :create, params: construct_params(business_calendar_params({ weekdays: [{}] * 8 }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('weekdays')
      end

      it 'should not create fullweek with invalid data type' do
        post :create, params: construct_params(business_calendar_params({ fullweek: Faker::Lorem.characters(number: 256) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('fullweek')
      end

      it 'should not create with empty timezone' do
        post :create, params: construct_params(business_calendar_params.except(:time_zone))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('time_zone')
      end

      it 'should not create with invalid timezone' do
        post :create, params: construct_params(business_calendar_params({ time_zone: Faker::Lorem.characters(number: 5) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('time_zone')
      end

      it 'should not create with invalid data type as timezone' do
        post :create, params: construct_params(business_calendar_params({ time_zone: Faker::Number.number(digits: 10).to_i }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('time_zone')
      end

      it 'should not create with invalid business_time_data' do
        post :create, params: construct_params(business_calendar_params({ business_time_data: Faker::Lorem.characters(number: 5) }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('business_time_data')
      end

      it 'should not create with invalid data type as holiday_data' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: Faker::Number.number(digits: 10).to_i }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data as nil value' do
        params = business_calendar_params
        params[:business_time_data][:holiday_data] = nil
        post :create, params: construct_params(params)[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements with more than 2 values' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [[Faker::Lorem.characters(number: 4), Faker::Lorem.characters(number: 4), Faker::Lorem.characters(number: 4)]] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements with less than 2 values' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [[Faker::Lorem.characters(number: 4)]] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements with invalid data type' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [[Faker::Lorem.characters(number: 4), Faker::Number.number(digits: 10).to_i]] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements with invalid month' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [['Invalid_Month 30', 'Random Day']] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements with invalid day' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [['Jan 32', 'Random Day']] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end

      it 'should not create with holiday_data elements value with more than 255 characters' do
        post :create, params: construct_params(business_calendar_params({ holiday_data: [['Jan 10', Faker::Lorem.characters(number: 256)]] }))[:params]
        expect(response).to have_http_status(:bad_request)
        expect(JSON.parse(response.body)['errors'][0]['field']).to eq('holiday_data')
      end
    end

    context '#index' do

      describe 'ESM' do
        before(:each) do
          esm_before
          @account.business_calendar.delete_all
          5.times do
            create_business_calendar(business_calendar_params({ workspace_id: @primary_ws.display_id }))
          end
          5.times do
            create_business_calendar(business_calendar_params({ workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }))
          end
        end

        it 'should index with valid params' do
          get :index, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
          expect(response).to have_http_status(:ok)
          resp = JSON.parse(response.body)
          expect(resp['business_hours'].length).to eq(10)
          expect([@primary_ws.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]).to include(resp['business_hours'][0]['workspace_id'])
        end

        it 'should return access denied for invalid workspace' do
          get :index, params: controller_params({ workspace_id: Faker::Number.number(digits: 10) })[:params]
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    context '#show' do
      it 'should show with valid params' do
        business_calendar = create_business_calendar(business_calendar_params)
        get :show, params: controller_params({ id: business_calendar.id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_hours']['id']).to eq(business_calendar.id)
      end

      it 'should return not found for invalid id' do
        get :show, params: controller_params({ id: Faker::Number.number(digits: 10) })[:params]
        expect(response).to have_http_status(:not_found)
      end

      it 'should show with valid params for ESM' do
        esm_before
        business_calendar = create_business_calendar(business_calendar_params({ workspace_id: @primary_ws.display_id }))
        get :show, params: controller_params({ id: business_calendar.id, workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_hours']['id']).to eq(business_calendar.id)
      end

      it 'should return not found for invalid id for ESM' do
        esm_before
        get :show, params: controller_params({ id: Faker::Number.number(digits: 10), workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:not_found)
      end

      it 'should return nil for time_zone without error if no timezone' do
        business_calendar = create_business_calendar
        business_calendar.time_zone = nil
        business_calendar.save(validate: false)
        get :show, params: controller_params({ id: business_calendar.id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_hours']['time_zone']).to eq(nil)
      end
    end

    context '#all_calendars' do
      before do
        @account.business_calendar.delete_all
        # Align thread workspace with what private admin API resolves for collection GETs
        # (Workspace.current drives calendar workspace_id; list uses ws_business_calendars).
        Account.current.workspaces.find_by(primary: true)&.make_current
      end

      it 'should return all calendars' do
        100.times do |i|
          create_business_calendar(business_calendar_params(name: "all_calendars_api_#{i}"))
        end
        get :all_calendars, params: controller_params[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_hours'].length).to eq(100)
        expect(resp['business_hours'][0].keys).to eq(%w[id name])
      end

      it 'should return all calendars with workspace_id' do
        esm_before
        100.times do |i|
          create_business_calendar(business_calendar_params({ workspace_id: @primary_ws.display_id, name: "all_calendars_api_esm_#{i}" }))
        end
        get :all_calendars, params: controller_params({ workspace_id: @primary_ws.display_id })[:params]
        expect(response).to have_http_status(:ok)
        resp = JSON.parse(response.body)
        expect(resp['business_hours'].length).to eq(100)
        expect(resp['business_hours'][0].keys).to eq(%w[id name])
      end
    end
  end
end
