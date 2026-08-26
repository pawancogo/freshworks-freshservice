# frozen_string_literal: true
require_relative '../../integration_spec_helper'

RSpec.describe 'Solutions Articles template_id', type: :request do
  include RolesHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  let(:workspace) { @account.workspaces.primary_workspace }
  let(:category) do
    @account.solution_categories.find_by(workspace_id: workspace.display_id) ||
      create(:solution_categories, account: @account, workspace: workspace)
  end
  let(:folder) do
    @account.folders.find_by(workspace_id: workspace.display_id) ||
      create(:solution_folders, account: @account, category: category, workspace: workspace)
  end

  let(:template) do
    create(
      :solution_article_template,
      title: "Template #{SecureRandom.hex(4)}",
      account_id: @account.id,
      created_by: user,
      modified_by: user
    )
  end
  let(:other_template) do
    create(
      :solution_article_template,
      title: "Other Template #{SecureRandom.hex(4)}",
      account_id: @account.id,
      created_by: user,
      modified_by: user
    )
  end
  let(:deleted_template) do
    create(
      :solution_article_template,
      account_id: @account.id,
      created_by: user,
      modified_by: user
    ).tap(&:soft_delete)
  end
  let(:non_existent_template_id) { deleted_template.id + 10_000 }

  let(:cloud_application) { create(:application) }
  let(:cloud_file) do
    create(
      :cloud_file,
      account: @account,
      application: cloud_application,
      droppable: user,
      filename: 'file.txt'
    )
  end

  let(:base_article_params) do
    {
      title: 'Template Validation Article',
      description: 'Template validation check',
      status: 2,
      article_type: 2,
      user_id: user.id,
      folder_id: folder.id
    }
  end

  before do
    Account.reset_current
    User.reset_current
    @account = Account.current || Account.itsm.first
    @account.make_current if @account && Account.current != @account
    role = create_role(
      name: "article_template_role_#{SecureRandom.hex(4)}",
      privilege_list: %w[view_solutions publish_solution manage_solutions publish_article_template delete_article_template]
    )
    user.user_roles.create(
      role_id: role.id,
      workspace_id: workspace.display_id,
      scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']
    )
    ws_privilege = user.workspace_privileges.find_or_create_by(workspace_id: workspace.display_id)
    ws_privilege.populate_privileges_and_scopes
    ws_privilege.save!
    user.make_current
    headers['Authorization'] = generate_authorization_header(user)
  end

  describe 'POST /api/v2/solutions/articles' do
    it 'creates an article with a valid template_id TC-61813623' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['article']['id']).to be_present
    end

    it 'creates an article without template_id TC-61813624' do
      post '/api/v2/solutions/articles',
           params: base_article_params.to_json,
           headers: headers

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['article']['id']).to be_present
    end

    it 'increments usage_count when article created with template_id TC-61813625' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers

      expect(response).to have_http_status(:created)
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(1)
    end

    it 'rejects non-existent template_id on create TC-61813626' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: non_existent_template_id).to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('template_id')
    end

    it 'increments usage_count for multiple articles with same template_id TC-61813627' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id, title: 'Article One').to_json,
           headers: headers
      expect(response).to have_http_status(:created)

      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id, title: 'Article Two').to_json,
           headers: headers
      expect(response).to have_http_status(:created)

      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(2)
    end

    it 'rejects deleted template_id on create TC-61813628' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: deleted_template.id).to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('template_id')
    end

    it 'creates an article when template_id is null TC-61813629' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: nil).to_json,
           headers: headers

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['article']['id']).to be_present
    end

    it 'rejects template_id 0 on create TC-61813630' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: 0).to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('template_id')
    end

    it 'rejects negative template_id on create TC-61813631' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: -1).to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('template_id')
    end

    it 'rejects string template_id on create TC-61813632' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: 'abc').to_json,
           headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('template_id')
    end

    it 'decrements usage_count when article with template is deleted TC-61813633' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      article_id = JSON.parse(response.body).dig('article', 'id')
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(1)
      delete "/api/v2/solutions/articles/#{article_id}", headers: headers
      expect(response).to have_http_status(:no_content)
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(0)
    end

    it 'prevents manual usage_count updates via template update API TC-61813634' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      expect(response).to have_http_status(:created)
      put "/api/v2/solutions/article-templates/#{template.id}",
          params: { article_template: { title: 'Updated Title', usage_count: 99 } }.to_json,
          headers: headers
      response_body = JSON.parse(response.body)['errors'][0]
      expect(response_body['field']).to eq('usage_count')
      expect(response_body['code']).to eq('invalid_field')
    end

    it 'reflects usage_count in index listing after article creation TC-61813635' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      expect(response).to have_http_status(:created)
      get '/api/v2/solutions/article-templates', headers: headers
      index_json = JSON.parse(response.body)
      template_row = index_json['article_templates'].find { |row| row['id'] == template.id }
      expect(template_row['usage_count']).to eq(1)
    end

    it 'maintains usage_count with multiple creates for same template TC-61813636' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id, title: 'Concurrent A').to_json,
           headers: headers
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id, title: 'Concurrent B').to_json,
           headers: headers
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(2)
    end

    it 'returns expected response fields when created with template_id TC-61813637' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      article = json['article']
      expect(article['id']).to be_present
      expect(article['title']).to eq(base_article_params[:title])
    end

    it 'creates an article with template_id and cloud attachments TC-61813638' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id, cloud_attachments: [{ id: cloud_file.id }]).to_json,
           headers: headers
      expect(response).to have_http_status(:created)
    end
  end

  describe 'PUT /api/v2/solutions/article-templates/:id' do
    it 'rejects invalid title on update TC-61813642' do
      put "/api/v2/solutions/article-templates/#{template.id}",
          params: { title: '' }.to_json,
          headers: headers
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to include('title')
    end
  end

  describe 'PUT /api/v2/solutions/articles/:id' do
    it 'keeps template_id unchanged when update omits template_id TC-61813639' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      article_id = JSON.parse(response.body).dig('article', 'id')
      patch "/api/v2/solutions/articles/#{article_id}",
            params: { title: 'Updated Title' }.to_json,
            headers: headers
      expect(response).to have_http_status(:ok)
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(1)
    end

    it 'updates template_id to a different valid template TC-61813640' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      article_id = JSON.parse(response.body).dig('article', 'id')
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(1)
      get "/api/v2/solutions/article-templates/#{other_template.id}", headers: headers
      other_usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(other_usage_count).to eq(0)
      patch "/api/v2/solutions/articles/#{article_id}",
            params: { template_id: other_template.id }.to_json,
            headers: headers
      expect(response).to have_http_status(:ok)
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(0)
      get "/api/v2/solutions/article-templates/#{other_template.id}", headers: headers
      other_usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(other_usage_count).to eq(1)
    end

    it 'removes template_id from an existing article TC-61813641' do
      post '/api/v2/solutions/articles',
           params: base_article_params.merge(template_id: template.id).to_json,
           headers: headers
      article_id = JSON.parse(response.body).dig('article', 'id')
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(1)
      patch "/api/v2/solutions/articles/#{article_id}",
            params: { template_id: nil }.to_json,
            headers: headers
      expect(response).to have_http_status(:ok)
      get "/api/v2/solutions/article-templates/#{template.id}", headers: headers
      usage_count = JSON.parse(response.body).dig('article_template', 'usage_count')
      expect(usage_count).to eq(0)
    end
  end
end
