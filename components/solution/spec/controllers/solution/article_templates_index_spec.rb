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

  describe 'GET #index' do
    before do
      @account.make_current
      @agent.make_current
      headers['Authorization'] = generate_authorization_header(@agent)
    end

    it 'allows listing with view_solutions privilege TC-61813548' do
      create_article_template_record(title: 'Index Template')
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)
      expect(result['article_templates'].any? { |template| template['title'] == 'Index Template' }).to be(true)
    end

    it 'allows listing with view_solutions privilege via private endpoint' do
      create_article_template_record(title: 'Index Template')
      get '/api/_/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)
      expect(result['article_templates'].any? { |template| template['title'] == 'Index Template' }).to be(true)
    end

    it 'denies listing without view_solutions privilege TC-61813549' do
      agent = create_role_with_privileges(%w[publish_article_template])
      agent.make_current
      headers['Authorization'] = generate_authorization_header(agent)
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'denies listing with only manage_solutions privilege TC-61813569' do
      agent = create_role_with_privileges(%w[manage_solutions])
      agent.make_current
      headers['Authorization'] = generate_authorization_header(agent)
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'denies listing without authentication TC-61813550' do
      headers['Authorization'] = nil
      User.reset_current
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:forbidden)
    end

    it 'sorts by title ascending TC-61813551' do
      create_article_template_record(title: 'Alpha')
      create_article_template_record(title: 'Beta')
      get '/api/v2/solutions/article-templates?sort_by=title&dir=asc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      titles = JSON.parse(response.body).fetch('article_templates').map { |item| item['title'] }
      expect(titles).to eq(titles.sort)
    end

    it 'sorts by title descending TC-61813552' do
      create_article_template_record(title: 'Alpha')
      create_article_template_record(title: 'Beta')
      get '/api/v2/solutions/article-templates?sort_by=title&dir=desc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      titles = JSON.parse(response.body).fetch('article_templates').map { |item| item['title'] }
      expect(titles).to eq(titles.sort.reverse)
    end

    it 'sorts by created_by ascending TC-61813553' do
      alice = create_role_with_privileges([:publish_article_template], name: 'Alice')
      bob = create_role_with_privileges([:publish_article_template], name: 'Bob')
      create_article_template_record(title: 'By Alice', created_by: alice, modified_by: alice)
      create_article_template_record(title: 'By Bob', created_by: bob, modified_by: bob)
      get '/api/v2/solutions/article-templates?sort_by=created_by&dir=asc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      created_by_list = JSON.parse(response.body).fetch('article_templates').map { |item| item['created_by'] }
      expect(created_by_list.first).to eq(alice.id)
    end

    it 'sorts by created_by descending TC-61813554' do
      alice = create_role_with_privileges([:publish_article_template], name: 'Alice')
      bob = create_role_with_privileges([:publish_article_template], name: 'Bob')
      create_article_template_record(title: 'By Alice', created_by: alice, modified_by: alice)
      create_article_template_record(title: 'By Bob', created_by: bob, modified_by: bob)
      get '/api/v2/solutions/article-templates?sort_by=created_by&dir=asc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      created_by_list = JSON.parse(response.body).fetch('article_templates').map { |item| item['created_by'] }
      expect(created_by_list.last).to eq(bob.id)
    end

    it 'sorts by updated_at TC-61813555' do
      older = create_article_template_record(title: 'Old Updated')
      newer = create_article_template_record(title: 'New Updated')
      older.update_column(:updated_at, 2.days.ago)
      newer.update_column(:updated_at, 1.hour.ago)
      get '/api/v2/solutions/article-templates?sort_by=updated_at&dir=desc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      titles = JSON.parse(response.body).fetch('article_templates').map { |item| item['title'] }
      expect(titles.first).to eq('New Updated')
    end

    it 'sorts by usage_count TC-61813556' do
      category = FactoryBot.create(:solution_categories, account_id: @account.id)
      folder = FactoryBot.create(:solution_folders, account_id: @account.id, category: category)
      low = create_article_template_record(title: 'Low Usage')
      high = create_article_template_record(title: 'High Usage')
      2.times do
        FactoryBot.create(
          :solution_articles,
          account_id: @account.id,
          folder_id: folder.id,
          template_id: high.id,
          user_id: @agent.id
        )
      end
      FactoryBot.create(
        :solution_articles,
        account_id: @account.id,
        folder_id: folder.id,
        template_id: low.id,
        user_id: @agent.id
      )
      get '/api/v2/solutions/article-templates?sort_by=usage_count&dir=desc', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      titles = JSON.parse(response.body).fetch('article_templates').map { |item| item['title'] }
      expect(titles.first).to eq('High Usage')
    end

    it 'defaults per_page to 30 TC-61813557' do
      31.times { |i| create_article_template_record(title: "Default Page #{i}") }
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      meta = JSON.parse(response.body)['meta']
      expect(meta['per_page']).to eq(30)
    end

    it 'returns correct second page results TC-61813558' do
      Solution::ArticleTemplate.delete_all
      create_article_template_record(title: 'Page Template 1')
      create_article_template_record(title: 'Page Template 2')
      create_article_template_record(title: 'Page Template 3')
      get '/api/v2/solutions/article-templates?per_page=2&page=2', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.length).to eq(1)
    end

    it 'returns empty list when no templates exist TC-61813559' do
      Solution::ArticleTemplate.delete_all
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result).to be_empty
    end

    it 'returns error for invalid sort_by TC-61813560' do
      get '/api/v2/solutions/article-templates?sort_by=invalid', params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body)['errors'][0]['code']).to eq('invalid_value')
      expect(JSON.parse(response.body)['errors'][0]['message']).to eq("It should be one of these values: 'title,updated_at,usage_count,created_by'")
    end

    it 'returns error for invalid dir TC-61813561' do
      get '/api/v2/solutions/article-templates?dir=invalid', params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'allows sort_by without dir TC-61813562' do
      create_article_template_record(title: 'Alpha')
      create_article_template_record(title: 'Beta')
      get '/api/v2/solutions/article-templates?sort_by=title', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'excludes deleted templates from index TC-61813564' do
      template = create_article_template_record(title: 'Deleted Index Template')
      template.soft_delete
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result.any? { |item| item['title'] == 'Deleted Index Template' }).to be(false)
    end

    it 'returns empty results for page beyond total pages TC-61813565' do
      Solution::ArticleTemplate.delete_all
      create_article_template_record(title: 'Single Template')
      get '/api/v2/solutions/article-templates?per_page=1&page=2', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      result = JSON.parse(response.body)['article_templates']
      expect(result).to be_empty
    end

    it 'returns error for page=0 TC-61813566' do
      get '/api/v2/solutions/article-templates?page=0', params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for negative page TC-61813567' do
      get '/api/v2/solutions/article-templates?page=-1', params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns correct total_entries meta TC-61813568' do
      Solution::ArticleTemplate.delete_all
      create_article_template_record(title: 'Meta Template 1')
      create_article_template_record(title: 'Meta Template 2')
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      meta = JSON.parse(response.body)['meta']
      expect(meta['total_entries']).to eq(2)
    end

    it 'returns response for extra query params TC-61813570' do
      get '/api/v2/solutions/article-templates?unexpected=1', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
    end

    it 'returns error for non-numeric page TC-61813571' do
      get '/api/v2/solutions/article-templates?page=abcd', params: request_params, headers: headers
      expect(response).to have_http_status(:bad_request)
    end

    it 'includes correct content type header TC-61813572' do
      get '/api/v2/solutions/article-templates', params: request_params, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
    end
  end

  describe 'validator' do
    it 'returns nil for unknown action TC-61813574' do
      controller = Solution::ArticleTemplatesController.new
      allow(controller).to receive(:action).and_return(:unknown)
      allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
      expect(controller.send(:validator)).to be_nil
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
