# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe GroupsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper
      include GroupsTestHelper
      include UsersTestHelper
      include BusinessCalendarsHelper
      let(:group_ids) { Account.current.groups.map(&:id) }
      before do
        setup
        stub_private_api
        @controller.request.env["HTTP_AUTHORIZATION"] = auth_token
      end

      describe '#index' do
        let(:index_expected_keys) { %w[id name workspace_id] }

        it 'returns groups for the default workspace context' do
          get(:index, params: controller_params[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['groups']).to be_present
          expect(parsed_response['groups'].first.keys).to include(*index_expected_keys)
        end

        it 'supports pagination with page and per_page params' do
          get(:index, params: controller_params(page: 1, per_page: 1)[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['groups'].size).to eq(1)
        end
      end
      it "show with invalid group" do
        get(:show, params: construct_params(id: -1)[:params])
        assert_response(404)
      end
      it "show with valid group" do
        group = @account.groups.first
        get(:show, params: controller_params(id: group.id)[:params])
        response_data = JSON.parse(response.body)["group"]
        assert_response(200)
        expect(response_data["name"]).to(eq(group.name))
      end
      it "account data version header absence for channel api" do
        stub_private_api
        group = @account.groups.first
        get(:show, params: construct_params(id: group.id)[:params])
        expect(@response.headers["X-Account-Data-Version"]).to(be_nil)
      end
      it "show for ocs" do
        stub_private_api
        group = @account.groups.first
        group.business_calendar_id = create_business_calendar.id
        group.save!
        get(:show, params: controller_params(id: group.id, include: 'business_calendar')[:params])
        response_data = JSON.parse(response.body)["group"]
        assert_response(200)
        expect(response_data['name']).to(eq(group.name))
        expect(response_data['workspace_id']).to(eq(group.workspace_id))
        expect(response_data['business_calendar']['name']).to(eq(group.business_calendar.name))
      end
      it "show error for ocs for invalid include" do
        stub_private_api
        group = @account.groups.first
        group.business_calendar_id = create_business_calendar.id
        group.save!
        get(:show, params: controller_params(id: group.id, include: 'business_calendar_1')[:params])
        assert_response(400)
      end
      it "set ocs schedule id for valid group" do
        begin
          @account.features.oncall_scheduling.create
          @account.reload
          group = @account.groups.first
          group.ocs_schedule_id = 1
          put(:update, params: construct_params(id: group.id, ocs_schedule_id: 1)[:params])
          response_data = JSON.parse(response.body)["group"]
          assert_response(200)
          expect(response_data['ocs_schedule_id']).to(eq(group.ocs_schedule_id))
        ensure
          @account.features.oncall_scheduling.destroy!
        end
      end
      it "set ocs schedule id for invalid group" do
        begin
          @account.features.oncall_scheduling.create
          @account.reload
          put(:update, params: construct_params(id: -1, ocs_schedule_id: 1)[:params])
          assert_response(404)
        ensure
          @account.features.oncall_scheduling.destroy!
        end
      end
      it "set ocs schedule id null for valid group" do
        begin
          @account.features.oncall_scheduling.create
          @account.reload
          group = @account.groups.first
          put(:update, params: construct_params(id: group.id, ocs_schedule_id: nil)[:params])
          response_data = JSON.parse(response.body)["group"]
          assert_response(200)
          expect(response_data['ocs_schedule_id']).to(be_nil)
        ensure
          @account.features.oncall_scheduling.destroy!
        end
      end
      it "set ocs schedule id null for invalid group" do
        begin
          @account.features.oncall_scheduling.create
          @account.reload
          put(:update, params: construct_params(id: -1, ocs_schedule_id: nil)[:params])
          assert_response(404)
        ensure
          @account.features.oncall_scheduling.destroy!
        end
      end
      it "set ocs schedule id for valid group without oncall scheduling feature" do
        group = @account.groups.first
        @account.features.oncall_scheduling.destroy! if @account.oncall_scheduling_enabled?
        put(:update, params: construct_params(id: group.id, ocs_schedule_id: 1)[:params])
        match_json([bad_request_error_pattern("ocs_schedule_id", :invalid_field)])
      end

      it 'show with members_count include' do
        group = @account.groups.first
        get(:show, params: controller_params(id: group.id, include: 'members_count')[:params])
        response_data = JSON.parse(response.body)['group']
        assert_response(200)
        expect(response_data).to have_key('members_count')
        expect(response_data['members_count']).to eq(group.agent_groups.count)
      end

      it 'show without members_count include does not return members_count' do
        group = @account.groups.first
        get(:show, params: controller_params(id: group.id)[:params])
        response_data = JSON.parse(response.body)['group']
        assert_response(200)
        expect(response_data).not_to have_key('members_count')
      end

      it 'Should retrun multiple requester groups when ids are passed as string' do
        expected_keys = %w[id name workspace_id]
        get(:fetch_groups, params: { ids: group_ids.join(',') }, format: :json)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['groups'].size).to eq(group_ids.count)
        response_keys = parsed_response['groups'].first.keys
        expect((expected_keys - response_keys).empty?).to(be(true))
      end

      it 'Should return multiple groups when ids are passed as array' do
        get(:fetch_groups, params: { ids: group_ids }, format: :json)
        expect(response).to have_http_status(:ok)
        expect(parsed_response['groups'].size).to eq(group_ids.count)
      end

      it 'Should not return requester groups when invalid ids are passed' do
        fake_ids = ''
        get(:fetch_groups, params: { ids: fake_ids }, format: :json)
        expect(parsed_response['groups'].blank?).to(be(true))
      end

      describe '#all_groups' do
        it 'returns all groups across all workspaces' do
          get(:all_groups, params: controller_params({})[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['groups'].size).to eq(@account.groups.count)
        end

        it 'supports pagination with page and per_page params' do
          get(:all_groups, params: controller_params(page: 1, per_page: 1)[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['groups'].size).to eq(1)
        end

        it 'returns 400 for invalid page number' do
          get(:all_groups, params: controller_params(page: 0)[:params], format: :json)
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns 400 for invalid page number (negative)' do
          get(:all_groups, params: controller_params(page: -1)[:params], format: :json)
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns 400 for invalid per_page' do
          get(:all_groups, params: controller_params(per_page: -1)[:params], format: :json)
          expect(response).to have_http_status(:bad_request)
        end

        it 'returns 400 for per_page exceeding maximum' do
          max_per_page = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page]
          get(:all_groups, params: controller_params(per_page: max_per_page + 1)[:params], format: :json)
          expect(response).to have_http_status(:bad_request)
        end
      end

      describe '#members' do
        let(:group) { @account.groups.first }

        it 'returns paginated agents with meta for valid group' do
          get(:members, params: controller_params(id: group.id, page: 1, per_page: 30)[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response).to have_key('users')
          expect(parsed_response).to have_key('meta')
          expect(parsed_response['meta'].keys).to match_array(%w[count page per_page])
          expect(parsed_response['meta']['page']).to eq(1)
          expect(parsed_response['meta']['per_page']).to eq(30)
          parsed_response['users'].each do |user|
            expect(user).to have_key('id')
            expect(user).to have_key('name')
            expect(user).to have_key('email')
          end
        end

        it 'uses page and per_page from member filter params in meta' do
          get(:members, params: controller_params(id: group.id, page: 2, per_page: 5)[:params], format: :json)
          expect(response).to have_http_status(:ok)
          expect(parsed_response['meta']['page']).to eq(2)
          expect(parsed_response['meta']['per_page']).to eq(5)
        end

        it 'returns 404 for invalid group id' do
          get(:members, params: controller_params(id: -1)[:params], format: :json)
          expect(response).to have_http_status(:not_found)
        end

        context 'pagination validation' do
          it 'returns 400 for invalid page number (zero)' do
            get(:members, params: controller_params(id: group.id, page: 0)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns 400 for invalid page number (negative)' do
            get(:members, params: controller_params(id: group.id, page: -1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns 400 for invalid per_page (zero)' do
            get(:members, params: controller_params(id: group.id, per_page: 0)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns 400 for invalid per_page (negative)' do
            get(:members, params: controller_params(id: group.id, per_page: -1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
          end

          it 'returns 400 for per_page exceeding maximum' do
            max_per_page = GroupConstants::MEMBERS_MAX_PER_PAGE
            get(:members, params: controller_params(id: group.id, per_page: max_per_page + 1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
          end

          it 'uses default page when not provided' do
            get(:members, params: controller_params(id: group.id)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['meta']['page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page])
          end

          it 'uses default per_page when not provided' do
            get(:members, params: controller_params(id: group.id)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['meta']['per_page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
          end
        end
      end
    end
  end
end
