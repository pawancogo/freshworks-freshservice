# frozen_string_literal: true
module Itil
  RSpec.describe ApiCabsController, type: :controller, v2_controller: true do
    include Itil::ItilModuleHelper

    before(:each) do
      setup
    end

    def wrap_cname(params)
      { api_cab: params }
    end

    let(:user) { add_test_agent(@account) }

    describe 'tests to verify private cab apis' do

      before(:each) do
        stub_private_api
      end

      describe 'GET #index' do
        context 'when called without any parameters' do
          it 'should verify cabs response' do
            get :index, params: controller_params[:params]
            expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
            expect(JSON.parse(response.body)).to match_json_expression(Itil::CabBlueprint.render_as_json(current_account.cabs, view: :private_api, root: :cabs))
          end
        end
      end

      describe '#privilege' do
        before(:each) do
          # Privileges required to view CAB Get/List API is edit_changes or manage_agents
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).with(:edit_changes, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(false)
        end

        context 'when called by user without edit_changes or manage_agents privilege' do
          it 'should not list cabs data' do
            get :index, params: controller_params[:params]
            expect(response).to have_http_status(403)
          end
        end
      end
    end

    describe 'tests for verifying public apis' do

      before(:each) do
        stub_public_api
        log_in(@agent)
      end

      describe 'GET #index' do
        context 'when called without any filters or params' do
          it 'should list all cabs associated with the account' do
            @account.cabs.destroy_all
            cab1 = create_cab(@account, 'cab1', 'this is cab1')
            cab2 = create_cab(@account, 'cab2', 'this is cab2')

            get :index, params: controller_params[:params]
            expect(response).to have_http_status(:ok)

            json_response = JSON.parse(response.body)
            expect(json_response).to have_key('cabs')
            expect(json_response['cabs'].length).to eq(2)

            expect(json_response['cabs'][0]['id']).to eq(cab1.id)
            expect(json_response['cabs'][0]['name']).to eq(cab1.name)
            expect(json_response['cabs'][0]['description']).to eq(cab1.description)

            expect(json_response['cabs'][1]['id']).to eq(cab2.id)
            expect(json_response['cabs'][1]['name']).to eq(cab2.name)
            expect(json_response['cabs'][1]['description']).to eq(cab2.description)

          end
        end

        context 'when called with page and per_page filter' do
          it 'should list all cabs associated with the account according to the per_page and page filters' do
            @account.cabs.destroy_all
            _cab1 = create_cab(@account, 'cab1', 'this is cab1')
            cab2 = create_cab(@account, 'cab2', 'this is cab2')
            get :index, params: controller_params({ per_page: 1, page: 2 })[:params]
            expect(response).to have_http_status(:ok)

            json_response = JSON.parse(response.body)
            expect(json_response).to have_key('cabs')
            expect(json_response['cabs'].length).to eq(1)
            expect(json_response['cabs'][0]['id']).to eq(cab2.id)
            expect(json_response['cabs'][0]['name']).to eq(cab2.name)
            expect(json_response['cabs'][0]['description']).to eq(cab2.description)

          end
        end

        context 'when filters are present in the api call other than page and per_page' do
          it 'should send bad_request error response' do
            get :index, params: controller_params({ include: 'some_query' })[:params]
            expect(response).to have_http_status(:bad_request)
          end
        end
      end

      describe 'GET #show' do
        context 'when called without any filters or params' do
          it 'should send the specific cab details' do
            @account.cabs.destroy_all
            cab = create_cab(@account, 'cab', 'this is a cab')
            add_member_to_cab(cab, user.id)

            get :show, params: { id: cab.id }, format: :json
            expect(response).to have_http_status(:ok)

            json_response = JSON.parse(response.body)
            expect(json_response).to have_key('cab')
            expect(json_response['cab']['id']).to eq(cab.id)
            expect(json_response['cab']['name']).to eq(cab.name)
            expect(json_response['cab']['description']).to eq(cab.description)
            expect(json_response['cab']['created_at']).to eq(cab.created_at.utc.iso8601)
            expect(json_response['cab']['updated_at']).to eq(cab.updated_at.utc.iso8601)
            expect(json_response['cab']['members']).to eq(cab.users.ids)
            expect(json_response['cab']).not_to include('member_details')
          end
        end

        context 'when called with query string param other than include=member_details' do
          it 'should send bad_request error response' do
            @account.cabs.destroy_all
            cab = create_cab(@account, 'cab', 'this is a cab')
            add_member_to_cab(cab, user.id)

            get :show, params: { id: cab.id, include: 'agents' }
            expect(response).to have_http_status(:bad_request)
          end
        end

        context 'when called with query string param include=member_details' do
          it 'should send detailed cab response with member details' do
            @account.cabs.destroy_all
            cab = create_cab(@account, 'cab', 'this is a cab')

            get :show, params: { id: cab.id, include: 'member_details' }, format: :json
            expect(response).to have_http_status(:ok)

            json_response = JSON.parse(response.body)
            expect(json_response).to have_key('cab')
            expect(json_response['cab']['id']).to eq(cab.id)
            expect(json_response['cab']['name']).to eq(cab.name)
            expect(json_response['cab']['description']).to eq(cab.description)
            expect(json_response['cab']['created_at']).to eq(cab.created_at.utc.iso8601)
            expect(json_response['cab']['updated_at']).to eq(cab.updated_at.utc.iso8601)
            expect(json_response['cab']['members']).to eq(cab.users.ids)
            expect(json_response['cab']).to include('member_details')
          end
        end
      end

      describe 'DELETE #destroy' do
        context 'when delete is called for a cab id' do
          it 'should delete the specified cab and send a success response' do
            user.make_current
            @account.cabs.destroy_all
            cab = create_cab(@account, 'cab1', 'this is cab1')

            delete :destroy, params: { id: cab.id }
            expect(response).to have_http_status(:no_content)
          end
        end

        context 'when delete is called for a cab id which is not present' do
          it 'should send a not found error response' do
            delete :destroy, params: { id: 20202 }
            expect(response).to have_http_status(:not_found)
          end
        end
      end

      describe '#privilege' do
        before(:each) do
          # Privileges required to view CAB Get/List API is edit_changes or manage_agents
          allow_any_instance_of(User).to receive(:privilege?).with(:manage_agents, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(false)
          allow_any_instance_of(User).to receive(:privilege?).with(:edit_changes, nil, options: ({ workspace_id: nil, account_level_access: false })).and_return(false)
        end

        context 'when called by user without admin_task privileges' do
          it 'should not list cabs data' do
            get :index, params: controller_params[:params]
            expect(response).to have_http_status(403)
          end
        end
      end
    end

    describe '#create' do
      it 'should create a cab without members' do
        cab_name = Faker::Lorem.characters(number: 10)
        cab_description = Faker::Lorem.paragraph
        post(:create, params: construct_params({}, name: cab_name, description: cab_description)[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['name']).to eq(cab_name)
        expect(result['cab']['description']).to eq(cab_description)
      end

      it 'should create a cab with members' do
        ag_usr1 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        ag_usr2 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        ag_usr3 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        add_member_ids = [ ag_usr1.id, ag_usr2.id, ag_usr3.id ]
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['members'] - add_member_ids).to eq(add_member_ids - result['cab']['members'])
      end

      it 'should not create a cab when invalid member ids are passed' do
        add_member_ids = [ 99999 ]
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('members')
        expect(error['message']).to eq("There are no records matching the ids: '99999'")
      end

      it 'should not create a cab when name is not unique' do
        cab_name = Faker::Lorem.characters(number: 10)
        create_cab(@account, cab_name, Faker::Lorem.paragraph)
        post(:create, params: construct_params({}, name: cab_name, description: Faker::Lorem.paragraph)[:params])
        assert_response(409)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('name')
        expect(error['message']).to eq('It should be a unique value')
      end

      it 'should not create a cab when more than 100 members are passed in add_members' do
        add_member_ids = []
        (ApiConstants::MAX_BULK_ITEMS + 1).times do |i|
          add_member_ids << i + 1
        end
        post(:create, params: construct_params({}, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('add_members')
        expect(error['message']).to eq("Total add_members params size is #{ ApiConstants::MAX_BULK_ITEMS + 1 }, it should not exceed #{ ApiConstants::MAX_BULK_ITEMS }")
      end
    end

    describe '#update' do
      it 'should update a cab' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_to_cab(cab, user.id)
        cab_name = Faker::Lorem.characters(number: 10)
        cab_description = Faker::Lorem.paragraph
        post(:update, params: construct_params({id: cab.id}, name: cab_name, description: cab_description)[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['name']).to eq(cab_name)
        expect(result['cab']['description']).to eq(cab_description)
      end

      it 'should add members to a cab' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        ag_usr1 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        ag_usr2 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        ag_usr3 = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
        add_member_ids = [ ag_usr1.id, ag_usr2.id, ag_usr3.id ]
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['members'] - add_member_ids).to eq(add_member_ids - result['cab']['members'])
      end

      it 'should remove members from a cab' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_to_cab(cab, user.id)
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, remove_members: [ user.id ] )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        assert_empty(result['cab']['members'])
      end

      it 'should add and remove members from a cab' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_to_cab(cab, user.id)
        add_member_ids = Array(add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id).id)
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids, remove_members: [ user.id ] )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['members']).to eq(add_member_ids)
      end

      it 'should silenlty ignore when members already part of the cab are passed in add_members' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_to_cab(cab, user.id)
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: [ user.id ] )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['members']).to eq([ user.id ])
      end

      it 'should silenlty ignore when members not part of the cab are passed in remove_members' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, remove_members: [ user.id ] )[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        assert_empty(result['cab']['members'])
      end

      it 'should not update a cab when invalid member ids are passed' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_ids = [ 99999 ]
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('members')
        expect(error['message']).to eq("There are no records matching the ids: '99999'")
      end

      it 'should not update a cab when same member ids are passed in remove_members and add_members' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: [ user.id ], remove_members: [ user.id ])[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('members')
        expect(error['message']).to eq('Same ids present in both add_members and remove_members')
      end

      it 'should not update a cab when name is not unique' do
        cab_name = Faker::Lorem.characters(number: 10)
        create_cab(@account, cab_name, Faker::Lorem.paragraph)
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        post(:update, params: construct_params({ id: cab.id }, name: cab_name, description: Faker::Lorem.paragraph)[:params])
        assert_response(409)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('name')
        expect(error['message']).to eq('It should be a unique value')
      end

      it 'should not update a cab when more than 100 members are passed in add_members' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        add_member_ids = []
        (ApiConstants::MAX_BULK_ITEMS + 1).times do |i|
          add_member_ids << i + 1
        end
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, add_members: add_member_ids )[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('add_members')
        expect(error['message']).to eq("Total add_members params size is #{ ApiConstants::MAX_BULK_ITEMS + 1 }, it should not exceed #{ ApiConstants::MAX_BULK_ITEMS }")
      end

      it 'should create cab with created_at' do
        request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
        cab_name = Faker::Lorem.characters(number: 10)
        cab_description = Faker::Lorem.paragraph
        created_at = 2.days.ago.to_datetime
        post(:create, params: construct_params({}, created_at: created_at, name: cab_name, description: cab_description)[:params])
        assert_response(200)
        result = JSON.parse(response.body)
        expect(result['cab']['name']).to eq(cab_name)
        expect(result['cab']['created_at'].to_datetime.to_i).to eq(created_at.to_i)
      end

      it 'should not create cab with created_at' do
        cab_name = Faker::Lorem.characters(number: 10)
        cab_description = Faker::Lorem.paragraph
        created_at = 2.days.ago.to_datetime
        post(:create, params: construct_params({}, created_at: created_at, name: cab_name, description: cab_description)[:params])
        assert_response(400)
        error = JSON.parse(response.body)['errors'].first
        expect(error['field']).to eq('created_at')
        expect(error['message']).to eq('Unexpected/invalid field in request')
      end

      it 'should not update a cab when more than 100 members are passed in remove_members' do
        cab = create_cab(@account, Faker::Lorem.characters(number: 10), Faker::Lorem.paragraph)
        remove_member_ids = []
        (ApiConstants::MAX_BULK_ITEMS + 1).times do |i|
          remove_member_ids << i + 1
        end
        post(:update, params: construct_params({ id: cab.id }, name: Faker::Lorem.characters(number: 10), description: Faker::Lorem.paragraph, remove_members: remove_member_ids )[:params])
        assert_response(400)
        result = JSON.parse(response.body)
        error = result['errors'].first
        expect(error['field']).to eq('remove_members')
        expect(error['message']).to eq("Total remove_members params size is #{ ApiConstants::MAX_BULK_ITEMS + 1 }, it should not exceed #{ ApiConstants::MAX_BULK_ITEMS }")
      end
    end
  end
end
