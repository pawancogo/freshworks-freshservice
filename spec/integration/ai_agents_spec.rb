# frozen_string_literal: true

# Request specs for AI Agents API (ai-agents routes and AiAgentController).
#
# Validates the parameterized route :resource_scope/:resource_name, params
# passed to A3RequestHandler, and forwarding to solutions/categories and
# service/categories.

RSpec.describe 'API AI Agents', type: :request do
  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(user)) }

  describe 'GET /api/_/ai-agents/solutions/categories' do
    it 'returns categories index for solutions scope', testID: '-' do
      get '/api/_/ai-agents/solutions/categories', headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      json = JSON.parse(response.body)
      expect(json).to have_key('categories')
      expect(json['categories']).to be_an(Array)
    end
  end

  describe 'GET /api/_/ai-agents/service/categories' do
    before do
      make_account_current do
        enable_feature(:service_catalog)
      end
    end

    after do
      make_account_current do
        disable_feature(:service_catalog)
      end
    end

    it 'returns service categories index for service scope', testID: '-' do
      get '/api/_/ai-agents/service/categories', headers: auth_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
      json = JSON.parse(response.body)
      expect(json).to have_key('service_categories')
      expect(json['service_categories']).to be_an(Array)
    end
  end

  describe 'invalid resource_scope' do
    it 'returns 404 when resource_scope does not match constraint', testID: '-' do
      get '/api/_/ai-agents/unknown/categories', headers: auth_headers

      expect(response).to have_http_status(:not_found)
    end
  end
end
