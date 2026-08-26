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

  describe 'POST #create' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows create with publish_article_template privilege TC-61813104' do
      @agent.make_current
      params = { title: 'New Template', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['article_template']['title']).to eq('New Template')
    end

    it 'allows create with publish_article_template privilege via private endpoint' do
      @agent.make_current
      params = { title: 'New Template', content: '<p>Content</p>' }
      post '/api/_/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['article_template']['title']).to eq('New Template')
    end

    it 'denies create without publish_article_template privilege TC-61813105' do
      agent = create_role_with_privileges(%w[view_solutions])
      agent.reload.make_current
      headers['Authorization'] = generate_authorization_header(agent)
      params = { article_template: { title: 'New Template', content: '<p>Content</p>' } }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'creates with only mandatory fields TC-61813106' do
      params = { title: 'Minimal Template', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['article_template']['title']).to eq('Minimal Template')
    end

    it 'denies create without authentication TC-61813107' do
      headers['Authorization'] = nil
      User.reset_current
      params = { title: 'New Template', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'creates with all valid fields TC-61813108' do
      params = {
        title: 'FAQ Template',
        description: '<p>Standard FAQ</p>',
        content: '<p>Content</p>'
      }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['article_template']['description']).to eq('<p>Standard FAQ</p>')
    end

    it 'rejects create without title TC-61813109' do
      params = { content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects create without content TC-61813110' do
      params = { title: 'No Content' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects title exceeding max length TC-61813111' do
      params = { title: 'a' * (Solution::Constants::TITLE_MAX_LENGTH + 1), content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects description exceeding max length TC-61813112' do
      params = { title: 'Long Description', description: 'a' * (Solution::ArticleTemplateValidation::DESCRIPTION_MAX_LENGTH + 1), content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects empty title TC-61813113' do
      params = { title: '', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects empty content TC-61813114' do
      params = { title: 'Empty Content', content: '' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'handles very large content TC-61813116' do
      params = { title: 'Large Content', content: 'a' * (1024 * 1024 + 1) }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects null title and content TC-61813117' do
      params = { title: nil, content: nil }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects numeric values for string fields TC-61813118' do
      params = { title: 12_345, content: 67_890 }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for invalid JSON TC-61813119' do
      post '/api/v2/solutions/article-templates', params: '{invalid json}', headers: headers.merge('Content-Type' => 'application/json')
      expect(response).to have_http_status(:bad_request)
    end

    it 'creates template with whitespace-only HTML content TC-61813120' do
      params = { title: 'Whitespace Content', content: '<p>   </p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects empty request body TC-61813121' do
      params = { }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error when save fails TC-61813135' do
      errors = ActiveModel::Errors.new(Solution::ArticleTemplate.new)
      errors.add(:base, 'Save failed')
      allow_any_instance_of(Solution::ArticleTemplate).to receive(:save).and_return(false)
      allow_any_instance_of(Solution::ArticleTemplate).to receive(:errors).and_return(errors)
      params = { title: 'Valid Template', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors']).to be_present
    end

    it 'allows title at minimum length TC-61813122' do
      min_title = 'a' * Solution::Constants::TITLE_MIN_LENGTH
      params = { title: min_title, content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects title below minimum length TC-61813123' do
      params = { title: 'ab', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'allows title at maximum length TC-61813124' do
      max_title = 'a' * Solution::Constants::TITLE_MAX_LENGTH
      params = { title: max_title, content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows description at minimum length TC-61813125' do
      params = { title: 'Desc Min', description: 'FAQ', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects description below minimum length TC-61813126' do
      params = { title: 'Desc Short', description: 'AB', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'allows description at maximum length TC-61813127' do
      max_desc = 'a' * Solution::ArticleTemplateValidation::DESCRIPTION_MAX_LENGTH
      params = { title: 'Desc Max', description: max_desc, content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows rich HTML content TC-61813128' do
      content = '<h1>Header</h1><h2>Sub</h2><ul><li>Item 1</li><li>Item 2</li></ul>' \
                '<table><tr><td>Cell</td></tr></table><p><strong>Bold</strong> <em>Italic</em></p>'
      params = { title: 'Rich HTML', content: content }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows HTML in description TC-61813129' do
      description = '<p>Steps: Fill in the mandatory fields</p>'
      params = { title: 'HTML Desc', description: description, content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects whitespace-only title TC-61813130' do
      params = { title: '   ', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'allows title with special characters TC-61813131' do
      params = { title: 'FAQ - Troubleshooting: @#$%^&*()', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'ignores unexpected fields TC-61813132' do
      params = { title: 'Unexpected', content: '<p>Content</p>', unknown_field: 'value' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'includes created_at and updated_at timestamps TC-61813133' do
      params = { title: 'Timestamps', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_template']
      expect(result['created_at']).to be_present
      expect(result['updated_at']).to be_present
    end

    it 'defaults usage_count to zero TC-61813134' do
      params = { title: 'Usage Count', content: '<p>Content</p>' }
      post '/api/v2/solutions/article-templates', params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_template']
      expect(result['usage_count']).to eq(0)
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
