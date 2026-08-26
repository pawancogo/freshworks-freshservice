require 'spec_helper'
require("sidekiq/testing")
require_relative("../../../spec/spec_helper")
require("#{Rails.root}/spec/support/account_helper.rb")
require Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb')

RSpec.describe FreddySuggestionController, type: :controller, v2_controller: true do
  include Ticket::TicketsTestHelper
  include JsonPattern
  include CannedResponsesHelper
  include SolutionsHelper
  include GroupHelper
  include WorkspacesHelper
  include Ticket::ArchivalHelper
  before do
    setup
    Sidekiq::Worker.clear_all
  end
  PI_CONFIG = { 'ticket_response_suggestion': { 'similar_incidents': { state: true }}}
  def suggestion_response(ticket, remove_suggestion_type = {})
    response = { "canned_response_suggestion" => ([{ "id" => @test_response1.id, "title" => @test_response1.title, "content_txt" => @test_response1.content[0, 249], "folder_name" => @test_response1.folder.name }, { "id" => @test_response3.id, "title" => @test_response3.title, "content_txt" => @test_response3.content[0, 249], "folder_name" => @test_response3.folder.name }]), "solution_article_suggestion" => ([{ "id" => @test_article.id, "title" => @test_article.title, "description_txt" => @test_article.desc_un_html[0, 249], "is_published" => @test_article.published?, "category" => @test_article.folder.category.name, "is_folder_visible" => @test_article.folder.visible?(requester), "is_external" => @test_article.external?, "url" => (if @test_article.external? then
      @test_article.url
    else
      support_solutions_article_url(@test_article, :host => ticket.portal_host)
    end) }, { "id" => @test_article2.id, "title" => @test_article2.title, "description_txt" => @test_article2.desc_un_html[0, 249], "is_published" => @test_article2.published?, "category" => @test_article2.folder.category.name, "is_folder_visible" => @test_article2.folder.visible?(requester), "is_external" => @test_article2.external?, "url" => (if @test_article2.external? then
      @test_article2.url
    else
      support_solutions_article_url(@test_article2, :host => ticket.portal_host)
    end) }]) }
    if remove_suggestion_type.present? then
      remove_suggestion_type.each do |k, v|
        if v.present? then
          response[k]&.delete_if { |x| v.include?(x["id"]) }
        else
          response.delete(k)
        end
      end
    end
    response
  end
  def similar_incident_response(ember_view = false)
    view = ember_view ? (:similar_incidents_private_api) : (:similar_incidents)
    response = { "similar_incidents" => ::Ticket::TicketBlueprint.render_as_hash([@ticket1, @ticket2], :view => view, :select_fields => ([:status, :assigned_to, :description])), "similar_incident_trace_id" => "fs-similar-incident-1606304379065" }
    response["similar_incidents"].each do |incident|
      incident.stringify_keys!
      incident["status"].stringify_keys! unless ember_view
      incident["stats"].stringify_keys! if ember_view
    end
    response
  end

  def create_similar_incidents
    @ticket1 = (Helpdesk::Ticket.where("source != ?", 10).first or create_ticket(ticket_params_hash))
    @ticket2 = (Helpdesk::Ticket.where("source != ?", 10)[1] or create_ticket(ticket_params_hash))
    @si_freddy_suggestions = { "account_id" => @account.id, "ticket_id" => ticket.id, "trace_id" => "fs-similar-incident-1606304379065", "similar_incidents" => ([{ "id" => @ticket1.id.to_s }, { "id" => @ticket2.id.to_s }]) }
  end

  def create_similar_tickets(ticket_type: 'Incident')
    @unresolved_ticket1 = create_ticket(ticket_params_hash)
    @unresolved_ticket2 = create_ticket(ticket_params_hash)
    @resolved_ticket1 = create_ticket(ticket_params_hash({status: 4}))
    @resolved_ticket2 = create_ticket(ticket_params_hash({status: 4}))
  end

  def create_sa_crs
    @now = (Time.now.to_f * 1000).to_i
    @test_response1 = create_response(:title => "Recent Canned_Responses", :content_html => Faker::Lorem.paragraph, :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents])
    @test_response2 = create_response(:title => ("Recent Canned_Responses Hepler #{@now}"), :content_html => Faker::Lorem.paragraph, :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents])
    @test_response3 = create_response(:title => ("Recent Canned_Responses Only_me #{@now}"), :content_html => ("CONTENT: Canned_Responses Only_me #{@now}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
    @test_category = create_category(:name => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :is_default => false)
    @test_folder1 = create_folder(:name => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :visibility => 1, :category_id => @test_category.id)
    @test_folder2 = create_folder(:name => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :visibility => 1, :category_id => @test_category.id)
    @test_article = create_article(:title => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :folder_id => @test_folder1.id, :user_id => @agent.id, :status => "2", :art_type => "1")
    @test_article2 = create_article(:title => ("#{Faker::Lorem.sentence(word_count: 3)}"), :description => ("#{Faker::Lorem.sentence(word_count: 3)}"), :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), :folder_id => @test_folder2.id, :user_id => @agent.id, :status => "2", :art_type => "1")
    @freddy_suggestions = { "account_id" => "5110928", "ticket_id" => "1292", "crs_suggestions" => ([{ "id" => @test_response1.id }, { "id" => @test_response2.id }, { "id" => @test_response3.id }]), "articles_suggestions" => ([{ "id" => @test_article.id }, { "id" => @test_article2.id }]) }
  end
  def requester
    user = (User.where("id != #{@agent.id} and helpdesk_agent = false and deleted = 0 and blocked = 0").first or add_new_user(@account))
    user
  end
  def fetch_email_config
    (EmailConfig.first or create_email_config)
  end
  def ticket
    ticket = (Helpdesk::Ticket.where("source != ?", 10).last or create_ticket(ticket_params_hash))
    ticket
  end
  def update_ticket_params_hash
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    subject = Faker::Lorem.words(number: 10).join(" ")
    description = Faker::Lorem.paragraph
    @update_group ||= create_group_with_agents(@account, :agent_list => ([agent.id]))
    params_hash = { :description => description, :subject => subject, :priority => 4, :status => 3, :type => "Incident", :responder_id => agent.id, :source => 3, :tags => (["update_tag1", "update_tag2"]), :due_by => 12.days.since.iso8601, :fr_due_by => 4.days.since.iso8601, :group_id => @update_group.id }
    params_hash
  end
  def ticket_params_hash(opts = {})
    cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(" ")
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    type = opts[:type] || 'Incident'
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, :agent_list => ([@agent.id]))
    params_hash = { email: email, cc_emails: cc_emails, description: description, subject: subject, priority: 2, status: opts[:status] || 3, ticket_type: type, responder_id: opts[:responder_id] || @agent.id, source: 1, tags: tags, due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id }
    params_hash
  end

  def assoicate_parent_child_tickets(parent_ticket, child_ticket)
    association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
    association.save
  end

  it "fetch freddy suggestions for similar incidents" do
    create_similar_incidents
    config = PI_CONFIG.deep_dup
    si_freddy_response = @si_freddy_suggestions.deep_dup
    @account.configs.predictive_intelligence = config
    @account.features.predictive_intelligence.create
    @account.clear_account_features_cache
    allow_any_instance_of(FreddySuggestionController).to(receive(:freddy_similar_incident_suggestions).and_return(si_freddy_response))
    params = { id: ticket.display_id, include: 'SI' }
    get(:fetch_freddy_suggestions, controller_params(params))
    @account.features.predictive_intelligence.destroy
    @account.configs.destroy_predictive_intelligence!
    expect(response.body).to(eq(similar_incident_response(true).to_json))
  end
  it 'fetch freddy suggestions for similar incidents - default' do
    @account.features.predictive_intelligence.create
    create_similar_incidents
    @account.configs.predictive_intelligence = PI_CONFIG.deep_dup
    @account.reload
    @account.clear_account_features_cache
    allow_any_instance_of(FreddySuggestionController).to(receive(:freddy_similar_incident_suggestions).and_return(@si_freddy_suggestions.deep_dup))
    params = { id: ticket.display_id, include: 'SI' }
    get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
    similar_incidents_unstub
    expect(response.body).to(eq(similar_incident_response(true).to_json))
  end
  it 'fetch freddy suggestions for similar incidents should return empty response when config is not present' do
    @account.features.predictive_intelligence.create
    create_similar_incidents
    @account.configs.predictive_intelligence = nil
    @account.reload
    @account.clear_account_features_cache
    empty_hash = {}
    allow_any_instance_of(FreddySuggestionController).to(receive(:freddy_similar_incident_suggestions).and_return(@si_freddy_suggestions.deep_dup))
    params = { id: ticket.display_id, include: 'SI' }
    get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
    similar_incidents_unstub
    response_hash = JSON.parse(response.body)
    @account.features.predictive_intelligence.destroy
    expect(response_hash).to(eq(empty_hash))
  end
  it 'fetch freddy suggestions for similar incidents should return empty response when similar incident config state is false' do
    @account.features.predictive_intelligence.create
    create_similar_incidents
    pi_config = PI_CONFIG.deep_dup
    pi_config[:ticket_response_suggestion][:similar_incidents][:state] = false
    @account.configs.predictive_intelligence = pi_config
    @account.reload
    @account.clear_account_features_cache
    empty_hash = {}
    allow_any_instance_of(FreddySuggestionController).to(receive(:freddy_similar_incident_suggestions).and_return(nil))
    params = { id: ticket.display_id, include: 'SI' }
    get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
    similar_incidents_unstub
    response_hash = JSON.parse(response.body)
    @account.features.predictive_intelligence.destroy
    expect(response_hash).to(eq(empty_hash))
  end
  it 'fetch freddy suggestions for similar incidents should return empty response when ML response is nil' do
    @account.features.predictive_intelligence.create
    create_similar_incidents
    @account.configs.predictive_intelligence = PI_CONFIG.deep_dup
    @account.reload
    @account.clear_account_features_cache
    empty_arr = []
    allow_any_instance_of(FreddySuggestionController).to(receive(:freddy_similar_incident_suggestions).and_return(nil))
    params = { id: ticket.display_id, include: 'SI' }
    get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
    similar_incidents_unstub
    response_hash = JSON.parse(response.body)
    @account.features.predictive_intelligence.destroy
    expect(response_hash['similar_incidents']).to(eq(empty_arr))
  end
  it "freddy suggestions feedback for similar incidents" do
    @account.features.predictive_intelligence.create
    @account.clear_account_features_cache
    params = { :id => ticket.display_id }
    params["feedbacks"] = { "SI" => ({ "event_type" => "similar_incident_insert_response", "trace_id" => "fs-similar-incident-1606304379065", "suggested_ticket_id" => ticket.id }) }
    put(:suggestion_feedback, controller_params(params))
    expect(response.status).to(eq(204))
    expect(PredictiveIntelligence::PiWorker::Feedback.jobs.size).to(eq(1))
    @account.configs.destroy_predictive_intelligence!
  end
  it "freddy suggestions feedback feature enabled" do
    @account.features.predictive_intelligence.create
    @account.clear_account_features_cache
    params = { :id => ticket.display_id }
    params["feedbacks"] = { "SA" => ({ "feedback_type" => "INDIVIDUAL_POSITIVE", "suggestion_ids" => ([2774]) }) }
    put(:suggestion_feedback, controller_params(params))
    expect(response.status).to(eq(204))
    expect(PredictiveIntelligence::PiWorker::Feedback.jobs.size).to(eq(1))
    @account.configs.destroy_predictive_intelligence!
  end
  it "freddy suggestions feedback feature not enabled" do
    Sidekiq::Worker.clear_all
    @account.features.predictive_intelligence.destroy
    params = { :id => ticket.display_id }
    params["feedbacks"] = { "SA" => ({ "feedback_type" => "INDIVIDUAL_POSITIVE", "suggestion_ids" => ([2774]) }) }
    put(:suggestion_feedback, controller_params(params))
    assert_response(403)
  end

  it "fetch freddy suggestions for similar incidents with esm" do
    begin
      similar_incidents_stub
      params = { id: ticket.display_id, include: 'SI', workspace_id: (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      get(:fetch_freddy_suggestions, controller_params(params))
      similar_incidents_unstub
    ensure

    end
  end
  it "fetch freddy suggestions for similar incidents with esm2" do
    begin
      similar_incidents_stub
      params = { id: ticket.display_id, include: 'SI' }
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))

      get(:fetch_freddy_suggestions, controller_params(params))

      similar_incidents_unstub
    ensure

    end
  end
  it "fetch freddy suggestions for similar incidents with esm3" do
    begin
      similar_incidents_stub
      params = { id: ticket.display_id, include: 'SI' }
      get(:fetch_freddy_suggestions, controller_params(params))
      similar_incidents_unstub
    ensure

    end
  end
  it "fetch freddy suggestions with esm should have workspace id in response" do
    begin
      esm_test_case_setup
      params = { id: ticket.display_id, include: 'SI', workspace_id: (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      get(:fetch_freddy_suggestions, controller_params(params))
      assert_response(200)
      parsed_response = JSON.parse(response.body)
      parsed_response["similar_incidents"].each do |si|
        expect(si.key?("workspace_id")).to(eq(true))
      end
    ensure
      esm_test_case_teardown
    end
  end
  it 'allow fetch freddy suggestions if privileges check failed but freddy_copilot_exception is true' do
    begin
      @account.features.predictive_intelligence.create
      @account.clear_account_features_cache
      allow_any_instance_of(ApiApplicationController).to receive(:allowed_to_access?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
      esm_test_case_setup
      params = { id: ticket.display_id, include: 'SI', workspace_id: (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }
      get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
      assert_response(200)
    ensure
      esm_test_case_teardown
    end
  end

  context 'Solution article suggestion and Canned response suggestion deprecation' do
    it 'fetch freddy suggestions include CR and SA should return empty response' do
      empty_hash = {}
      create_sa_crs
      config = PI_CONFIG.deep_dup
      freddy_resp = @freddy_suggestions.deep_dup
      @account.configs.predictive_intelligence = config
      @account.reload
      @account.features.predictive_intelligence.create
      @account.clear_account_features_cache
      allow_any_instance_of(FreddySuggestionController).to(receive(:get_freddy_cr_sa_suggestions).and_return(freddy_resp))
      params = { id: ticket.display_id, include: 'CR, SA' }
      get(:fetch_freddy_suggestions, params: controller_params(params)[:params])
      response_hash = JSON.parse(response.body)
      @account.features.predictive_intelligence.destroy
      expect(response_hash).to(eq(empty_hash))
    end
  end

  context 'Similar ticket suggestion and details' do

    it 'fetch freddy similar ticket suggestions pi feature not active' do
      @account.features.predictive_intelligence.destroy
      params = { id: ticket.display_id }
      get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
      assert_response(403)
    end

    it 'fetch freddy similar ticket suggestions pi feature active pi config empty' do
      @account.features.predictive_intelligence.create
      @account.clear_account_features_cache
      allow(Config).to receive(:predictive_intelligence_config).and_return(nil)
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      params = { id: ticket.display_id }
      get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
      response_hash = JSON.parse(response.body)
      @account.features.predictive_intelligence.destroy
      expect(response_hash).to(eq({}))
    end

    it 'fetch freddy similar ticket suggestions pi feature not active' do
      config = PI_CONFIG.deep_dup
      @account.configs.predictive_intelligence = config
      @account.reload
      @account.features.predictive_intelligence.create
      params = { id: ticket.display_id }
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(false)
      allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
      get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
      assert_response(403)
    end

    it 'cache the similar resolved ticket ids when sts_improvements feature flag is enabled' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.enable_mee_sts_improvements!
        @account.clear_account_features_cache
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        expect_any_instance_of(Ticket::ResolvedSimilarTicketsService).to receive(:cache_resolved_ticket_ids).with(kind_of(Array))
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.clear_mee_sts_improvements!
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['resolved']).to be_present
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'does not cache similar ticket ids when sts_improvements feature flag is disabled' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        expect_any_instance_of(Ticket::ResolvedSimilarTicketsService).not_to receive(:cache_resolved_ticket_ids)
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        allow_any_instance_of(Freddy::SimilarTickets).to receive(:downvoted_ids).and_return([ @resolved_ticket1.display_id, @unresolved_ticket1.display_id ])
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(1))
        expect(response_hash['similar_ticket_suggestions']['resolved'].size).to(eq(1))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'returns the entire list of similar tickets when none of the suggestions is downvoted' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(2))
        expect(response_hash['similar_ticket_suggestions']['resolved'].size).to(eq(2))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'returns an empty list when all the similar tickets are downvoted' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        allow_any_instance_of(Freddy::SimilarTickets).to receive(:downvoted_ids).and_return([ @resolved_ticket1.display_id, @resolved_ticket2.display_id, @unresolved_ticket1.display_id, @unresolved_ticket2.display_id ])
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(0))
        expect(response_hash['similar_ticket_suggestions']['resolved'].size).to(eq(0))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions grand father account' do
      begin
        config = PI_CONFIG.deep_dup
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(2))
        expect(response_hash['similar_ticket_suggestions']['resolved'].size).to(eq(2))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: (unresolved_ticket_ids | resolved_ticket_ids)).destroy_all
      end
    end

    it 'deny acess to fetch freddy similar ticket suggestions with business agent in IT workspace' do
      config = PI_CONFIG.deep_dup
      allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
      allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
      incident = create_ticket(ticket_params_hash)
      params = { id: incident.display_id }
      @account.configs.predictive_intelligence = config
      @account.reload
      @account.features.predictive_intelligence.create
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
      assert_response(403)
    end

    it 'allow fetch freddy similar ticket suggestions with business agent in non-IT workspace' do
      begin
        config = PI_CONFIG.deep_dup
        allow_any_instance_of(Account).to(receive(:business_agent_type_addon?).and_return(true))
        allow_any_instance_of(User).to(receive(:business_agent?).and_return(true))
        non_it_ws = Account.current.workspaces.create(name: 'Test HR', state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr])
        non_it_ws.make_current
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        create_similar_tickets
        resolved_ticket_ids = [@resolved_ticket1.id, @resolved_ticket2.id]
        unresolved_ticket_ids = [@unresolved_ticket1.id, @unresolved_ticket2.id]
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_migration_enterprise_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        assert_response(200)
      ensure
        incident.destroy!
        non_it_ws.destroy!
      end
    end

    it 'fetch freddy similar ticket suggestions after applying ACL for agent with assigned items access' do
      begin
        role ||= create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr ||= [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
        restricted_agent ||= add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        unresolved_ticket_ids = []
        5.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash({responder_id: restricted_agent.id})).id }
        5.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash).id }
        resolved_ticket_ids = []
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(5))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions after filtering out Service Requests from the suggestions' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        unresolved_ticket_ids = []
        incident = create_ticket(ticket_params_hash)
        4.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash({type: 'Service Request'})).id }
        6.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash).id }
        resolved_ticket_ids = []
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        params = { id: incident.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(6))
      ensure
        incident.destroy
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions after filtering out Incidents from the suggestions' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        unresolved_ticket_ids = []
        service_request = create_ticket(ticket_params_hash({type: 'Service Request'}))
        4.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash({type: 'Service Request'})).id }
        6.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash).id }
        resolved_ticket_ids = []
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        params = { id: service_request.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(4))
      ensure
        service_request.destroy!
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions error response from ML' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 403, body: {success: false}))
        params = { id: ticket.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 403
      end
    end

    it 'fetch freddy similar ticket suggestions after filtering out parent ticket' do
      begin
        create_similar_tickets
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        incident = create_ticket(ticket_params_hash)
        resolved_ticket_ids = []
        unresolved_ticket_ids = [incident.id]
        5.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash).id }
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        params = { id: incident.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(5))
      ensure
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions limit to 30 entries' do
      begin
        create_similar_tickets
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        incident = create_ticket(ticket_params_hash)
        resolved_ticket_ids = []
        unresolved_ticket_ids = [incident.id]
        32.times { |_i| unresolved_ticket_ids << create_ticket(ticket_params_hash).id }
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        params = { id: incident.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        expect(response_hash['similar_ticket_suggestions']['unresolved'].size).to(eq(30))
      ensure
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket suggestions after sorting based on score' do
      begin
        create_similar_tickets
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        incident = create_ticket(ticket_params_hash)
        resolved_ticket_ids = []
        unresolved_tickets = []
        5.times { |_i| unresolved_tickets << create_ticket(ticket_params_hash) }
        unresolved_ticket_ids = unresolved_tickets.map(&:id)
        freddy_resp = st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_resp))
        params = { id: incident.display_id }
        get(:fetch_similar_ticket_suggestions, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        @account.configs.destroy_predictive_intelligence!
        assert_response 200
        sorted_unresolved_ticket_ids = freddy_resp['unresolved_similar_tickets'].sort_by { |hsh| hsh['score'] }.map { |hsh| hsh['ticket_id'] }
        unresolved_tickets.sort_by! { |tkt| sorted_unresolved_ticket_ids.index(tkt.id) }.reverse!
        expect(response_hash['similar_ticket_suggestions']['unresolved']).to(eq(unresolved_tickets.map(&:display_id)))
      ensure
        Helpdesk::Ticket.where(id: unresolved_ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket details' do
      create_similar_tickets
      ticket_ids = [@resolved_ticket1.display_id, @resolved_ticket2.display_id]
      config = PI_CONFIG.deep_dup
      @account.configs.predictive_intelligence = config
      @account.reload
      @account.features.predictive_intelligence.create
      @account.clear_account_features_cache
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      incident = create_ticket(ticket_params_hash)
      params = { id: incident.display_id, ticket_ids: ticket_ids.join(',') }
      get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
      response_hash = JSON.parse(response.body)
      @account.features.predictive_intelligence.destroy
      assert_response 200
      expect(response_hash.size).to(eq(2))
    ensure
      incident.destroy!
    end

    it 'fetch freddy similar ticket details with major and minor tickets' do
      major_tkt = create_ticket(ticket_params_hash)
      minor_tkt = create_ticket(ticket_params_hash)
      assoicate_parent_child_tickets(major_tkt, minor_tkt)
      ticket_ids = [major_tkt.display_id, minor_tkt.display_id]
      config = PI_CONFIG.deep_dup
      @account.configs.predictive_intelligence = config
      @account.reload
      @account.features.predictive_intelligence.create
      @account.clear_account_features_cache
      allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      allow_any_instance_of(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
      incident = create_ticket(ticket_params_hash)
      params = { id: incident.display_id, ticket_ids: ticket_ids.join(',') }
      get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
      response_hash = JSON.parse(response.body)
      @account.features.predictive_intelligence.destroy
      assert_response 200
      expect(response_hash[1]['related_tickets_count']).to(eq(1))
      expect(response_hash[1]['related_tickets_count']).to(eq(1))
    ensure
      incident.destroy!
      major_tkt&.destroy
      minor_tkt&.destroy
    end

    it 'fetch freddy similar ticket details after applying ACL for agent with assigned items access' do
      begin
        role ||= create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr ||= [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
        restricted_agent ||= add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        ticket_ids = []
        5.times { |_i| ticket_ids << create_ticket(ticket_params_hash({responder_id: restricted_agent.id})).display_id }
        5.times { |_i| ticket_ids << create_ticket(ticket_params_hash).display_id }
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        incident = create_ticket(ticket_params_hash)
        params = { id: incident.display_id, ticket_ids: ticket_ids.join(',') }
        get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        assert_response 200
        expect(response_hash.size).to(eq(5))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket details after filtering out Service Requests from the suggestions' do
      begin
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        ticket_ids = []
        incident = create_ticket(ticket_params_hash)
        4.times { |_i| ticket_ids << create_ticket(ticket_params_hash({type: 'Service Request'})).display_id }
        6.times { |_i| ticket_ids << create_ticket(ticket_params_hash).display_id }
        params = { id: incident.display_id, ticket_ids: ticket_ids.join(',') }
        get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        assert_response 200
        expect(response_hash.size).to(eq(6))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket details after filtering out Incidents from the suggestions' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        ticket_ids = []
        service_request = create_ticket(ticket_params_hash({type: 'Service Request'}))
        4.times { |_i| ticket_ids << create_ticket(ticket_params_hash({type: 'Service Request'})).display_id }
        6.times { |_i| ticket_ids << create_ticket(ticket_params_hash).display_id }
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        params = { id: service_request.display_id, ticket_ids: ticket_ids.join(',') }
        get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        assert_response 200
        expect(response_hash.size).to(eq(4))
      ensure
        service_request.destroy!
        Helpdesk::Ticket.where(id: ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket details after sorting based on order sent in params' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        ticket_ids = []
        incident = create_ticket(ticket_params_hash)
        5.times { |_i| ticket_ids << create_ticket(ticket_params_hash).display_id }
        ticket_ids.reverse!
        params = { id: incident.display_id, ticket_ids: ticket_ids.join(',') }
        get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        assert_response 200
        response_ticket_ids = response_hash.map { |item| item['human_display_id'][4..].to_i }
        expect(response_ticket_ids).to(eq(ticket_ids))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: ticket_ids).destroy_all
      end
    end

    it 'fetch freddy similar ticket details should not include archived ticket in related_tickets_count' do
      begin
        config = PI_CONFIG.deep_dup
        @account.configs.predictive_intelligence = config
        @account.reload
        @account.features.predictive_intelligence.create
        @account.clear_account_features_cache
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        ticket_ids = []
        incident = create_ticket(ticket_params_hash)
        parent_ticket = create_ticket(ticket_params_hash)
        child_ticket = create_ticket({status: 5})
        parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id).save
        child_tkt_id = child_ticket.id
        stub_archived_lego_record(child_tkt_id)
        params = { id: incident.display_id, ticket_ids: parent_ticket.display_id }
        get(:fetch_similar_ticket_details, params: controller_params(params)[:params])
        response_hash = JSON.parse(response.body)
        @account.features.predictive_intelligence.destroy
        assert_response 200
        expect(response_hash.first['related_tickets_count']).to(eq(0))
      ensure
        incident.destroy!
        Helpdesk::Ticket.where(id: ticket_ids).destroy_all
      end
    end
  end

  private

  def esm_test_case_setup
    similar_incidents_stub
    ticket1 = create_ticket(:responder_id => @agent.id, :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    ticket2 = create_ticket(:responder_id => @agent.id, :workspace_id => (Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
    si_freddy_suggestions = { "account_id" => @account.id, "ticket_id" => ticket.id, "trace_id" => "fs-similar-incident-1606304379065", "similar_incidents" => ([{ "id" => ticket1.id.to_s }, { "id" => ticket2.id.to_s }]) }
    allow_any_instance_of(FreddySuggestionController).to receive(:freddy_similar_incident_suggestions).and_return(si_freddy_suggestions.deep_dup)
    add_agent_to_workspace(@agent, :privilege_list => (["manage_tickets"]))
  end
  def esm_test_case_teardown

    similar_incidents_unstub
  end
  def similar_incidents_unstub

    @account.features.predictive_intelligence.destroy


    @account.configs.destroy_predictive_intelligence!
  end
  def similar_incidents_stub
    create_similar_incidents
    config = PI_CONFIG.deep_dup
    si_freddy_response = @si_freddy_suggestions.deep_dup
    freddy_resp = @freddy_suggestions.deep_dup
    @account.configs.predictive_intelligence = config
    @account.reload
    @account.features.predictive_intelligence.create
    allow_any_instance_of(FreddySuggestionController).to receive(:freddy_similar_incident_suggestions).and_return(si_freddy_response)
    allow_any_instance_of(FreddySuggestionController).to receive(:get_freddy_cr_sa_suggestions).and_return(freddy_resp)
  end

  def st_freddy_suggestions(resolved_ticket_ids, unresolved_ticket_ids)
    hsh = {'resolved_similar_tickets' => [], 'unresolved_similar_tickets' => []}
    resolved_ticket_ids.each do |id|
      hsh['resolved_similar_tickets'] << { 'ticket_id' => id, 'score' => rand }
    end
    unresolved_ticket_ids.each do |id|
      hsh['unresolved_similar_tickets'] << { 'ticket_id' => id, 'score' => rand }
    end
    hsh
  end
end
