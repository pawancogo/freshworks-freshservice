# frozen_string_literal: true

require 'spec_helper'

module JourneyUser
  RSpec.describe UsersController, type: :controller, v2_controller: true do
    let(:admin_user) { @account.users.find_by(email: 'sample@freshservice.com') }

    # Mirrors GET /api/_/journey/users (private scope); default request_params use v2.
    def journey_params(extra = {})
      controller_params({ version: 'private' }.merge(extra))
    end

    before do
      setup
      stub_private_api
      Account.current.features.journeys.create unless Account.current.features_included?(:journeys)
    end

    describe 'GET #index' do
      it 'returns 200 with well-formed payload for ids (same as integration cookie/header success case)' do
        get(:index, params: journey_params(
          ids: [admin_user.id],
          page_no: 1,
          limit: 10
        )[:params])
        assert_response(200)
        body = JSON.parse(response.body)
        expect(body).to have_key('users')
        expect(body['users']).to be_an(Array)
        first = body['users'].first
        expect(first).to include('id', 'name', 'email')
        expect(first).to have_key('avatar_url')
        expect(body['meta']).to include('page_no' => 1, 'limit' => 10)
      end

      it 'returns 400 invalid_filter_params when no filters provided' do
        get(:index, params: journey_params({})[:params])
        assert_response(400)
        expect(response.body.to_s).to include('invalid_filter_params')
      end

      it 'returns 200 with well-formed payload for requester_group_ids' do
        get(:index, params: journey_params(
          requester_group_ids: [456],
          page_no: 2,
          limit: 3
        )[:params])
        assert_response(200)
        body = JSON.parse(response.body)
        expect(body['users']).to be_an(Array)
        expect(body['meta']).to include('page_no' => 2, 'limit' => 3)
      end

      it 'returns 200 with well-formed payload for agent_group_ids' do
        get(:index, params: journey_params(
          agent_group_ids: [123],
          page_no: 1,
          limit: 5
        )[:params])
        assert_response(200)
        body = JSON.parse(response.body)
        expect(body['users']).to be_an(Array)
        expect(body['meta']).to include('page_no' => 1, 'limit' => 5)
      end

      it 'returns 403 when journeys feature is disabled (require_feature guard)' do
        Account.current.features.journeys.destroy
        get(:index, params: journey_params(ids: [admin_user.id])[:params])
        assert_response(403)
        expect(response.body).to include('require_feature').or include('You are not authorized')
      end

      it 'returns 400 when more than one filter type is provided' do
        get(:index, params: journey_params(ids: admin_user.id, agent_group_ids: '1')[:params])
        assert_response(400)
      end

      it 'accepts comma-separated ids string (extract_ids)' do
        get(:index, params: journey_params(ids: "#{admin_user.id}, #{admin_user.id}")[:params])
        assert_response(200)
        body = JSON.parse(response.body)
        expect(body['users'].map { |u| u['id'] }).to eq([admin_user.id])
      end

      it 'clamps page_no to at least 1' do
        get(:index, params: journey_params(ids: [admin_user.id], page_no: 0, limit: 10)[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['meta']['page_no']).to eq(1)
      end

      it 'clamps limit below 1 up to 1' do
        get(:index, params: journey_params(ids: [admin_user.id], limit: 0)[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['meta']['limit']).to eq(1)
      end

      it 'clamps limit above MAX_LIMIT down to 30' do
        get(:index, params: journey_params(ids: [admin_user.id], limit: 100)[:params])
        assert_response(200)
        expect(JSON.parse(response.body)['meta']['limit']).to eq(30)
      end

      it 'includes pagination meta fields from WillPaginate' do
        get(:index, params: journey_params(ids: [admin_user.id], page_no: 1, limit: 10)[:params])
        assert_response(200)
        meta = JSON.parse(response.body)['meta']
        expect(meta).to include('total_items', 'total_pages', 'current_page')
      end
    end
  end
end
