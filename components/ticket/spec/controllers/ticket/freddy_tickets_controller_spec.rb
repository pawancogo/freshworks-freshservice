# frozen_string_literal: true
require_relative '../../spec_helper'
require Rails.root.join('components/solution/spec/helpers/solution/articles_test_helper_methods.rb')

RSpec.describe Ticket::FreddyTicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ControllerTestHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper
  include Solution::ArticlesTestHelperMethods

  before { setup }

  def freddy_articles_by_score_pattern(ticket, article_ids, group_ids)
    {'ticket_id' => ticket.display_id, 'lang_id' => 'en', 'articles' => article_ids.map { |article_id| { 'id' => article_id, 'score' => rand(0..0.99).round(2) } }, 'groups' => group_ids.map { |group_id| { 'id' => group_id } } }
  end

  context 'Ticket Response Suggester' do

    it 'Should return 404 when invalid ticket is passed' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      get :solution_articles, construct_params({id: Faker::Number.number(digits: 8), version: 'private'})
      expect(response.status).to eq(404)
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester feature is not enabled' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('require_feature').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      test_tkt = create_ticket({status: 5})
      articles = []
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege in multi workspace mode is not present' do
      stub_private_api
      primary_ws = create_workspaces({primary: true, display_id: Workspace.primary_workspace_display_id})
      primary_ws.make_current
      test_tkt = create_ticket({status: 5})
      test_tkt.workspace_id = primary_ws.display_id
      test_tkt.save(validate: false)
      articles = []
      5.times { articles << get_published_article_with_approvals }
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 403 in multi workspace mode if workspace id is not present' do
      stub_private_api
      test_tkt = create_ticket({status: 5})
      test_tkt.update_column(:workspace_id, nil)
      articles = []
      5.times { articles << get_published_article_with_approvals }
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 403 when ticket id is not present' do
      stub_private_api
      test_tkt = create_ticket({status: 5})
      test_tkt.update_column(:workspace_id, nil)
      articles = []
      5.times { articles << get_published_article_with_approvals }
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))
      get :solution_articles, construct_params({id: Faker::Number.number(digits: 8), version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return list of suggested articles when the user has access to the articles' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      articles = []
      10.times { articles << get_published_article_with_approvals }
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['articles'].size).to be(Solution::Freddy::ArticlesHandler::NO_OF_ARTICLES)
      expect(parsed_response['meta']['target_lang']).to eq('en')
    ensure
      articles.each(&:destroy)
      stub_public_api
    end

    it 'Should not return list of suggested articles when the user does not have access to the articles - Non ESM' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      articles = []
      5.times { articles << Faker::Number.number(digits: 8) }
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles, [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['articles']).to be_empty
    ensure
      stub_public_api
    end

    it 'Should not return list of suggested articles when the user does not have access to the articles - ESM' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      primary_ws = Workspace.primary_workspace
      primary_ws.make_current
      test_tkt = create_ticket({status: 5})
      test_tkt.workspace_id = primary_ws.display_id
      test_tkt.save(validate: false)

      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      articles = []
      5.times { articles << Faker::Number.number(digits: 8) }
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles, [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['articles']).to be_empty
    ensure
      stub_public_api
    end

    it 'Should not return list of suggested articles when there are no articles suggested by freddy' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, [], [])))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['articles']).to be_empty
    ensure
      stub_public_api
    end

    it 'Should not return list of suggested groups when the group ids are invalid - ESM' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      primary_ws = create_workspaces({primary: true, display_id: Workspace.primary_workspace_display_id})
      primary_ws.make_current
      test_tkt = create_ticket({status: 5})
      test_tkt.workspace_id = primary_ws.display_id
      test_tkt.save(validate: false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      articles = []
      5.times { articles << Faker::Number.number(digits: 8) }
      groups = []
      5.times { groups << Faker::Number.number(digits: 8) }
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles, groups)))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['groups']).to be_empty
    ensure
      stub_public_api
    end

    it 'Should not return list of suggested groups when the user does not have access to the groups - ESM' do
      stub_private_api
      allow_any_instance_of(described_class).to receive(:tickets_scoper).and_return(Account.current.tickets)
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      primary_ws = create_workspaces({primary: true, display_id: Workspace.primary_workspace_display_id})
      primary_ws.make_current
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets)})
      group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: group_role_arr)
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      test_tkt = create_ticket({status: 5})
      test_tkt.workspace_id = primary_ws.display_id
      test_tkt.save(validate: false)
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      articles = []
      5.times { articles << Faker::Number.number(digits: 8) }
      groups = Account.current.groups.map(&:id)[0..5]
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles, groups)))
      get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      parsed_response = JSON.parse(response.body)
      expect(parsed_response['groups']).to be_empty
    ensure
      stub_public_api
    end

    it 'Should not allow unpermitted fields for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], target_lang: 'en', test_field: [1, 2, 3], version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should not allow both articles and groups to be passed as empty array for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [], groups: [], target_lang: 'en', version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should not allow both articles to not be passed for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, groups: [], target_lang: 'en', version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should not allow both groups to not be passed for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [], target_lang: 'en', version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should not allow invalid datatype for articles key for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: '[1, 2, 3]', target_lang: 'en', version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should not allow invalid datatype for target_lang key for generate_article_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: '[1, 2, 3]', target_lang: 123, version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_article_summary action when the cached response is null' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_article_summary action when the cached response is set as empty string' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      BaseRedis.add_to_hash(key, 'en', '')
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 200 status code for generate_article_summary action when the cached response is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      response_text = 'This is a response from ChatGPT'
      BaseRedis.add_to_hash(key, 'en', response_text.to_json)
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(200)
      expect(JSON.parse(response.body)).to eq(response_text)
    ensure
      stub_public_api
    end

    it 'Should return 200 status code for generate_article_summary action when cache is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      response_value = { generated_text: 'This is a response from ChatGPT', message_id: 'd34567', articles_used: [{'id': '123'}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(200)
      response_body = JSON.parse(response.body)
      expect(response_body).to include(
                                 'generated_text' => response_value[:generated_text],
                                 'message_id' => response_value[:message_id],
                               )
    end
    it 'Should return 202 status code for generate_article_summary action when cache is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    end

    it 'Should return 200 status code for generate_article_summary with prompt_io_trace_id action when cache is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      response_value = { generated_text: 'This is a response from ChatGPT', prompt_io_trace_id: '46576513264765275876', message_id: 'd34567', articles_used: [{'id': '123'}] }
      BaseRedis.add_to_hash(key, 'en', response_value.to_json)
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(200)
      response_body = JSON.parse(response.body)
      expect(response_body).to include(
                                 'generated_text' => response_value[:generated_text],
                                 'message_id' => response_value[:message_id],
                                 'prompt_io_trace_id' => response_value[:prompt_io_trace_id]
                               )
    end

    it 'Should return 202 status code for generate_article_summary action when cache is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    end

    it 'Should return 202 status code for generate_article_summary action when itsm_trs_acc_improvement is enabled', testId: '61745575' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], filtered_articles: { agent: [{id: 1}, {id: 2}], requester: [{id: 2}, {id: 3}] }, groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    end

    it 'Should handle freddy errors - RestClient Exception - 401 status code should be returned as 500' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 401, body: {success: false}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(500)
    ensure
      stub_public_api
    end

    it 'Should handle freddy errors - RestClient Exception - other status codes should be returned as received' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 400, body: {success: false}))
      post :generate_article_summary, construct_params({id: test_tkt.display_id, articles: [1, 2, 3], groups: [1, 2, 3], target_lang: 'en', version: 'private'})
      expect(response.status).to be(400)
    ensure
      stub_public_api
    end

  end

  context 'Ticket Summary' do
    it 'Should not allow unpermitted fields for generate_ticket_summary action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, test_field: [1, 2, 3], version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_ticket_summary action when the cached response is null' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_ticket_summary action when regenerate param is passed' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, regenerate: true, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_ticket_summary action when the cached response is set as empty string' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      BaseRedis.add_to_hash(key, I18n.locale.to_s, '')
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'should return 200 status code for generate_ticket_summary action when the cached response is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(202)
    ensure
      stub_public_api
    end
  end

  context 'ticket summary with itsm_tkt_summary_upgrade' do

    it 'Should return 202 status code for generate_ticket_summary action when regenerate param is passed' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, regenerate: true, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 200 status code for generate_ticket_summary action when the cached response is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Ticket::FreddyTicketsController).to receive(:cached_response).and_return('This is a response from ChatGPT')
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
    ensure
      stub_public_api
    end

    it 'Should not return error 400 status code for generate_ticket_summary action when the cached response is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 2, subject: Faker::Lorem.sentence, description: Faker::Lorem.paragraphs(number: 2).join("\n\n")})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, regenerate: true, version: 'private'})
      expect(response.status).to eq(202)
    ensure
      stub_public_api
    end

    it 'Should return 400 status code for generate_ticket_summary action when response is nil and not native mobile' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Ticket::FreddyTicketsController).to receive(:is_native_mobile?).and_return(false)
      allow_any_instance_of(Ticket::TicketSummary).to receive(:summary_suggestions_for_ticket).and_return(nil)
      test_tkt = create_ticket({status: 5})
      post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(400)
      expect(JSON.parse(response.body)).to eq({'errors' => [{'message' => 'insufficient_context'}]})
    ensure
      stub_public_api
    end
  end

    context 'ticket summary with attachments' do
      it 'Should return 202 status code for generate_ticket_summary action for ticket with attachments', testID: %w(61746862 61746858 61746856 61746851 61746849 61746841) do
        stub_private_api
        file = fixture_file_upload('index.jpeg', 'image/jpeg')
        allow_any_instance_of(Helpdesk::CloudFile).to receive(:destroyed_by_association).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_multimodal_feature?).and_return(true)
        test_tkt = create_ticket(attachments: { resource: file, description: Faker::Lorem.characters(number: 10) }, cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1})
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
        post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
        expect(response.status).to eq(202)
        expect(JSON.parse(response.body)).to eq({'success' => true})
      ensure
        stub_public_api
      end

      it 'Should return 202 status code for generate_ticket_summary action for ticket with attachments with flag itsm_multimodal_feature disable', testID: '61746865'  do
        stub_private_api
        file = fixture_file_upload('index.jpeg', 'image/jpeg')
        allow_any_instance_of(Helpdesk::CloudFile).to receive(:destroyed_by_association).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_multimodal_feature?).and_return(false)
        test_tkt = create_ticket(attachments: { resource: file, description: Faker::Lorem.characters(number: 10) }, cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1})
        (1..50).each do
          ticket_note = create_note({ source: 7, ticket_id: test_tkt.id, body: Faker::Lorem.paragraph, user_id: @agent.id })
          build_attachment(ticket_note)
          ticket_note.reload
        end
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
        post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
        expect(response.status).to eq(202)
        expect(JSON.parse(response.body)).to eq({'success' => true})
      ensure
        stub_public_api
      end

      it 'Should return 202 status code for generate_ticket_summary action for ticket notes with attachments', testID: %w(61746849 61746847 61746859) do
        stub_private_api
        user = add_new_user(@account)
        file = fixture_file_upload('index.jpeg', 'image/jpeg')
        allow_any_instance_of(Helpdesk::CloudFile).to receive(:destroyed_by_association).and_return(true)
        allow_any_instance_of(Account).to receive(:ticket_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_multimodal_feature?).and_return(true)
        test_tkt = create_ticket(attachments: { resource: file, description: Faker::Lorem.characters(number: 10) }, cloud_file_attachments: {url: 'test@sample.com', filename: 'test_attachment', application_id: 1})
        20.times { build_attachment(test_tkt) }
        test_tkt.reload
        (1..6).each do
          ticket_note = create_note({ source: 7, ticket_id: test_tkt.id, body: Faker::Lorem.paragraph, user_id: user.id })
          20.times { build_attachment(ticket_note) }
          ticket_note.reload
        end
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
        post :generate_ticket_summary, construct_params({id: test_tkt.display_id, version: 'private'})
        expect(response.status).to eq(202)
        expect(JSON.parse(response.body)).to eq({'success' => true})
      ensure
        stub_public_api
      end
  end

  context 'Resolution Notes' do
    it 'Should not allow unpermitted fields for generate_resolution_notes action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, test_field: [1, 2, 3], version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_resolution_notes action when the cached response is null' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_resolution_notes action when regenerate param is passed' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, regenerate: true, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_resolution_notes action when the cached response is set as empty string' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      BaseRedis.add_to_hash(key, I18n.locale.to_s, '')
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 200 status code for generate_resolution_notes action when the cached response is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      response_text = 'This is a response from ChatGPT'
      BaseRedis.add_to_hash(key, I18n.locale.to_s, response_text)
      post :generate_resolution_notes, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)).to eq({'generated_text' => response_text})
    ensure
      stub_public_api
    end
  end

  context 'Ticket reply follow_up' do
    it 'Should return 202 status code for generate_follow_up with conversation action when the cached response is null' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :reply_suggestion, construct_params({id: test_tkt.display_id, target_lang: 'en', intent: 'more_info', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should not allow unpermitted fields for generate_follow_up action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :reply_suggestion, construct_params({id: test_tkt.display_id, test_field: [1, 2, 3], intent: 'more_info', version: 'private'})
      expect(response.status).to eq(400)
    ensure
      stub_public_api
    end

    it 'Should return 403 when response suggester privilege is not present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(User).to(receive(:abilities).and_return([:manage_tickets]))
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :reply_suggestion, construct_params({id: test_tkt.display_id, version: 'private'})
      expect(response.status).to be(403)
      expect('access_denied').to(eq(JSON.parse(response.body)['code']))
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_follow_up action when the cached response is set as empty string' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:follow_up] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      BaseRedis.add_to_hash(key, I18n.locale.to_s, '')
      post :reply_suggestion, construct_params({id: test_tkt.display_id, target_lang: 'en', intent: 'follow_up', version: 'private'})
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end

    it 'Should return 200 status code for generate_follow_up action when the cached response is present' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
      key = Ticket::FreddyTicketConstants::REDIS_KEYS[:follow_up] % {account_id: Account.current.id, ticket_display_id: test_tkt.display_id, user_id: @agent.id}
      response_text = 'This is a response from ChatGPT'
      BaseRedis.add_to_hash(key, I18n.locale.to_s, response_text)
      post :reply_suggestion, construct_params({id: test_tkt.display_id, target_lang: 'en', intent: 'follow_up', version: 'private'})
      expect(response.status).to eq(200)
      expect(JSON.parse(response.body)).to eq({'generated_text' => response_text})
    ensure
      stub_public_api
    end

    it 'Should return 202 status code for generate_more_info with conversation action when the cached response is null' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      20.times do
        create_note(user_id: @agent.id, ticket_id: test_tkt.id, source: 2, body: 'this is testing purpose value for intent based response')
      end
      allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :reply_suggestion, construct_params({id: test_tkt.display_id, target_lang: 'en', intent: 'more_info', version: 'private'})
      expect(response.status).to be(202)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    ensure
      stub_public_api
    end
  end

  context 'Response Suggested' do
    it 'Should return 200 status code for generate_copilot_report action' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_copilot_report, construct_params({id: test_tkt.display_id, type: 'response_suggester', version: 'private'})
      expect(response.status).to be(200)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    end
    it 'Should return 200 status code for response suggested action when utilized is true' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow(BaseRedis).to receive(:get_value_from_hash_key).and_return(true)
      test_tkt = create_ticket({status: 5})
      post :generate_copilot_report, construct_params({id: test_tkt.display_id, type: 'response_suggester', version: 'private'})
      expect(response.status).to be(200)
      expect(JSON.parse(response.body)).to eq({'success' => true})
    end
    it 'Should return 400 status code for response suggested action in case of exception' do
      stub_private_api
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow(controller).to receive(:push_report_to_central).and_raise(StandardError)
      test_tkt = create_ticket({status: 5})
      post :generate_copilot_report, construct_params({id: test_tkt.display_id, type: 'response_suggester', version: 'private'})
      expect(response.status).to be(500)
    end
  end

  context 'Resolved Similar Tickets Summary' do
    before do
      stub_private_api
      @account.reload.make_current
      @agent.reload.make_current
      allow(Account).to receive(:current).and_return(@account)
      allow(User).to receive(:current).and_return(@agent)
      Account.current.enable_mee_sts_improvements!
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
    end

    after do
      stub_public_api
    end

    let(:test_ticket) { create_ticket({status: 5}) }
    let(:resolved_ticket_ids) { [1001, 1002, 1003] }
    let(:ml_response_body) do
      {
        'leading_root_causes' => ['Root cause 1', 'Root cause 2'],
        'next_steps' => ['Step 1', 'Step 2', 'Step 3']
      }
    end

    it 'returns 202 when ML response is pending (no cache)' do
      ml_success_response = Faraday::Response.new(status: 202, body: { success: true })
      allow_any_instance_of(Ticket::ResolvedSimilarTicketsSummary).to receive(:call).and_return(ml_success_response)
      post :resolved_similar_tickets_summary, construct_params({
        id: test_ticket.display_id,
        resolved_ticket_ids: resolved_ticket_ids
      })
      expect(response.status).to eq(202)
      expect(JSON.parse(response.body)).to eq({ 'success' => true })
    end

    it 'returns 200 with cached response when available' do
      cached_data = { 'root_causes' => ['Root cause 1'], 'next_steps' => ['Step 1'] }.to_json
      allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => cached_data })
      post :resolved_similar_tickets_summary, construct_params({
        id: test_ticket.display_id,
        resolved_ticket_ids: resolved_ticket_ids
      })
      expect(response.status).to eq(200)
      response_data = JSON.parse(response.body)
      expect(response_data).to have_key('root_causes')
      expect(response_data).to have_key('next_steps')
    end

    it 'returns 403 when feature is not enabled' do
      Account.current.clear_mee_sts_improvements!
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(false)
      post :resolved_similar_tickets_summary, construct_params({
        id: test_ticket.display_id,
        resolved_ticket_ids: resolved_ticket_ids,
        version: 'private'
      })
      expect(response.status).to eq(403)
      expect(JSON.parse(response.body)['code']).to eq('require_feature')
    end

    it 'returns 403 when freddy_copilot_addon is not enabled' do
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      post :resolved_similar_tickets_summary, construct_params({
        id: test_ticket.display_id,
        resolved_ticket_ids: resolved_ticket_ids,
        version: 'private'
      })
      expect(response.status).to eq(403)
    end

    it 'returns 404 when ticket does not exist' do
      post :resolved_similar_tickets_summary, construct_params({
        id: Faker::Number.number(digits: 8),
        resolved_ticket_ids: resolved_ticket_ids,
        version: 'private'
      })
      expect(response.status).to eq(404)
    end

    it 'calls Ticket::ResolvedSimilarTicketsSummary with correct params' do
      expect_any_instance_of(Ticket::ResolvedSimilarTicketsSummary).to receive(:call).and_return(Faraday::Response.new(status: 202, body: {}))
      post :resolved_similar_tickets_summary, construct_params({
        id: test_ticket.display_id,
        resolved_ticket_ids: resolved_ticket_ids,
        version: 'private'
      })
      expect(response.status).to eq(202)
    end
  end

  def build_attachment(model)
    attachment = @account.attachments.build(content: fixture_file_upload('index.jpeg', 'image/jpeg'), attachable_id: model.id, attachable_type: model.class.name)
    attachment.save
    attachment.content_content_type = 'image/jpeg'
    attachment.save
  end
end
