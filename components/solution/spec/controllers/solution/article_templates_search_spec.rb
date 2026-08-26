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

  describe 'GET #search' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'searches when user has view_solutions privilege TC-61813604' do
      create_article_template_record(title: 'FAQ Template')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=faq', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'].downcase.include?('faq') }).to be(true)
    end

    it 'searches when user has view_solutions privilege via private endpoint' do
      create_article_template_record(title: 'FAQ Template')
      @agent.make_current
      get '/api/_/solutions/article-templates/search?term=faq', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'].downcase.include?('faq') }).to be(true)
    end

    it 'denies search without view_solutions privilege TC-61813605' do
      agent = create_role_with_privileges(%w[publish_article_template])
      agent.make_current
      headers['Authorization'] = generate_authorization_header(agent)
      get '/api/v2/solutions/article-templates/search?term=Template', params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns empty array when no templates match TC-61813606' do
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=NoMatchHere', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result).to be_empty
    end

    it 'does not allow search without authentication TC-61813607' do
      headers['Authorization'] = nil
      User.reset_current
      get '/api/v2/solutions/article-templates/search?term=Template', params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns templates when term parameter is not provided TC-61813608' do
      create_article_template_record(title: 'No Term Template')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result).to be_an(Array)
      expect(result.any? { |template| template['title'] == 'No Term Template' }).to be(true)
    end

    it 'returns templates when term parameter is empty TC-61813609' do
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'returns templates when search term by title TC-61813610' do
      create_article_template_record(title: 'Title Search Template')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Title%20Search', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'Title Search Template' }).to be(true)
    end

    it 'matches search term by content TC-61813611' do
      create_article_template_record(title: 'Content Template', content: '<p>FindThisContent</p>')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=FindThisContent', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'Content Template' }).to be(true)
    end

    it 'matches search term by description TC-61813612' do
      create_article_template_record(title: 'Desc Template', description: 'Search By Description')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Description', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'Desc Template' }).to be(true)
    end

    it 'excludes deleted templates from search results TC-61813613' do
      template = create_article_template_record(title: 'Deleted Template')
      template.soft_delete
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Deleted', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |item| item['title'] == 'Deleted Template' }).to be(false)
    end

    it 'supports partial term matches TC-61813614' do
      create_article_template_record(title: 'Partial Match Template')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Partial', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'Partial Match Template' }).to be(true)
    end

    it 'supports pagination in search results TC-61813615' do
      create_article_template_record(title: 'Paginate Template 1')
      create_article_template_record(title: 'Paginate Template 2')
      create_article_template_record(title: 'Paginate Template 3')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Paginate&per_page=2&page=2', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)
      expect(result['article_templates'].length).to eq(1)
      expect(result['meta']['current_page']).to eq(2)
    end

    it 'matches search case-insensitively TC-61813616' do
      create_article_template_record(title: 'FAQ Template')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=faq', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'].downcase.include?('faq') }).to be(true)
    end

    it 'handles special characters in search term TC-61813617' do
      create_article_template_record(title: 'C++ & Ruby')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=C%2B%2B%20%26%20Ruby', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'C++ & Ruby' }).to be(true)
    end

    it 'handles very long search terms TC-61813618' do
      @agent.make_current
      long_term = 'a' * 500
      get "/api/v2/solutions/article-templates/search?term=#{long_term}", params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result).to be_an(Array)
    end

    it 'returns templates when search term contains only whitespace TC-61813619' do
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=%20%20%20', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'processes URL-encoded search terms TC-61813620' do
      create_article_template_record(title: 'Hello World')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=Hello%20World', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |template| template['title'] == 'Hello World' }).to be(true)
    end

    it 'searches article templates using a single character term TC-61813621' do
      create_article_template_record(title: 'ABCD')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=A', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)
      expect(result['article_templates'].any? { |template| template['title'].include?('A') }).to be(true)
    end

    it 'searches article templates using a numeric term TC-61813622' do
      create_article_template_record(title: '1234')
      @agent.make_current
      get '/api/v2/solutions/article-templates/search?term=1234', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)
      expect(result['article_templates'].any? { |template| template['title'] == '1234' }).to be(true)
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
