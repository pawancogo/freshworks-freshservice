# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative("#{Solution::Engine.root}/../../spec/support/account_helper")
require_relative("#{Solution::Engine.root}/../../spec/support/ticket_helper")

module Solution
  RSpec.describe CuesController, type: :controller, v2_controller: true do
    routes { Solution::Engine.routes }
    include(::ControllerTestHelper)
    include(ApiUsersTestHelper)
    include(::AccountHelper)
    include(CuesTestHelper)
    include(::TicketHelper)
    include(ArticlesTestHelperMethods)
    before do
      setup
      stub_private_api
    end
    def request_params
      { version: '_', format: :json }
    end
    def wrap_cname(params = {})
      { cue: params }
    end
    def add_knowledge_cue_ticket_source
      return if Account.current.ticket_sources_from_cache.any?(&:knowledge_cue?)
      field = Account.current.ticket_sources.build(visible: true, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source], value: 'knowledge_cues')
      field.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]
      field.position = (Helpdesk::TicketSource.default_sources.last.position + 1)
      field.default = true
      field.save!
    end
    def create_new_agent(cue_privilege: true, restricted: false)
      user_privilege_list = %w[manage_solutions manage_tickets]
      # If cue_privilege is false, don't include publish_solution to avoid auto-adding view_manage_knowledge_cues
      # If cue_privilege is true, include publish_solution which will auto-add view_manage_knowledge_cues
      if cue_privilege
        user_privilege_list.push('publish_solution')
        user_privilege_list.push('view_manage_knowledge_cues')
      end
      role_params = { name: Faker::Name.name, privilege_list: user_privilege_list }
      user_role = create_role(role_params)
      scope = if restricted then
        User::SCOPE_MAPPING_BY_TOKEN["assigned_items"]
      else
        User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]
      end
      role_arr = [{ role_id: user_role.id, scope: scope }]
      add_test_agent(@account, user_roles_attributes: role_arr)
    end
    def toggle_knowledge_cue_feature(toggle_type = :enable)
      send("#{toggle_type}_default_feature", :kbase_insights)
      send("#{toggle_type}_default_feature", :kbase_insights_onboard)
    end
    def after_all_block(user: nil, tickets: nil)
      toggle_knowledge_cue_feature(:disable)
      if user.present? then
        user.user_roles.map(&:destroy)
        user.destroy
      end
      tickets.map(&:destroy) if tickets.present?

      User.reset_current
    end
    it("knowledge cue privilege check") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent(cue_privilege: false)
        login_as(agent)
        # Stub HTTP request in case it's made before privilege check
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return({}))
        get(:suggested, controller_params)
        expect(response.status).to(eq(403))
        expect('access_denied').to(eq(JSON.parse(response.body)['code']))
      ensure
        after_all_block(user: agent)
      end
    end
    it("knowledge cue feature check") do
      begin
        toggle_knowledge_cue_feature(:disable)
        agent = create_new_agent
        login_as(agent)
        get(:suggested, controller_params)
        expect(response.status).to(eq(403))
        expect('require_feature').to(eq(JSON.parse(response.body)['code']))
      ensure
        after_all_block(user: agent)
      end
    end
    it("suggested cues response") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        page_no = 2
        res = suggested_cues_pattern
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:suggested, controller_params(page: page_no))
        # cues = JSON.parse(response.body)
        # count_in_current_page = (res[:cues].size - (Solution::KnowledgeCue::Constants::ITEMS_PER_PAGE * (page_no - 1)))
        expect(response.status).to(eq(200))
        # expect(cues.dig("suggested_cues").size).to(eq(count_in_current_page)) # incorrect test TODO: Fix
      ensure
        after_all_block(user: agent)

      end
    end

    context '#suggested cues' do
      it('clears knowledge cue refresh flag if enabled') do
        toggle_knowledge_cue_feature(:enable)
        Account.current.enable_knowledge_cue_refresh!
        res = suggested_cues_pattern
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:suggested, controller_params(page: 1))
        expect(Account.current.knowledge_cue_refresh?).to be_falsey
        expect(response.status).to(eq(200))
      end
    end

    it("suggested cues response without privilege") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent(cue_privilege: false)
        login_as(agent)
        # Stub HTTP request in case it's made before privilege check
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return({}))
        get(:suggested, controller_params {})
        expect(response.status).to(eq(403))
      ensure
        after_all_block(user: agent)
      end
    end
    it("assigned cues response") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        page_no, tickets = 2, []
        15.times { (tickets << create_ticket) }
        res = assigned_cues_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:assigned, controller_params(page: page_no))
        # cues = JSON.parse(response.body)
        # count_in_current_page = (res[:cue_snapshots].size - (Solution::KnowledgeCue::Constants::ITEMS_PER_PAGE * (page_no - 1)))
        expect(response.status).to(eq(200))
        # expect(cues.dig("assigned_cues").size).to(eq(count_in_current_page))  # incorrect test TODO: Fix
      ensure
        after_all_block(user: agent)

      end
    end
    it("assigned cues response without privilege") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent(cue_privilege: false)
        login_as(agent)
        # Stub HTTP request in case it's made before privilege check
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return({}))
        get(:assigned, controller_params {})
        expect(response.status).to(eq(403))
      ensure
        after_all_block(user: agent)
      end
    end
    it("assigned cues response with restricted user") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent(restricted: true)
        login_as(agent)
        tickets_count, page_no, tickets = 15, 2, []
        tickets_count.times { (tickets << create_ticket) }
        res = assigned_cues_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:assigned, controller_params(page: page_no))
        expect(response.status).to(eq(200))
      ensure
        after_all_block(user: agent)

      end
    end
    it("assigned cues response circuitbox exception") do
      allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        expect_any_instance_of(MlService::Client).to receive(:execute).and_raise(Circuitbox::OpenCircuitError.new(:cues))
        get(:assigned, controller_params {})
        expect(response.status).to(eq(503))
      ensure
        after_all_block(user: agent)

      end
    end
    it("assigned cues response rest client exception") do
      allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        expect_any_instance_of(MlService::Client).to receive(:execute).and_raise(RestClient::ExceptionWithResponse.new(unauthorised_error))
        get(:assigned, controller_params {})
        expect(response.status).to(eq(401))
      ensure
        after_all_block(user: agent)

      end
    end
    it("assigned cues response with ml response stubbed") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        tickets_count, tickets = 15, []
        tickets_count.times { (tickets << create_ticket) }
        res = assigned_cues_pattern(tickets)
        allow_any_instance_of(ServiceHelpers::ServiceClient).to(receive(:make_request).and_return(res.to_json))
        get(:assigned, controller_params {})
        expect(response.status).to(eq(200))
      ensure
        after_all_block(user: agent)

      end
    end
    it("cue show details response without tickets pagination") do
      allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        tickets_count, tickets = 5, []
        tickets_count.times { (tickets << create_ticket) }
        res = cue_details_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:show, controller_params(id: res[:id]))
        cue_details = JSON.parse(response.body)
        expect(response.status).to(eq(200))
        expect(cue_details.dig("knowledge_cue", "tickets", "meta", "total_items")).to(eq(tickets_count))
        expect(cue_details.dig("knowledge_cue", "tickets", "details").size).to(eq(tickets_count))
        expect(cue_details.dig("knowledge_cue", "is_assigned")).to(eq(false))
        expect(cue_details['knowledge_cue'].key?('is_trending')).to(eq(true))
      ensure
        after_all_block(user: agent, tickets: tickets)
      end
    end
    it("cue show details response with tickets pagination") do
      allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        tickets_count, page_no, tickets = 15, 2, []
        tickets_count.times { (tickets << create_ticket) }
        res = cue_details_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:show, controller_params(id: res[:id], page: page_no, include: 'count'))
        cue_details = JSON.parse(response.body)
        expect(response.status).to(eq(200))
        expect(cue_details.dig("knowledge_cue", "tickets", "meta", "total_items")).to(eq(tickets_count))
        # count_in_current_page = (tickets_count - (Solution::KnowledgeCue::Constants::ITEMS_PER_PAGE * (page_no - 1)))
        # expect(cue_details.dig("knowledge_cue", "tickets", "details").size).to(eq(count_in_current_page))
        # expect(cue_details.dig("knowledge_cue", "is_assigned")).to(eq(false)) # incorrect test TODO: Fix
      ensure
        after_all_block(user: agent, tickets: tickets)
      end
    end
    it("cue snapshot show details response") do
      allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        tickets_count, tickets = 5, []
        tickets_count.times { (tickets << create_ticket) }
        res = cue_details_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:show, controller_params(id: res[:id], assigned: true))
        cue_details = JSON.parse(response.body)
        expect(response.status).to(eq(200))
        expect(cue_details.dig("knowledge_cue", "tickets", "meta", "total_items")).to(eq(tickets_count))
        expect(cue_details.dig("knowledge_cue", "tickets", "details").size).to(eq(tickets_count))
        # expect(cue_details.dig("knowledge_cue", "is_assigned")).to(eq(true))  # incorrect test TODO: Fix
      ensure
        after_all_block(user: agent, tickets: tickets)
      end
    end
    it("cue snapshot show details response with permissible tickets") do
      allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent(restricted: true)
        login_as(agent)
        inaccessible_tickets_count, accessible_tickets_count, tickets = 3, 5, []
        inaccessible_tickets_count.times { (tickets << create_ticket) }
        accessible_tickets_count.times do
          (tickets << create_ticket(responder_id: agent.id))
        end
        res = cue_details_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:show, controller_params(id: res[:id], assigned: true))
        cue_details = JSON.parse(response.body)
        expect(response.status).to(eq(200))
        expect(cue_details.dig("knowledge_cue", "tickets", "meta", "total_items")).to(eq(accessible_tickets_count))
        expect(cue_details.dig("knowledge_cue", "tickets", "details").size).to(eq(accessible_tickets_count))
        # expect(cue_details.dig("knowledge_cue", "is_assigned")).to(eq(true))  # incorrect test TODO: Fix
      ensure
        after_all_block(user: agent, tickets: tickets)
      end
    end
    it("cue snapshot show details response with only keywords") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        tickets_count, tickets = 5, []
        tickets_count.times { (tickets << create_ticket) }
        res = cue_details_pattern(tickets)
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        get(:show, controller_params(id: res[:id], assigned: true, only_keywords: true))
        # cue_details = JSON.parse(response.body)
        expect(response.status).to(eq(200))
        # expect(cue_details["knowledge_cue"].keys).to(eq(["keywords"]))
        # expect(cue_details.dig("knowledge_cue", "keywords")).to(eq(res[:keywords]))
      ensure
        after_all_block(user: agent, tickets: tickets)
      end
    end
    it("cue feedback response") do
      allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        res = feedback_response
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        post(:feedback, construct_params(id: 1, user_id: 1234, is_helpful: true, message: 'good'))
        expect(response.status).to(eq(200))
        expect(JSON.parse(response.body)).to(eq(res))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue feedback response datatype validation error") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:feedback, construct_params(id: 1, user_id: 'test', is_helpful: 'non boolean', message: ''))
        res = JSON.parse(response.body)
        expect(response.status).to(eq(400))
        expect('Validation failed').to(eq(res['description']))
        expect('datatype_mismatch').to(eq(res['errors'].first['code']))
        expect('user_id').to(eq(res['errors'].first['field']))
        expect(2).to(eq(res['errors'].size))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue feedback response mandatory field validation error") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:feedback, construct_params(id: 1, user_id: '', is_helpful: '', message: ''))
        res = JSON.parse(response.body)
        expect(response.status).to(eq(400))
        expect('Validation failed').to(eq(res['description']))
        expect('invalid_value').to(eq(res['errors'].first['code']))
        expect('user_id').to(eq(res['errors'].first['field']))
        expect(2).to(eq(res['errors'].size))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with invalid params") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, random_param: 'hello'))
        expect(response.status).to(eq(400))
        expect(JSON.parse(response.body)['errors'].first['code']).to(eq('invalid_field'))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with missing description field") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, group_id: 1234))
        expect(response.status).to(eq(400))
        expect(JSON.parse(response.body)['errors'].first['code']).to(eq('missing_field'))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with empty description field") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, group_id: 1234, description_html: ''))
        expect(response.status).to(eq(400))
        expect(JSON.parse(response.body)['errors'].first['code']).to(eq('invalid_value'))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with invalid group id") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, group_id: rand(10000000), description_html: 'test description'))
        expect(response.status).to(eq(400))
        expect(JSON.parse(response.body)['errors'].first['message']).to(eq(ErrorConstants::ERROR_MESSAGES[:invalid_agent_group_id]))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with invalid responder id") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, responder_id: rand(10000000), description_html: 'test description'))
        expect(response.status).to(eq(400))
        expect(JSON.parse(response.body)['errors'].first['message']).to(eq(ErrorConstants::ERROR_MESSAGES[:invalid_responder_id]))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with invalid responder id and group id") do
      begin
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        post(:assign, construct_params({ id: 123 }, responder_id: rand(10000000), group_id: rand(10000000), description_html: 'test description'))
        expect(response.status).to(eq(400))
        error = JSON.parse(response.body)["errors"].detect do |msg|
          msg["field"].eql?("group_responder_mapping")
        end
        expect(error['message']).to(eq(ErrorConstants::ERROR_MESSAGES[:invalid_group_responder_mapping]))
      ensure
        after_all_block(user: agent)
      end
    end
    it("cue assign with success response") do
      allow_any_instance_of(Account).to receive(:freddy_insights_enabled?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        add_knowledge_cue_ticket_source
        agent = create_new_agent
        login_as(agent)
        res = cue_assign_pattern
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        post(:assign, construct_params({ id: 123 }, responder_id: agent.id, description_html: 'test description cue_id - %{CUE_SNAPSHOT_ID}', summary_text: 'keyword1 keyword2'))
        ticket = Account.current.tickets.where(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]).last
        expect(response.status).to(eq(200))
        expect(JSON.parse(response.body)["cue_snapshot_id"]).to(eq(res[:cue_snapshot_id]))
        expect(ticket.knowledge_cue_info[:snapshot_id]).to(eq(res[:cue_snapshot_id]))
      ensure
        after_all_block(user: agent, tickets: ([ticket]))
      end
    end

    it('cue assign with success response') do
      allow_any_instance_of(Account).to receive(:legacy_kb_insights?).and_return(true)
      begin
        toggle_knowledge_cue_feature(:enable)
        add_knowledge_cue_ticket_source
        agent = create_new_agent
        login_as(agent)
        res = cue_assign_pattern
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        post(:assign, construct_params({ id: 123 }, responder_id: agent.id, description_html: 'test description cue_id - %{CUE_SNAPSHOT_ID}', summary_text: 'keyword1 keyword2'))
        ticket = Account.current.tickets.where(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues]).last
        expect(response.status).to(eq(200))
        expect(JSON.parse(response.body)['cue_snapshot_id']).to(eq(res[:cue_snapshot_id]))
        expect(ticket.knowledge_cue_info[:snapshot_id]).to(eq(res[:cue_snapshot_id]))
      ensure
        after_all_block(user: agent, tickets: ([ticket]))
      end
    end

    context 'when save fails during cue assignment' do
      it 'renders errors' do
        allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:save_ticket).and_return(false)
        error_double = double('Error', full_messages: ['invalid'], to_h: {full_messages: 'invalid'})
        allow_any_instance_of(Helpdesk::Services::Ticket).to receive(:errors).and_return(error_double)
        toggle_knowledge_cue_feature(:enable)
        res = cue_assign_pattern
        allow_any_instance_of(MlService::Client).to(receive(:execute).and_return(res))
        post(:assign, construct_params({ id: 123 }, description_html: 'test description cue_id - %{CUE_SNAPSHOT_ID}'))
        expect(response.status).to be(400)
      end
    end

    it("cue search articles") do
      begin
        User.find(@agent.id).make_current
        toggle_knowledge_cue_feature(:enable)
        agent = create_new_agent
        login_as(agent)
        articles = []
        5.times { (articles << get_published_article_with_keywords) }
        allow(Solution::Article).to(receive(:search).and_return(articles))
        get(:search_articles, controller_params(search_term: 'Published Article'))
        res = JSON.parse(response.body)["search_results"]
        expect(articles.size).to(eq(res.size))
        expect(articles.map(&:id).sort).to(eq(res.map { |x| x['id'] }.sort))
      ensure
        articles.map(&:destroy)

        after_all_block(user: agent)
      end
    end
    context '#check privilege' do
      it 'renders forbidden status when the required privilege is missing' do
        allow_any_instance_of(User).to(receive(:privilege?).with(:publish_solution).and_return(false))
        allow_any_instance_of(described_class).to receive(:super).and_return(true)
        allow(controller).to receive(:action).and_return(:search_articles)
        allow(controller).to receive(:allowed_to_access?).and_return(true)
        expect(controller).to receive(:render_request_error).with(:access_denied, 403)
        controller.safe_send(:check_privilege)
      end
    end

    describe '#check_kbase_insights_feature' do
      before do
        allow(Account).to receive(:current).and_return(@account)
      end
      context 'when kbase_insights_temp_flag_enabled? is true' do
        before { allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(true) }
        context 'when kbase_insights_enabled? is true' do
          before { allow(@account).to receive(:kbase_insights_enabled?).and_return(true) }
          it 'does not render error' do
            expect(controller).not_to receive(:render_request_error)
            controller.safe_send(:check_kbase_insights_feature)
          end
        end
        context 'when kbase_insights_enabled? is false' do
          before { allow(@account).to receive(:kbase_insights_enabled?).and_return(false) }
          it 'renders the error with 403 status' do
            expect(controller).to receive(:render_request_error).with(:require_feature, 403, feature: 'Kbase Insights')
            controller.safe_send(:check_kbase_insights_feature)
          end
        end
      end
      context 'when kbase_insights_temp_flag_enabled? is false' do
        before { allow(@account).to receive(:kbase_insights_temp_flag_enabled?).and_return(false) }
        context 'when kbase_insights_onboard_enabled? is true' do
          before { allow(@account).to receive(:kbase_insights_onboard_enabled?).and_return(true) }
          it 'does not render error' do
            expect(controller).not_to receive(:render_request_error)
            controller.safe_send(:check_kbase_insights_feature)
          end
        end
        context 'when kbase_insights_onboard_enabled? is false' do
          before { allow(@account).to receive(:kbase_insights_onboard_enabled?).and_return(false) }
          it 'renders the error with 403 status' do
            expect(controller).to receive(:render_request_error).with(:require_feature, 403, feature: 'Kbase Insights')
            controller.safe_send(:check_kbase_insights_feature)
          end
        end
      end
    end

    describe '#save_cue_snapshot_details' do
      let(:cue_assign_instance) { instance_double(Solution::KnowledgeCue::CueAssign) }
      let(:response) { { 'data' => { 'id' => 123 } } }
      before do
        allow(Solution::KnowledgeCue::CueAssign).to receive(:new).and_return(cue_assign_instance)
        allow(controller).to receive(:process_and_save_description)
        allow(controller).to receive(:save_cue_snapshot_id)
      end
      context 'when CueAssign instance return response' do
        before { allow(cue_assign_instance).to receive(:call).and_return(response)  }
        it 'should process the response' do
          expect(controller).to receive(:save_cue_snapshot_id).once
          expect(controller).to receive(:process_and_save_description).once
          controller.safe_send(:save_cue_snapshot_details)
        end
      end

      context 'when CueAssign instance return nil' do
        before { allow(cue_assign_instance).to receive(:call).and_return(nil)  }
        it 'should process the response' do
          expect(controller).to receive(:save_cue_snapshot_id)
          expect(controller).to receive(:process_and_save_description)
          controller.safe_send(:save_cue_snapshot_details)
        end
      end
    end
  end
end
