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

  describe 'DELETE #destroy' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows delete with delete_article_template privilege TC-61813573' do
      template = create_article_template_record(title: 'Delete Allowed')
      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'allows delete with delete_article_template privilege via private endpoint' do
      template = create_article_template_record(title: 'Delete Allowed')
      delete "/api/_/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'denies delete without delete_article_template privilege TC-61813574' do
      agent = create_role_with_privileges([:publish_article_template])
      headers['Authorization'] = generate_authorization_header(agent)
      agent.make_current
      template = create_article_template_record(title: 'Delete Denied')
      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error for non-existent id TC-61813575' do
      delete '/api/v2/solutions/article-templates/999999', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'denies delete without authentication TC-61813576' do
      headers['Authorization'] = nil
      User.reset_current

      template = create_article_template_record(title: 'Delete Auth')
      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error when deleting already deleted template TC-61813577' do
      template = create_article_template_record(title: 'Already Deleted')
      template.soft_delete

      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'excludes deleted template from index TC-61813578' do
      template = create_article_template_record(title: 'Deleted From Index')
      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)

      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |item| item['title'] == 'Deleted From Index' }).to be(false)
    end

    it 'excludes deleted template from search TC-61813579' do
      template = create_article_template_record(title: 'Deleted Search')
      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)

      get '/api/v2/solutions/article-templates/search?term=Deleted%20Search', params: request_params, headers: headers
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |item| item['title'] == 'Deleted Search' }).to be(false)
    end

    it 'allows deleting templates in use TC-61813580' do
      category = FactoryBot.create(:solution_categories, account_id: @account.id)
      folder = FactoryBot.create(:solution_folders, account_id: @account.id, category: category)
      template = create_article_template_record(title: 'In Use Single')
      FactoryBot.create(
        :solution_articles,
        account_id: @account.id,
        folder_id: folder.id,
        template_id: template.id,
        user_id: @agent.id
      )

      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns error for invalid id format TC-61813581' do
      delete '/api/v2/solutions/article-templates/abc', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error for negative id TC-61813582' do
      delete '/api/v2/solutions/article-templates/-1', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'deletes template created by another user based on permissions TC-61813583' do
      other_agent = create_role_with_privileges([:view_solutions, :publish_article_template, :delete_article_template], name: 'Other Agent')
      template = create_article_template_record(title: 'Other User Template', created_by: other_agent, modified_by: other_agent)

      delete "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns error for very large id TC-61813584' do
      delete '/api/v2/solutions/article-templates/999999999999', params: request_params, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'rejects delete TC-61813585' do
      template = create_article_template_record(title: 'Wrong Method Single')
      post "/api/v2/solutions/article-templates/#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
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
