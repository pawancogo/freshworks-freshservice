# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Solution::ArticlesV2Controller, type: :controller, v2_controller: true do
  routes { Solution::Engine.routes }
  include RolesHelper
  include WorkspacesHelper
  include SolutionsHelper

  setup :activate_authlogic

  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current

    @new_workspace = create_workspace
    @primary_ws = @account.workspaces.primary_workspace
    add_agent_to_workspace(@agent, {privilege_list: [:view_solutions]})
    add_agent_to_workspace(@agent, {privilege_list: [:view_solutions], workspace_display_id: @new_workspace.display_id})
  end

  let(:get_folder) do
    category = Solution::Category.last
    folder = Solution::Folder.new
    folder.name = SecureRandom.hex
    folder.description = 'test description'
    folder.visibility = 3
    folder.category = category
    folder.account = @account
    folder.approval_settings = {
      approver_ids: [@agent.id],
      approval_type: 1
    }
    folder.save
    folder
  end

  let(:get_permanent_article) do
    permanent = Solution::Article.new
    permanent.art_type = 2
    permanent.title = 'Permanent article'
    permanent.description = '<b> Test </b>'
    permanent.user = @agent
    permanent.folder = get_folder
    permanent.account = @account
    permanent.save
    permanent
  end

  describe 'check load privilege' do

    it 'should call check load privilege if bulk_update_folder_id is called' do
      allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)

      allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(true)
      article = get_permanent_article
      article.folder_id = @account.folders.first.id
      @account.agents.last.user.make_current
      article.save!
      folder_id = @account.folders.last.id
      put :bulk_update_folder_id, format: 'json', params: {ids: [article.id], folder_id: folder_id}
      expect(response).to be_successful
    end

  end

  describe 'bulk operation' do
    context 'when user has only view solution privilege in specifc workspace ' do
      it 'not able to perform bulk operations on articles' do
        allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
        allow_any_instance_of(Solution::ArticlesV2Controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(Solution::ArticlesV2Controller).to receive(:scoper_with_managing_groups).and_return(Solution::Article.none)
        allow_any_instance_of(Solution::ArticlesFilterValidation).to receive(:valid?).and_return(true)
        params = { ids: ([Faker::Number.number(digits: 8)]), status: 1, version: 'v2', format: :json }
        put(:bulk_update_status, params: params)
        expect(response).to have_http_status(206)
        response_data = parse_response(response.body).deep_symbolize_keys
        expect(response_data[:success_count]).to eq(0)
        expect(response_data[:unprivileged_count]).to eq(1)
      end
    end

    context 'when user has only view solution privliege in specifc group of workspace' do
      it 'not able to perform bulk operations on articles' do
        allow_any_instance_of(Agent).to receive(:all_solutions_permission).and_return(false)
        allow_any_instance_of(Agent).to receive(:all_solutions_in_atleast_one_workspace).and_return(false)
        allow_any_instance_of(Agent).to receive(:group_solutions_permission).and_return(true)
        allow_any_instance_of(Solution::ArticlesV2Controller).to receive(:allowed_to_access?).and_return(true)
        allow_any_instance_of(Solution::ArticlesFilterValidation).to receive(:valid?).and_return(true)
        params = { ids: ([Faker::Number.number(digits: 8)]), status: 1, version: 'v2', format: :json }
        put(:bulk_update_status, params: params)
        expect(response).to have_http_status(206)
        response_data = parse_response(response.body).deep_symbolize_keys
        expect(response_data[:success_count]).to eq(0)
        expect(response_data[:unprivileged_count]).to eq(1)
      end
    end
  end

  describe '#create' do
    it 'creates a freddy article' do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      folder_id = @account.folders.last.id
      params = { source: 'generative_ai', title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: folder_id }
      post :create, params: construct_params(params)[:params]
      expect(response).to be_successful
      expect(parse_response(@response.body)['article']['source']).to(eq('generative_ai'))
    end

    it 'should throw validation failed error when source is not agent_portal, generative_ai, problem' do
      title = Faker::Name.name
      paragraph = Faker::Lorem.paragraph
      folder_id = @account.folders.last.id
      params = { source: 'generative_Ai', title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: folder_id }
      post :create, params: construct_params(params)[:params]
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern('source', 'Invalid Source',  code: :invalid_value)])
    end
  end

  context 'when any special characters are given in the article title or description' do
    it 'responds with same special characters' do
      title = 'hello    ..>'
      paragraph = Faker::Lorem.paragraph
      folder_id = @account.folders.last.id
      params = { source: 'generative_ai', title: title, description: paragraph, status: 2, article_type: 2, user_id: @agent.id, folder_id: folder_id }
      post :create, params: construct_params(params)[:params]
      expect(response).to be_successful
      expect(parse_response(@response.body)['article']['title']).to(eq(title))
    end
  end
end
