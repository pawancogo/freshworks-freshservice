# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
module Channel
  module Internal
    RSpec.describe RequesterGroupsController, type: :controller, v2_controller: true do
      include JsonPattern
      include Channel::Internal::AuthHelper

      before do
        setup
        stub_private_api
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
      end

      describe 'Employee Journeys' do
        let(:expected_keys) { %w[id name description workspace_id type] }
        let(:requester_group_id) { Account.current.requester_groups.first.id }
        let(:requester_group_ids) { Account.current.requester_groups.map(&:id).join(',') }

        before(:each) do
          Itil::RequesterGroup.create!(name: Faker::Lorem.name, manual_addition: true) unless Account.current.requester_groups.exists?
        end

        describe '#index' do
          it 'returns all requester groups across all workspaces' do
            get(:index, params: controller_params({})[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups']).to be_present
            expect(parsed_response['requester_groups'].first.keys).to match_array(expected_keys)
          end

          it 'supports pagination with page and per_page params' do
            get(:index, params: controller_params(page: 1, per_page: 1)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].size).to be <= 1
          end

          it 'returns 400 for invalid page number' do
            get(:index, params: controller_params(page: 0)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
          end

          it 'returns 400 for invalid page number (negative)' do
            get(:index, params: controller_params(page: -1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
          end

          it 'returns 400 for invalid per_page' do
            get(:index, params: controller_params(per_page: -1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
          end

          it 'returns 400 for invalid per_page (zero)' do
            get(:index, params: controller_params(per_page: 0)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
          end

          it 'returns 400 for per_page exceeding maximum' do
            max_per_page = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:max_per_page]
            get(:index, params: controller_params(per_page: max_per_page + 1)[:params], format: :json)
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors']).to be_present
          end
        end

        context 'Show' do
          it 'Should returns requester group when valid id is passed' do
            get(:show, params: controller_params(id: requester_group_id)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response.size).to eq(1)
            expect(parsed_response['requester_group'].keys).to match_array(expected_keys)
          end

          it 'Should not return requester group when invalid id is passed' do
            get(:show, params: controller_params(id: Faker::Number.number(digits: 12))[:params], format: :json)
            assert_response(404)
          end

          it 'Should return members_count matching actual requester group mappings count' do
            requester_group = Account.current.requester_groups.first
            get(:show, params: controller_params(id: requester_group.id, include: 'members_count')[:params], format: :json)
            expect(response).to have_http_status(:ok)
            response_data = parsed_response['requester_group']
            expect(response_data).to have_key('members_count')
            expect(response_data['members_count']).to eq(requester_group.requester_group_mappings.count)
          end

          it 'Should not return members_count when not included in params' do
            requester_group = Account.current.requester_groups.first
            get(:show, params: controller_params(id: requester_group.id)[:params], format: :json)
            expect(response).to have_http_status(:ok)
            response_data = parsed_response['requester_group']
            expect(response_data).not_to have_key('members_count')
          end

          it 'Should return multiple requester groups when ids are passed' do
            get(:fetch_requesters, params: { ids: requester_group_ids }, format: :json)
            expect(response).to have_http_status(:ok)
            expect(parsed_response['requester_groups'].size).to eq(requester_group_ids.split(',').count)
            response_keys = parsed_response['requester_groups'].first.keys
            expect((expected_keys - response_keys).empty?).to(be(true))
          end

          it 'Should not return requester groups when invalid ids are passed' do
            fake_ids = ''
            get(:fetch_requesters, params: { ids: fake_ids }, format: :json)
            expect(parsed_response['requester_groups'].blank?).to(be(true))
          end

          it 'Should return members_count for each group when include=members_count is passed to fetch_requesters' do
            get(:fetch_requesters, params: { ids: requester_group_ids, include: 'members_count' }, format: :json)
            expect(response).to have_http_status(:ok)
            parsed_response['requester_groups'].each do |rg|
              expect(rg).to have_key('members_count')
            end
          end

          it 'Should not return members_count in fetch_requesters when include param is absent' do
            get(:fetch_requesters, params: { ids: requester_group_ids }, format: :json)
            expect(response).to have_http_status(:ok)
            parsed_response['requester_groups'].each do |rg|
              expect(rg).not_to have_key('members_count')
            end
          end

          describe '#members' do
            let(:requester_group) { Account.current.requester_groups.first }

            it 'returns paginated requesters with meta for valid requester group' do
              get(:members, params: controller_params(id: requester_group_id, page: 1, per_page: 30)[:params], format: :json)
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
              get(:members, params: controller_params(id: requester_group_id, page: 2, per_page: 5)[:params], format: :json)
              expect(response).to have_http_status(:ok)
              expect(parsed_response['meta']['page']).to eq(2)
              expect(parsed_response['meta']['per_page']).to eq(5)
            end

            it 'returns 404 for invalid requester group id' do
              get(:members, params: controller_params(id: Faker::Number.number(digits: 12))[:params], format: :json)
              expect(response).to have_http_status(:not_found)
            end

            context 'pagination validation' do
              it 'returns 400 for invalid page number (zero)' do
                get(:members, params: controller_params(id: requester_group_id, page: 0)[:params], format: :json)
                expect(response).to have_http_status(:bad_request)
              end

              it 'returns 400 for invalid page number (negative)' do
                get(:members, params: controller_params(id: requester_group_id, page: -1)[:params], format: :json)
                expect(response).to have_http_status(:bad_request)
              end

              it 'returns 400 for invalid per_page (zero)' do
                get(:members, params: controller_params(id: requester_group_id, per_page: 0)[:params], format: :json)
                expect(response).to have_http_status(:bad_request)
              end

              it 'returns 400 for invalid per_page (negative)' do
                get(:members, params: controller_params(id: requester_group_id, per_page: -1)[:params], format: :json)
                expect(response).to have_http_status(:bad_request)
              end

              it 'returns 400 for per_page exceeding maximum' do
                max_per_page = GroupConstants::MEMBERS_MAX_PER_PAGE
                get(:members, params: controller_params(id: requester_group_id, per_page: max_per_page + 1)[:params], format: :json)
                expect(response).to have_http_status(:bad_request)
              end

              it 'uses default page when not provided' do
                get(:members, params: controller_params(id: requester_group_id)[:params], format: :json)
                expect(response).to have_http_status(:ok)
                expect(parsed_response['meta']['page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page])
              end

              it 'uses default per_page when not provided' do
                get(:members, params: controller_params(id: requester_group_id)[:params], format: :json)
                expect(response).to have_http_status(:ok)
                expect(parsed_response['meta']['per_page']).to eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
              end
            end
          end
        end
      end
    end
  end
end
