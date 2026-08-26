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

  describe 'DELETE #bulk_delete' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows bulk delete with delete_article_template privilege TC-61813586' do
      template = create_article_template_record(title: 'Bulk Delete Allowed')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'allows bulk delete with delete_article_template privilege via private endpoint' do
      template = create_article_template_record(title: 'Bulk Delete Allowed')
      delete "/api/_/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'denies bulk delete without delete_article_template privilege TC-61813587' do
      agent = create_role_with_privileges([:view_solutions])
      headers['Authorization'] = generate_authorization_header(agent)
      agent.make_current
      template = create_article_template_record(title: 'Bulk Delete Denied')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'denies bulk delete without authentication TC-61813588' do
      headers['Authorization'] = nil
      User.reset_current
      template = create_article_template_record(title: 'Bulk Delete Auth')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'bulk deletes with a single valid id TC-61813589' do
      template = create_article_template_record(title: 'Single Bulk Delete')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'bulk deletes with mix of valid and non-existent ids TC-61813590' do
      template = create_article_template_record(title: 'Mixed Bulk Delete')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id},999999", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content when all ids do not exist TC-61813591' do
      delete '/api/v2/solutions/article-templates/bulk-delete?ids=999998,999999', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content when ids parameter is empty TC-61813592' do
      delete '/api/v2/solutions/article-templates/bulk-delete?ids=', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content when ids parameter is not provided TC-61813593' do
      delete '/api/v2/solutions/article-templates/bulk-delete', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'handles already deleted ids TC-61813594' do
      template = create_article_template_record(title: 'Already Deleted')
      template.soft_delete
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'excludes bulk deleted templates from index TC-61813595' do
      template = create_article_template_record(title: 'Deleted From Index')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)

      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |item| item['title'] == 'Deleted From Index' }).to be(false)
    end

    it 'handles duplicate ids TC-61813596' do
      template = create_article_template_record(title: 'Duplicate Bulk Delete')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id},#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content for non-numeric ids TC-61813597' do
      delete '/api/v2/solutions/article-templates/bulk-delete?ids=abc,123', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content for negative ids TC-61813598' do
      delete '/api/v2/solutions/article-templates/bulk-delete?ids=-1', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'allows bulk delete for templates in use TC-61813599' do
      category = FactoryBot.create(:solution_categories, account_id: @account.id)
      folder = FactoryBot.create(:solution_folders, account_id: @account.id, category: category)
      template = create_article_template_record(title: 'In Use Template')
      FactoryBot.create(
        :solution_articles,
        account_id: @account.id,
        folder_id: folder.id,
        template_id: template.id,
        user_id: @agent.id
      )
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'handles a large number of ids TC-61813600' do
      templates = Array.new(20) { |i| create_article_template_record(title: "Bulk Large #{i}") }
      ids = templates.map(&:id).join(',')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{ids}", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'returns no_content for special characters in ids TC-61813601' do
      delete '/api/v2/solutions/article-templates/bulk-delete?ids=1,%24%25', params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
    end

    it 'rejects bulk delete via POST TC-61813602' do
      template = create_article_template_record(title: 'Wrong Method')
      post "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id}", params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns no_content when mix of valid and invalid id formats TC-61813603' do
      template = create_article_template_record(title: 'Mixed Formats')
      delete "/api/v2/solutions/article-templates/bulk-delete?ids=#{template.id},abc", params: request_params, headers: headers
      expect(response).to have_http_status(:no_content)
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
