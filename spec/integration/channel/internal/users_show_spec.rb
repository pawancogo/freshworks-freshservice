# frozen_string_literal: true

RSpec.describe 'Channel Internal Users Show', type: :request do
  include Integration::ChannelApiHelper

  let(:headers) { {} }
  let(:user) { User.find_by(email: 'sample@freshservice.com') }

  before do
    headers['Authorization'] = auth_token
    make_account_current do
      enable_feature(:journeys)
    end
  end

  after do
    make_account_current do
      disable_feature(:journeys)
    end
  end

  describe 'GET /api/channel/internal/users/:id' do
    it 'returns user details without optional includes', testID: '-' do
      get "/api/channel/internal/users/#{user.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json).to have_key('user')
      expect(json['user']['id']).to eq(user.id)
      expect(json['user']['name']).to eq(user.name)
      expect(json['user']).not_to have_key('jny_admin_privileges')
      expect(json['user']).not_to have_key('workspace_privileges')
    end

    it 'includes jny_admin_privileges when requested', testID: '-' do
      get "/api/channel/internal/users/#{user.id}",
          params: { include: 'jny_admin_privileges' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json).to have_key('user')
      expect(json['user']['id']).to eq(user.id)
      expect(json['user']).to have_key('jny_admin_privileges')
      expect(json['user']['jny_admin_privileges']).to be_a(String)
    end

    it 'includes workspace_privileges when requested', testID: '-' do
      get "/api/channel/internal/users/#{user.id}",
          params: { include: 'workspace_privileges' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json).to have_key('user')
      expect(json['user']).to have_key('workspace_privileges')
      expect(json['user']).not_to have_key('jny_admin_privileges')
    end

    it 'includes both jny_admin_privileges and workspace_privileges when both requested', testID: '-' do
      get "/api/channel/internal/users/#{user.id}",
          params: { include: 'jny_admin_privileges,workspace_privileges' },
          headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json).to have_key('user')
      expect(json['user']).to have_key('jny_admin_privileges')
      expect(json['user']).to have_key('workspace_privileges')
    end

    it 'returns 403 when not authenticated', testID: '-' do
      get "/api/channel/internal/users/#{user.id}", headers: {}

      expect(response).to have_http_status(:forbidden)
    end
  end
end
