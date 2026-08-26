# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'Public API Article Templates', type: :request do
  include RolesHelper
  include UsersHelper
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end
  let(:account) { @account }
  let(:agent) { @agent }

  before(:each) do
    @account.make_current
    @agent = create_role_with_privileges(%w[view_solutions publish_article_template delete_article_template], name: 'Agent')
    @agent.reload.make_current
    headers['Authorization'] = generate_authorization_header(@agent)
  end

  describe 'GET #show' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows retrieval with view_solutions privilege TC-61813443' do
      template = create_article_template_record(title: 'Show Allowed')
      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows retrieval with view_solutions privilege via private endpoint' do
      template = create_article_template_record(title: 'Show Allowed')
      get "/api/_/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'denies retrieval without view_solutions privilege TC-61813444' do
      agent = create_role_with_privileges([])
      headers['Authorization'] = generate_authorization_header(agent)
      agent.make_current
      template = create_article_template_record(title: 'Show Denied')
      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error for non-existent id TC-61813445' do
      get '/api/v2/solutions/article-templates/999999', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'denies retrieval without authentication TC-61813446' do
      headers['Authorization'] = nil
      User.reset_current

      template = create_article_template_record(title: 'Show Auth')
      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error for deleted template TC-61813447' do
      template = create_article_template_record(title: 'Deleted Show')
      template.soft_delete

      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error for invalid id format TC-61813448' do
      get '/api/v2/solutions/article-templates/abc', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error for negative id TC-61813449' do
      get '/api/v2/solutions/article-templates/-1', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error for very large id TC-61813450' do
      get '/api/v2/solutions/article-templates/999999999999', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'allows retrieval for template created by another user TC-61813451' do
      other_agent = create_role_with_privileges([:view_solutions, :publish_article_template], name: 'Other Agent')
      template = create_article_template_record(title: 'Other User Template', created_by: other_agent, modified_by: other_agent)

      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects retrieval via POST TC-61813452' do
      template = create_article_template_record(title: 'Wrong Method Show')

      post "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'handles special characters in URL path TC-61813453' do
      get '/api/v2/solutions/article-templates/%24%25', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'includes correct content type header TC-61813454' do
      template = create_article_template_record(title: 'Show Content Type')
      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
    end

    it 'returns correct usage_count TC-61813455' do
      category = FactoryBot.create(:solution_categories, account_id: @account.id)
      folder = FactoryBot.create(:solution_folders, account_id: @account.id, category: category)
      template = create_article_template_record(title: 'Usage Count Show')
      2.times do
        FactoryBot.create(
          :solution_articles,
          account_id: @account.id,
          folder_id: folder.id,
          template_id: template.id,
          user_id: @agent.id
        )
      end
      get "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_template']
      expect(result['usage_count']).to eq(2)
    end
  end

  private

  def create_role_with_privileges(privileges, name: nil)
    role = create_role(
      name: "role_with_privileges_#{SecureRandom.hex(8)}",
      privilege_list: privileges
    )
    role_attrs = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
    add_agent(@account, user_roles_attributes: role_attrs, name: name)
  end

  def create_article_template_record(attrs = {})
    default_attrs = {
      title: "Test Template #{Faker::Name.name}",
      description: Faker::Lorem.sentence(word_count: 5),
      content: '<p>Sample HTML content</p>',
      account_id: @account.id,
      created_by: @agent,
      modified_by: @agent
    }
    Solution::ArticleTemplate.create!(default_attrs.merge(attrs))
  end
end
