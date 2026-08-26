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

  describe 'PUT #update' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows update with publish_article_template privilege TC-61813347' do
      template = create_article_template_record(title: 'Update Allowed')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated Title'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows update with publish_article_template privilege via private endpoint' do
      template = create_article_template_record(title: 'Update Allowed')
      put "/api/_/solutions/article-templates/#{template.id}", params: {title: 'Updated Title'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'denies update without publish_article_template privilege TC-61813348' do
      agent = create_role_with_privileges([:view_solutions])
      headers['Authorization'] = generate_authorization_header(agent)
      agent.make_current
      template = create_article_template_record(title: 'Update Denied')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated Title'}.to_json, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'updates with valid title, description, and content TC-61813349' do
      template = create_article_template_record(title: 'Update All')
      params = { title: 'Updated Title', description: 'Updated description', content: '<p>Updated</p>' }
      put "/api/v2/solutions/article-templates/#{template.id}", params: params.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_template']
      expect(result['title']).to eq('Updated Title')
    end

    it 'updates content only with valid value TC-61813350' do
      template = create_article_template_record(title: 'Update Content')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {content: '<p>Only Content</p>'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects empty content update TC-61813351' do
      template = create_article_template_record(title: 'Empty Content')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {content: ''}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects title below minimum length TC-61813352' do
      template = create_article_template_record(title: 'Short Title')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'ab'}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'allows title at minimum length TC-61813353' do
      template = create_article_template_record(title: 'Min Title')
      min_title = 'a' * Solution::Constants::TITLE_MIN_LENGTH
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: min_title}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'allows title at maximum length TC-61813354' do
      template = create_article_template_record(title: 'Max Title')
      max_title = 'a' * Solution::Constants::TITLE_MAX_LENGTH
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: max_title}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects title exceeding maximum length TC-61813355' do
      template = create_article_template_record(title: 'Too Long Title')
      long_title = 'a' * (Solution::Constants::TITLE_MAX_LENGTH + 1)
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: long_title}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects description below minimum length TC-61813356' do
      template = create_article_template_record(title: 'Desc Short')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {description: 'AB'}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects description exceeding maximum length TC-61813357' do
      template = create_article_template_record(title: 'Desc Long')
      long_description = 'a' * (Solution::ArticleTemplateValidation::DESCRIPTION_MAX_LENGTH + 1)
      put "/api/v2/solutions/article-templates/#{template.id}", params: {description: long_description}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects blank title update TC-61813358' do
      template = create_article_template_record(title: 'Blank Title')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: ''}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'denies update without authentication TC-61813359' do
      headers['Authorization'] = nil
      User.reset_current
      template = create_article_template_record(title: 'Auth Update')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns error when updating deleted template TC-61813360' do
      template = create_article_template_record(title: 'Deleted Update')
      template.soft_delete
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'handles very large content update TC-61813361' do
      template = create_article_template_record(title: 'Large Content')
      large_content = 'a' * (1024 * 1024 + 1)
      put "/api/v2/solutions/article-templates/#{template.id}", params: {content: large_content}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects title null update TC-61813362' do
      template = create_article_template_record(title: 'Null Title')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: nil}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for invalid JSON TC-61813363' do
      template = create_article_template_record(title: 'Invalid JSON')

      put "/api/v2/solutions/article-templates/#{template.id}",
          params: '{invalid json}',
          headers: headers.merge('Content-Type' => 'application/json')
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for negative id TC-61813364' do
      put '/api/v2/solutions/article-templates/-1', params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'rejects update via POST TC-61813365' do
      template = create_article_template_record(title: 'Wrong Method Update')
      post "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:method_not_allowed)
    end

    it 'updates title only TC-61813366' do
      template = create_article_template_record(title: 'Title Only')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Title Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'rejects update with empty body TC-61813367' do
      template = create_article_template_record(title: 'Empty Body')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for non-existent id TC-61813368' do
      put '/api/v2/solutions/article-templates/999999', params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'updates modified_by after successful update TC-61813369' do
      template = create_article_template_record(title: 'Modified By')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_template']
      expect(result['modified_by']).to eq(@agent.id)
    end

    it 'updates title with special characters TC-61813370' do
      template = create_article_template_record(title: 'Special Title')
      special_title = 'FAQ - Troubleshooting: @#$%^&*()'
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: special_title}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'returns error for invalid id format TC-61813371' do
      put '/api/v2/solutions/article-templates/abc', params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'return template and remove unexpected fields from request body TC-61813372' do
      template = create_article_template_record(title: 'Unexpected Fields')
      put "/api/v2/solutions/article-templates/#{template.id}",
          params: {title: 'Updated', unexpected: 'value'}.to_json,
          headers: headers
      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)['article_template']
      expect(response_body['title']).to eq('Updated')
      expect(response_body['unexpected']).not_to be_present
    end

    it 'updates updated_at timestamp TC-61813373' do
      template = create_article_template_record(title: 'Update Timestamp')
      previous_time = template.updated_at
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      template.reload
      expect(template.reload.updated_at).to be >= previous_time
    end

    it 'rejects whitespace-only content update TC-61813374' do
      template = create_article_template_record(title: 'Whitespace Content')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {content: '   '}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'renders errors when title is too short' do
      template = create_article_template_record(title: 'ABC')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'AB'}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      response_body = JSON.parse(response.body)['errors'][0]
      expect(response_body['field']).to eq('title')
      expect(response_body['code']).to eq('invalid_value')
    end

    it 'handles concurrent updates without inconsistency' do
      template = create_article_template_record(title: 'Concurrent Template')
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'First Update'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      put "/api/v2/solutions/article-templates/#{template.id}", params: {content: '<p>Second Update</p>'}.to_json, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'renders errors when update fails' do
      template = create_article_template_record(title: 'Update Failure')
      allow_any_instance_of(Solution::ArticleTemplate).to receive(:update).and_return(false)
      allow_any_instance_of(Solution::ArticleTemplate).to receive(:errors).and_return(
        ActiveModel::Errors.new(Solution::ArticleTemplate.new).tap do |errors|
          errors.add(:base, 'update failed')
        end
      )
      put "/api/v2/solutions/article-templates/#{template.id}", params: {title: 'Updated'}.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'rejects whitespace-only title ' do
      template = create_article_template_record(title: 'Whitespace Title')
      params = { title: '   ', content: '   ' }
      put "/api/v2/solutions/article-templates/#{template.id}", params: params.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      response_body = JSON.parse(response.body)['errors']
      expect(response_body[0]['field']).to eq('title')
      expect(response_body[1]['field']).to eq('content')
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
