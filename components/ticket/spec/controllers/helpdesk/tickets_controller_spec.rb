require_relative '../../spec_helper'
require 'sidekiq/testing'
require './components/ams/spec/helpers/ams/configs_helper'

RSpec.describe Helpdesk::TicketsController do
  include TicketHelper
  include TicketTemplateHelper
  include GroupHelper
  include RolesHelper
  include AttachmentHelper
  include S3Helper
  include ConfigHelper
  include MobileHelper
  include WfFilterHelper
  include NoteHelper
  include SolutionsHelper
  include CentralMethodsHelper
  include AutomationsHelper
  include Cmdb::AdUserHelper
  include SurveysHelper
  include Itil::ItilModuleHelper
  include Ams::ConfigsHelper
  include Catalog::ItemHelper
  include Itil::ApprovalHelper
  include WorkflowsHelper
  include Ticket::TicketFieldsSpecHelper
  include Redis::TicketsRedis
  include Redis::RedisKeys
  include Itil::BoLegoHelper
  include Ticket::ArchivalHelper
  include Itil::ProblemHelper
  include Itil::ItilModuleHelper
  include Itil::ModulesAssociationHelper
  include Ticket::PostIncidentReportHelper
  include WorkspaceHelper
  include TestCaseMethods
  include WorkspacesHelper
  include BusinessRuleHelper

  setup :activate_authlogic
  include EmailConfigsHelper

  before_all do
    @account = Account.fetch_by_id(@account.id).make_current
    @account.clear_account_additional_settings_from_cache
    @account.ticket_fields.custom_content_fields.destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    Sidekiq::Testing.inline! do
      @test_ticket = create_ticket({ status: 2 }, create_group(@account, { name:  "Tickets"}))
    end
    @group = @account.groups.first
    create_sample_tkt_templates # For ticket templates
    $redis_tickets.keys("HELPDESK_TICKET_FILTERS*").each {|key| $redis_tickets.del(key)}
    $redis_tickets.keys("HELPDESK_TICKET_ADJACENTS*").each {|key| $redis_tickets.del(key)}
    @group_role = create_ticket_group_role
    group_role_arr = [{ role_id: @group_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
    @group_agent = add_test_agent(@account, {user_roles_attributes: group_role_arr, group_id: @group.id})
    @restricted_role = create_ticket_restricted_role
    restricted_role_arr = [{ role_id: @restricted_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
    @restricted_agent = add_test_agent(@account, {user_roles_attributes: restricted_role_arr})

    no_edit_params = { :name => "Tkt_role_without_edit #{(Time.now.to_f*1000).to_i}",
        :privilege_list => ["manage_tickets"] , :modules_scope => {"tickets_scope"=>"2"} }
    @role_without_edit = create_role(no_edit_params)
    @no_edit_tkt_agent = add_test_agent(@account,{role: @role_without_edit.id})
  end

  before do
    @account.reload
    @agent.reload
    @test_ticket.reload
    @group.reload
    @group_agent.reload
    @restricted_role.reload
    @restricted_agent.reload
    @role_without_edit.reload
    @no_edit_tkt_agent.reload
    log_in(@agent)
    stub_s3_writes
    stub_attachment_virus_check
  end

   #Agent Deactivation - Test Cases
  describe "Agent Deactivation" do

    it "should fail ticket creation if assigning it to deactivated agent" do
      #creating deactivated agent
      user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id}) # it create a agent and returns the user object
      user.deleted = true
      user.save
      post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "Test Ticket - Agent Deactivation",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                         :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                         :priority => "1",
                                         :responder_id => user.id.to_s,
                                         :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                        } }
      expect(response.body).to include("Responder #{I18n.t("js_translations.deactivation.agent_msg")}")
    end

    it "Responder of ticket should be nil if ticket is reopen and assigned it to deactivated agent" do
      user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::CLOSED, responder_id: user.id})
      #Now making ticket responder as deactive agent
      user.deleted = true
      user.save
      expect(ticket.responder_id).to be_eql(user.id)
      #Now reopening ticket
      ticket.reload
      ticket.status = ::Ticket::TicketField::TicketStatus::OPEN
      ticket.save
      expect(ticket.responder_id).to be_eql(nil)
      user.destroy
    end

    it "Responder name of the ticket should be name with deactivated sign" do
      user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::CLOSED, responder_id: user.id})
      user.deleted = true
      user.save
      ticket.reload
      expect(ticket.responder.deactivated_name).to be_eql("#{ticket.responder.name} (#{I18n.t("js_translations.deactivation.deactivated")})")
    end

  end

  describe 'Business Rules Error Cases' do
    def create_business_rule(opts = {})
      business_rule = FactoryBot.build(:business_rule, opts)
      business_rule.save(validate: false)
    end

    before_all do
      @account.features.business_rules.create unless @account.features.business_rules?
      @ticket_owner = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      @scenario = create_scn_automation_rule(account_id: @account.id,
                                              accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all] },
                                              action_data: [{ name: 'priority', value: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] }]
                                            )
      @biz_rule_ticket = create_ticket(requester_id: @ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
      @scenario_ticket = create_ticket({ requester_id: @ticket_owner.id, status: ::Ticket::TicketField::TicketStatus::OPEN })
    end

    before do
      @account.reload
      @account.business_rules.destroy_all
      @ticket_owner.reload
      @scenario.reload
      @biz_rule_ticket.reload
      @scenario_ticket.reload
      rule_data = {'action_data': { 'action': [{'name': ['priority'], 'property': 'disable'}]}, 'condition_data': {'all': [{'name': 'email', 'value': @ticket_owner.email, 'operator': 'is', 'evaluate_on': 'current_user' }]}}
      biz_rule_opts = { form_type: BusinessRules::Constants::FORM_TYPE[:edit_form], rule_type: BusinessRules::Constants::RULE_TYPE[:both], flags: 13, rule_data: rule_data, state: BusinessRules::Constants::STATE[:active] }
      create_business_rule(biz_rule_opts)
      log_in(@ticket_owner)
    end

    context 'Common Errors' do

    end

    context 'Scenario Automation Business Rule errors' do

    end

    context 'Close multiple tickets - Business Rules error' do
      before(:each) do
        @account.reload
        @account.business_rules.destroy_all
        rule_data = { 'action_data': { 'action': [{'name': ['category'], 'property': 'mandate'}]}, 'condition_data': {'all': nil} }
        create_business_rule({rule_data: rule_data, flags: 13, state: BusinessRules::Constants::STATE[:active]})
      end

      it 'Should not close tickets when business rules is violated' do
          ticket_role = create_role(name: Faker::Name.name, privilege_list: %w[manage_tickets edit_ticket_properties])
          primary_ws =  Workspace.primary_workspace
           ws_info = {
             workspace_info: [
               { workspace_id: primary_ws.display_id, observer_of: [], name: Faker::Name.name, active: 1, role_ids: [ticket_role.id], roles: [{ role_id: ticket_role.id }] }
             ]
           }
           restricted_agent = add_test_agent(@account, ws_info)
          bulk_ticket1 = create_ticket(requester_id: restricted_agent.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
          bulk_ticket2 = create_ticket(requester_id: restricted_agent.id, status: ::Ticket::TicketField::TicketStatus::PENDING)
          log_in(restricted_agent)
          put :close_multiple, params: { id: 'multiple',
                                 ids: ["#{bulk_ticket1.display_id}", "#{bulk_ticket2.display_id}"] }
          expect(flash[:bulk_failed_items_hash][:invalid_business_rules_tkts]).to eq([bulk_ticket1.display_id, bulk_ticket2.display_id])
      end
    end
  end

  # end

  describe 'Asset association privilege cases' do

    context 'on ticket creation' do

      [:json, :nmobile].each do |resp_format|

        it "should render error response for #{resp_format} format if agent does not have view_ci privilege" do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:view_ci).and_return(false)

          post :create, params: { helpdesk_ticket: {email: User.current.email,
                                       subject: "New Ticket #{Time.now.to_i}",
                                       ticket_type: SpecConstants::QUESTION,
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::OPEN,
                                       priority: '1',
                                       ticket_body_attributes: {'description_html' => '<p>Testing</p>'},
                                       cmdb_requests_attributes: {item_ids: '1,2'}
                                      }
                          }, format: resp_format

          expect(response.body).to include(I18n.t('validation.attach_ci_permission_denied'))
        end

        it "should create a ticket without error for #{resp_format} format if payload does not contains cmdb_requests_attributes and agent does not have view_ci privilege" do
          allow_any_instance_of(User).to receive(:privilege?).and_call_original
          allow_any_instance_of(User).to receive(:privilege?).with(:view_ci).and_return(false)
          time_now = Time.now.to_i
          post :create, params: { helpdesk_ticket: {email: User.current.email,
                                       subject: "New Ticket #{time_now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::OPEN,
                                       priority: '1',
                                       ticket_body_attributes: {'description_html' => '<p>Testing</p>'},
                                      }
                          }, format: resp_format

          ticket = @account.tickets.find_by(subject: "New Ticket #{time_now}")
          expect(ticket).not_to be_nil
        end

      end

    end

  end

  #Closure Rules

  describe "closure rules" do

    before_all do
      Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all

      @agent.ticket_ui_preference = TicketConstants::CARD_VIEW
      @agent.save!(validate: false)
    end

    before do
      @account.reload
      @agent.reload
      stub_request(:delete, /https:\/\/scheduler-staging.freshworksapi.com\/schedules\/*/)
        .to_return(status: 200, body: "", headers: {})
    end

    it "should not close ticket if child tickets are not closed" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      child_tkt = create_ticket({
                    :requester_id => @agent.id,
                    :subject => "#{parent_tkt.subject}_child_tkt",
                    :status => ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt.save
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', :human_name => "ticket".humanize.downcase))
    end

    it "should close ticket if child tickets are closed" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      child_tkt = create_ticket({
                    :subject => "#{parent_tkt.subject}_child_tkt",
                    :status => ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt.save
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => child_tkt.display_id
                                      }
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql("The ticket has been updated.")
    end

    it "should not close ticket if associated tasks are not completed" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_incompleted_tasks"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt.display_id })
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', :human_name => "ticket".humanize.downcase))
    end

    it "should close ticket if associated tasks are completed" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_incompleted_tasks"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt.display_id })
      parent_tkt.reload
      parent_tkt.itil_tasks.each do |t|
        t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        t.save
      end
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql("The ticket has been updated.")
    end

    it "should not close ticket if ticket doesnt have time entry" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', :human_name => "ticket".humanize.downcase))
    end

    it "should close ticket if ticket has time entry" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket
      time_sheet = create_test_time_entry({}, parent_tkt)
      put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::CLOSED },
                                       :id => parent_tkt.display_id
                                      }
      closure_rules.destroy
      expect(flash[:notice]).to be_eql("The ticket has been updated.")
    end

    it "should not close tickets if closure rules are not satisfied " do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker", "check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})

      parent_tkt1 = create_ticket({ :status => 2 })
      child_tkt = create_ticket({
                    :subject => "#{parent_tkt1.subject}_child_tkt",
                    :status => ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt1.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt1.save

      parent_tkt2 = create_ticket({ :status => 2 })
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt2.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt2.display_id })

      pre_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
      put :close_multiple, params: { :id => "multiple",
                     :ids => ["#{parent_tkt1.display_id}","#{parent_tkt2.display_id}"]}
      post_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
      closure_rules.destroy
      expect(post_closed_tickets_length).to eq(pre_closed_tickets_length)
    end

    it "should give Some 4xx Response in V1 ticket update API instead of 500 if invalid params are passed  " do
      ticket = create_ticket({ helpdesk_ticket: { email: Faker::Internet.email,
        requester_id: "",
        subject: "New Ticket",
        ticket_type: SpecConstants::QUESTION,
        source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
        status:  ::Ticket::TicketField::TicketStatus::OPEN,
        priority: "1",
        group_id: "",
        responder_id: "",
        ticket_body_attributes: {"description_html" => "<p>Testing</p>"}
       } })
       put :update, params: { id: ticket.display_id,
         custom_fields: {
          requester_type: "Student",
          student_id: 123
        }
        } , format: :json

      response.status.should eql(400)
      ticket&.destroy
    end

    it "should close tickets if closure rules are satisfied" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker", "check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})

      parent_tkt1 = create_ticket({ :status => 2 })
      time_sheet1 = create_test_time_entry({}, parent_tkt1)
      child_tkt = create_ticket({
                    :subject => "#{parent_tkt1.subject}_child_tkt",
                    :status => ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt1.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      time_sheet_child = create_test_time_entry({}, child_tkt)
      parent_tkt1.save
      put :update_ticket_properties, params: { helpdesk_ticket: {
        status: ::Ticket::TicketField::TicketStatus::CLOSED
        }, id: child_tkt.display_id
       }
      parent_tkt2 = create_ticket({ :status => 2 })
      time_sheet2 = create_test_time_entry({}, parent_tkt2)
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt2.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt2.display_id })
      parent_tkt1.itil_tasks.each do |t|
        t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        t.save
      end
      parent_tkt2.itil_tasks.each do |t|
        t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        t.save
      end
      pre_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
      put :close_multiple, params: { :id => "multiple",
        :ids => ["#{parent_tkt1.display_id}","#{parent_tkt2.display_id}"]}
      closure_rules.destroy
      post_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
      expect(post_closed_tickets_length).to be > (pre_closed_tickets_length)
    end

    it "should execute a scenario regardless of closure rules" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker", "check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule({ :account_id => @account.id,
                                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], :user_ids=>[@agent.id]},
                                        :action_data => [{:name=> "status", :value=>"5"}]
                                      })
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      closure_rules.destroy
      @account.tickets.find(scenario_ticket.id).status.should be_eql(5)
    end

    it 'should update ticket but not validate business rule while executing scenarios ' do
      allow(controller).to receive(:convert_scenario_actions_to_param).and_return(nil)
      expect(controller).not_to receive(:validate_business_rules)
      scenario_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule({ account_id: @account.id,
                                        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_ids: [@agent.id] },
                                        action_data: [{ name: 'status', value: '5' }]
                                      })
      put :execute_scenario, format: :json, params: { scenario_id: scenario.id, id: scenario_ticket.display_id }
      assert_response 200
      @account.tickets.find(scenario_ticket.id).status.should be_eql(5)
    end

    it 'should validate business rule and throw error if item is not matched' do
      scenario_ticket = create_ticket
      allow(scenario_ticket).to receive(:set_bh_policy).and_return(nil)
      scenario_ticket.priority = nil
      scenario_ticket.save(validate: false)
      br_create_options = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, module_type: 1, form_type: 2, flags: 13, rule_data: ({ form_type: 2, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: (['priority']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }) }
      create_business_rule(br_create_options)
      scenario = create_scn_automation_rule({ account_id: @account.id,
                                        accessible_attributes: { access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], user_ids: [@agent.id] },
                                        action_data: [{ name: 'status', value: '5' }]
                                      })
      put :execute_scenario, format: :json, params: { scenario_id: scenario.id, id: scenario_ticket.display_id }
      assert_response 200
      expect(JSON.parse(response.body)['success']).to be_falsey
      expect(JSON.parse(response.body)['success_message']).to eq('Business Rules Violated - Priority is required')
    end

    it "should not close ticket if closure rules are not satisfied " do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker", "check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})

      parent_tkt = create_ticket({ :status => 2 })
      child_tkt = create_ticket({
                    :subject => "#{parent_tkt.subject}_child_tkt",
                    :status => ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt.save
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt.display_id })

      post :close, params: { id: parent_tkt.display_id }, format: :html
      flash[:no_fade_error].should =~ /All child tickets should be Closed/
      closure_rules.destroy
      flash[:error].should be_eql(I18n.t("helpdesk.flash.closing_the_ticket_failed"))
    end

    it "should close ticket if closure rules are satisfied " do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker", "check_ticket_incompleted_tasks"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      parent_tkt = create_ticket(status: 2)
      child_tkt = create_ticket(status: 2)
      parent_tkt.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt.save
      time_sheet_child = create_test_time_entry({}, child_tkt)
      post :close, params: { :id => child_tkt.display_id }
      task = create_task({:taskable_type => 'Helpdesk::Ticket', :taskable_id => parent_tkt.id,
      :status => Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], :taskable_display_id => parent_tkt.display_id })
      parent_tkt.itil_tasks.each do |t|
        t[:status] = Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed]
        t.save
      end
      time_sheet = create_test_time_entry({}, parent_tkt)
      post :close, params: { :id => parent_tkt.display_id }
      closure_rules.destroy
      @account.tickets.find_by(id: parent_tkt.id).status.should be_eql(5)
    end

    it "should not quick-assign status and close the ticket if closures rules are not satisfied" do
      closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ["check_ticket_time_tracker"], resolved: []}, service_request: {closed: [], resolved: []}}}})
      parent_tkt = create_ticket
      patch :quick_assign, params: { assign: "status", value: 5, id: parent_tkt.display_id }
      closure_rules.destroy
      response.body.should include("\"success\":false")
    end

    it "should quick-assign status and close the ticket if closures rules are satisfied" do
      closure_rules = create_ticket_config({config: {ticket: {incident: {closed: ["check_ticket_time_tracker"], resolved: []}, service_request: {closed: [], resolved: []}}}})
      parent_tkt = create_ticket
      create_test_time_entry({}, parent_tkt)
      patch :quick_assign, params: { assign: "status", value: 5, id: parent_tkt.display_id }
      closure_rules.destroy
      response.body.should include("\"success\":true")
      @account.tickets.find(parent_tkt.id).status.should be_eql(5)
    end

    it "should not create a new ticket in closed status if closure rules are not satisfied" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_time_tracker"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "New Ticket #{now}",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                         :status => ::Ticket::TicketField::TicketStatus::CLOSED,
                                         :priority => "1",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                        } }, format: :json
      closure_rules.destroy
      @account.tickets.find_by(subject: "New Ticket #{now}").should_not be_an_instance_of(Helpdesk::Ticket)
    end

    it "should create a new ticket in closed status if there are no closure rules or clolsure rules are satisfied" do
      closure_rules = create_ticket_config({:config => {:ticket=>{:incident=>{:closed=>["check_ticket_incompleted_tasks", "check_child_tickets_closed_or_resolved"], :resolved=>[]}, :service_request=>{:closed=>[], :resolved=>[]}}}})
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "New Ticket #{now}",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                         :status => ::Ticket::TicketField::TicketStatus::CLOSED,
                                         :priority => "1",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                        }}
      closure_rules.destroy
      @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    end

    context 'Major incident ticket closure rules' do

      it "should not resolve major incident ticket if resolution note is not added" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: [], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket({resolution: false, ticket_type: TicketConstants::MAJOR_INCIDENT})
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:major_incident?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "ticket".humanize.downcase))
        expect(flash["no_fade_error"]).to include("Resolution note should be added")
      end

      it "should resolve major incident ticket if resolution note is added" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: [], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, responder_id: @agent.id, resolution_notes: 'Resolution notes')
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:status_changed?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql("The ticket has been updated.")
        expect(flash["no_fade_error"]).to be_nil
      end

      it "should not close major incident ticket if post incident report is not present" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: ["check_post_incident_report_is_published"], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:major_incident?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "ticket".humanize.downcase))
        expect(flash["no_fade_error"]).to include("post incident report should be published")
      end

      it "should not close major incident ticket if post incident report is present and not in published state" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: ["check_post_incident_report_is_published"], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        FactoryBot.create(:post_incident_report, ticket_id: mi_tkt.id, updated_by: @agent.id, workspace_id: mi_tkt.workspace_id, state: :draft)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:major_incident?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "ticket".humanize.downcase))
        expect(flash["no_fade_error"]).to include("post incident report should be published")
      end

      it "should close major incident ticket if post incident report is present and in published state" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: ["check_post_incident_report_is_published"], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        FactoryBot.create(:post_incident_report, ticket_id: mi_tkt.id, updated_by: @agent.id, workspace_id: mi_tkt.workspace_id, state: :published)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:status_changed?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql("The ticket has been updated.")
        expect(flash["no_fade_error"]).to be_nil
      end

      it "should close major incident ticket if post incident report is not present and not in published state when no closure rule applied" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: [], resolved: []}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:status_changed?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql("The ticket has been updated.")
        expect(flash["no_fade_error"]).to be_nil
      end

      it "should not close major incident ticket if resolution note is not added and post incident report is present and not in published state" do
        closure_rules = create_ticket_config({config:                                             {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: %w[check_ticket_resolution check_post_incident_report_is_published], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, responder_id: @agent.id, resolution_notes: 'Resolution notes')
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:major_incident?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', human_name: "ticket".humanize.downcase))
        expect(flash["no_fade_error"]).not_to include("Resolution note should be added")
        expect(flash["no_fade_error"]).to include("post incident report should be published")
      end

      it "should close major incident ticket if resolution note is added and post incident report is present and in published state" do
        closure_rules = create_ticket_config({config: {ticket: {
          incident: {closed: [], resolved: []},
          service_request: {closed: [], resolved: []},
          major_incident: {closed: %w[check_ticket_resolution check_post_incident_report_is_published], resolved: ["check_ticket_resolution"]}
        }}})
        Current::MajorIncident.mim_event!
        mi_tkt = create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, responder_id: @agent.id, resolution_notes: 'Resolution notes')
        allow(CloudAdapter::Storage).to receive(:store)
        allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
        FactoryBot.create(:post_incident_report, ticket_id: mi_tkt.id, updated_by: @agent.id, workspace_id: mi_tkt.workspace_id, state: :published)
        allow_any_instance_of(Helpdesk::Ticket).to(receive(:status_changed?)).and_return(false)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::RESOLVED },
                                                id: mi_tkt.display_id
        }
        closure_rules.destroy
        expect(flash[:notice]).to be_eql("The ticket has been updated.")
        expect(flash["no_fade_error"]).to be_nil
      end
    end
  end

  it "should get user tickets with external id, in json format" do
    user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    user.set_external_id
    user.save
    create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], requester_id: user.id})
    get :user_ticket , params: { external_id: user.external_id, page: 1 }, format: :json
    response.header['Content-Type'].should include 'application/json'
    response.body.should =~ /helpdesk_ticket/
  end

  it "should get empty ticket json with wrong external id" do
    get :user_ticket , params: { :external_id => '1667567576bnhbj', :page => 1 }, format: :json
    response.header['Content-Type'].should include 'application/json'
    response.body.should include "[]"
  end

  it "should get user tickets with external id, in xml format" do
    allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
    user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
    user.set_external_id
    user.save
    create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], requester_id: user.id})
    get :user_ticket , params: { :external_id => user.external_id, :page => 1 }, format: :xml
    response.header['Content-Type'].should include 'application/xml'
    response.body.should =~ /helpdesk-tickets/
  end

  # commenting out as part of bd_logs_for_no_coverage
  # it 'should render empty ticket json if email & external_id is blank' do
  #   get :user_ticket , params: { page: 1 }, format: :json
  #   assert_response 200
  #   response.header['Content-Type'].should include 'application/json'
  #   response.body.should include "[]"
  # end

  it "should go to the index page" do
    get 'index'
    response.should render_template "helpdesk/tickets/index"
    response.body.should =~ /Ticket view/
  end

  it "should go to the ember list page if ember feature is enabled" do
    request.cookies["_itildesk_session"] = true # added this to mock as web request
    get 'index'
    response.body.should =~ %r{\/a\/tickets\">redirected}
  end

  it "should get index value with json format if ember feature is enabled" do
    get 'index', format: :json
    response.header['Content-Type'].should include 'application/json'
  end

  it "should get index value with json format" do
    get 'index' , :format => :json
    response.header['Content-Type'].should include 'application/json'
    response.body.should =~ /category/
  end

  it "should fail to get index value with json format for nil requester" do
    get 'index' , :format => :json,  params: { requester_id: -1 }
    expect(response.body).to include("errors")
  end

  it "should fail to load index for agent without access in json format" do
    allow_any_instance_of(Helpdesk::TicketsController).to receive(:allowed_to_access?).and_return(false)
    get 'index' , format: :json
    expect(response.body).to include "access_denied"
  end

  it "should render errors when loading index if errors are present in json format" do
    controller.instance_variable_set(:@response_errors, {})
    get 'index' , format: :json
    expect(response.body).to include "errors"
  end

  it "should render tickets when fetch mode is recent in nmobile format" do
    get 'index' , format: :nmobile, params: { fetch_mode: "recent",latest_updated_at: Time.now.to_s }
    expect(response.body).to include @test_ticket.subject
  end

  it "should render errors when loading index if errors are present in nmobile format" do
    controller.instance_variable_set(:@response_errors, {})
    get 'index' , format: :nmobile
    expect(response.body).to include "errors"
  end

  it "should get recent tickets with nmobile format" do
    get 'index' , :format => :nmobile , params: { :fetch_mode => "restricted_agent" }
    response.header['Content-Type'].should include 'application/json'
    response.body.should =~ /ticket/
  end

  it "should get tickets for a department" do
    begin
      allow_any_instance_of(Helpdesk::TicketsController).to receive(:card_view?).and_return(true)
      department = create_itil_department
      tkt = create_ticket({department_id: department.id})
      get :index, params: { department_id: department.id }, format: :html
      expect(response).to be_successful
    end
  end

  it "should get latest ticket count" do
    tkt = create_ticket({ :requester_id => @agent.id })
    tkt.subject = tkt.subject + "1"
    tkt.save
    get 'latest_ticket_count' , params: { :latest_updated_at => Date.today }, format: "html"
    expect(response.body.to_i).to be > 0
  end

   it "should fetch a ticket created from portal, in xml format" do
    allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    meta_data = { :user_agent => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                   :referrer => ""}
    note = ticket.notes.build(
        :note_body_attributes => {:body => meta_data.map { |k, v| "#{k}: #{v}" }.join("\n")},
        :private => true,
        :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'],
        :account_id => ticket.account.id,
        :user_id => ticket.requester.id
    )
    note.save_note
    get :show, params: { :id => ticket.display_id }, :format => :xml
    response.header['Content-Type'].should include 'application/xml'
    response.body.should =~ /#{ticket.subject}/
   end

  it 'should get ticket properties with installation apps' do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @office365_app = FactoryBot.build(
      :installed_application,
      application_id: Integrations::Application.find_by(name: 'office365').id,
      account_id: @account.id,
      configs: { inputs: {
        "allow_task" => "1",
        "allow_changes" => "1",
        "allow_project_task" => "1",
        "cab_meetings" => "1",
        "allow_problems" => "1",
        "allow_releases" => "1",
        "allow_tickets" => "1",
        "allow_schedule_meeting" => "1",
        "use_wlm_dates" => "0"
      } }
    )
    @office365_app.save
    ticket_prop1 = create_ticket({ status: 2, cc_emails: ['andrea@freshservice.com'] })
    get :show, params: { id: ticket_prop1.display_id, prop_only: true }
    response.should be_successful
    (response.body.include? "office365_widget").should be true
  end

  it 'should test apply workspace' do
    create_custom_field_ticket("custom_text", :text)
    patch :apply_workspace, params: {
      workspace_id: @account.workspaces.primary_workspace.display_id,
      itil_change: {
        planned_start_date_date: nil
      },
      format: 'js'
    }
    response.should be_successful
    (response.body.include?"text custom_text field\\").should be true
  end

  it 'should test apply workspace with ticket params' do
    create_custom_field_ticket("custom_text", :text)
    patch :apply_workspace, params: {
      workspace_id: @account.workspaces.primary_workspace.display_id,
      email: Faker::Internet.email,
      requester_id: @agent.id,
      subject: 'New Ticket',
      ticket_type: SpecConstants::QUESTION,
      source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
      status: ::Ticket::TicketField::TicketStatus::OPEN,
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
      urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low],
      impact: TicketConstants::IMPACT_TOKEN_BY_KEY[:low],
      group_id: nil,
      responder_id: nil,
      department_id: nil,
      ticket_body_attributes: nil,
      category: nil,
      sub_category: nil,
      item_category: nil,
      custom_field: {},
      format: 'js'
    }
    response.should be_successful
    (response.body.include?"text custom_text field\\").should be true
  end

  it 'should render sidepanel page format' do
    patch :apply_workspace, params: {
      workspace_id: @account.workspaces.primary_workspace.display_id,
      itil_change: {
        planned_start_date_date: nil
      },
      page_format: 'sidepanel',
      format: 'js'
    }
    assert_response 200
    (response.body.include?"ticket-sidePanel").should be true
  end

  it "should load ticket before nullifcation of email config destroy" do
    @account.reload
    @agent.reload
    email_config = create_email_config
    ticket = create_ticket
    ticket.email_config_id = email_config.id
    ticket.save
    email_config.destroy
    get :show, params: { id: ticket.display_id }
    response.status.should eql 200
    ticket.reload.email_config_id.should eql email_config.id
  end

  it 'should fetch a ticket details with archived flag' do
    ticket = create_ticket
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    get :show, params: { id: ticket.display_id }, format: :json
    expect(response).to be_successful
    expect(JSON.parse(response.body)['helpdesk_ticket']['archived']).to be_eql(false)
  end

  it 'should not append archived details in the response' do
    ticket = create_ticket
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
    allow_any_instance_of(Workspace).to receive(:personalized_email_replies_enabled?).and_return(true)
    get :show, params: { id: ticket.display_id }, format: :json
    expect(response.status).to eq(200)
    expect(JSON.parse(response.body)['helpdesk_ticket'].key?('archived')).to be_falsey
  end

  it 'should fetch a archived ticket details' do
    ticket = create_ticket({status: 5})
    stub_archived_lego_record(ticket.id)
    arch_tkt = Account.current.archived_tickets.find_by(ticket_id: ticket.id)
    expect(arch_tkt).should_not be_nil
    get :show, params: { id: ticket.display_id }, format: :json
    expect(response).to be_successful
    expect(JSON.parse(response.body)['helpdesk_ticket']['archived']).to be_eql(true)
  end

  it "should fetch a ticket in nmobile format with custom text field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      Account.current.clear_all_ticket_custom_fields
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => "value_for_custom_text" } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_text = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Text" }["ticket_field"]
      custom_text["label"].should == "Translated Custom Text"
      custom_text["is_default_field"].should == false
  end

  it "should fetch customised urgency values in nmobile" do
    Account.current.reload
      ticket_field = @account.ticket_fields.find_by(field_type: "default_urgency")
      ticket_field.update(field_options: { agent_choices: [{ option_id: 1, value: "Urgency Agent Low" }]})
      @account.clear_ticket_fields_from_cache
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, urgency: "1" }, @group)
      Account.current.clear_ticket_fields_from_cache
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      result = [["Urgency Agent Low", 1], ["Medium", 2], ["High", 3]]
      expect(tkt.find { |h| h["ticket_field"]["field_name"] == "urgency" }["ticket_field"]["choices"]).to be_eql(result)
  end

  it "should fetch customised impact values in nmobile" do
    Account.current.reload
      ticket_field = @account.ticket_fields.find_by(field_type: "default_impact")
      ticket_field.update(field_options: { agent_choices: [{ option_id: 1, value: "Impact Agent Low" }]})
      @account.clear_ticket_fields_from_cache
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, impact: "1" }, @group)
    Account.current.clear_ticket_fields_from_cache
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      result = [["Impact Agent Low", 1], ["Medium", 2], ["High", 3]]
      expect(tkt.find { |h| h["ticket_field"]["field_name"] == "impact" }["ticket_field"]["choices"]).to be_eql(result)
  end

  it "should fetch customised priority values in nmobile" do
    Account.current.reload
      ticket_field = @account.ticket_fields.find_by(field_type: "default_priority")
      ticket_field.update(field_options: { agent_choices: [{ option_id: 1, value: "Priority Agent Low" }]})
      @account.clear_ticket_fields_from_cache
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, priority: "1" }, @group)
      Account.current.clear_ticket_fields_from_cache
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      result = [["Priority Agent Low", 1], ["Medium", 2], ["High", 3], ["Urgent", 4]]
      expect(tkt.find { |h| h["ticket_field"]["field_name"] == "priority" }["ticket_field"]["choices"]).to be_eql(result)
  end

  it "should fetch a ticket with custom text field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      Account.current.clear_all_ticket_custom_fields
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_text", :text)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => "value_for_custom_text" } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_text = tkt.find { |h| h["ticket_field"]["label"] == "custom_text" }["ticket_field"]
      custom_text["label"].should == "custom_text"
      custom_text["is_default_field"].should == false
  end

  it "should fetch a ticket in nmobile format with custom number field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_number", :number)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => 1234 } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_number = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Number" }["ticket_field"]
      custom_number["label"].should == "Translated Custom Number"
      custom_number["is_default_field"].should == false
  end

  it "should fetch a ticket with custom number field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_number", :number)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => 1234 } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_number = tkt.find { |h| h["ticket_field"]["label"] == "custom_number" }["ticket_field"]
      custom_number["label"].should == "custom_number"
      custom_number["is_default_field"].should == false
  end

  it "should fetch a ticket in nmobile format with custom checkbox field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_checkbox", :checkbox)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => true } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_checkbox = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Checkbox" }["ticket_field"]
      custom_checkbox["label"].should == "Translated Custom Checkbox"
      custom_checkbox["is_default_field"].should == false
  end

  it "should fetch a ticket with custom checkbox field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_checkbox", :checkbox)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => true } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_checkbox = tkt.find { |h| h["ticket_field"]["label"] == "custom_checkbox" }["ticket_field"]
      custom_checkbox["label"].should == "custom_checkbox"
      custom_checkbox["is_default_field"].should == false
  end

  context 'Non Filterable Ticket Fields' do
    before do
      @account.reload
      @account.ticket_fields.reload.all_custom_fields.destroy_all
    end

  end

  it "should fetch a ticket in nmobile format with custom decimal field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_decimal", :decimal)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => 12.34 } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_decimal = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Decimal" }["ticket_field"]
      custom_decimal["label"].should == "Translated Custom Decimal"
      custom_decimal["is_default_field"].should == false
  end

  it "should fetch a ticket with custom decimal field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_decimal", :decimal)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => 12.34 } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_decimal = tkt.find { |h| h["ticket_field"]["label"] == "custom_decimal" }["ticket_field"]
      custom_decimal["label"].should == "custom_decimal"
      custom_decimal["is_default_field"].should == false
  end

  it "should fetch a ticket in nmobile format with custom datetime field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_datetime", :date)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => "2021-03-07 20:30:00" } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_datetime = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Datetime" }["ticket_field"]
      custom_datetime["label"].should == "Translated Custom Datetime"
      custom_datetime["is_default_field"].should == false
  end

  it "should fetch a ticket with custom datetime field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_custom_field_ticket("custom_datetime", :date)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => "2021-03-07 20:30:00" } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_datetime = tkt.find { |h| h["ticket_field"]["label"] == "custom_datetime" }["ticket_field"]
      custom_datetime["label"].should == "custom_datetime"
      custom_datetime["is_default_field"].should == false
  end

  it "should fetch a ticket in nmobile format with custom multiselect field translations" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_multiselect_dropdown_field({field_alias: "custom_multiselect_dropdown", choices: [{'value' => 'Get Smart'}, {'value' => 'Pursuit of Happiness'}, {'value' => 'Armaggedon'}]})
      field_choices = cus_tkt_field.picklist_values.pluck(:display_id)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => field_choices } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_multiselect = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Multiselect Dropdown" }["ticket_field"]
      custom_multiselect["label"].should == "Translated Custom Multiselect Dropdown"
    expect(custom_multiselect['choices'].map(&:first)).to match_array(['Translated Get Smart', 'Translated Pursuit of Happiness', 'Armaggedon'])
      custom_multiselect["is_default_field"].should == false
  end

  it "should fetch a ticket with custom multiselect field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_multiselect_dropdown_field({field_alias: "custom_multiselect_dropdown", choices: [{'value' => 'Get Smart'}, {'value' => 'Pursuit of Happiness'}, {'value' => 'Armaggedon'}]})
      field_choices = cus_tkt_field.picklist_values.pluck(:display_id)
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => field_choices } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      custom_multiselect = tkt.find { |h| h["ticket_field"]["label"] == "custom_multiselect_dropdown" }["ticket_field"]
      custom_multiselect["label"].should == "custom_multiselect_dropdown"
    expect(custom_multiselect['choices'].map(&:first)).to match_array(['Get Smart', 'Pursuit of Happiness', 'Armaggedon'])
      custom_multiselect["is_default_field"].should == false
  end

  it "should fetch a ticket in nmobile format with custom lookup field translations." do
      Account.current.reload
      Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'})
      field_choices = Account.current.cmdb_locations.select(:id).first
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => field_choices } }, @group)
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      locations_count = Account.current.cmdb_locations.where(ancestry_depth: 0).length
      custom_lookup = tkt.find { |h| h["ticket_field"]["label"] == "Translated Custom Lookup Field" }["ticket_field"]
      custom_lookup["location_choices"].count.should == locations_count
      custom_lookup["label"].should == "Translated Custom Lookup Field"
  end

  it 'Should index unassigned values in search when lookup fields are not set a value in ticket - ticket document' do
    begin
      Sidekiq::Worker.clear_all
      cus_tkt_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'})
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN})
      ticket.remove_instance_variable('@lookup_field_values') if ticket.instance_variable_defined?('@lookup_field_values')
      es_hash = JSON.parse(ticket.to_esv2_json)
      display_name = cus_tkt_field.name[0..(-Account.current.id.to_s.length - 2)]
      expect(es_hash['custom_multi_select_dropdown_tags']).to include("#{display_name}_#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}")
    ensure
      cus_tkt_field.destroy
    end
  end

  it 'Should index unassigned values in search when lookup fields are not set a value in ticket - ticket analytics document' do
    begin
      Sidekiq::Worker.clear_all
      cus_tkt_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'})
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN})
      ticket.remove_instance_variable('@lookup_field_values') if ticket.instance_variable_defined?('@lookup_field_values')
      es_hash = JSON.parse(ticket.to_search_count_es_json)
      display_name = cus_tkt_field.name[0..(-Account.current.id.to_s.length - 2)]
      expect(es_hash['custom_multi_select_dropdown_with_tags']).to include("#{display_name}_#{Search::Utils::FIELD_ID_VALUE_SEPARATOR}_#{Search::Utils::UNASSIGNED_VALUE}")
    ensure
      cus_tkt_field.destroy
    end
  end

  it "should fetch a ticket with custom lookup field in nmobile format with default labels if custom translation feature is disabled" do
    Account.current.reload
    Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_ticket_lookup_field({data_source: 0, field_alias: 'custom_lookup_field'})
      field_choices = Account.current.cmdb_locations.select(:id).first
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => field_choices } }, @group)
      CustomTranslate.disable!
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      locations_count = Account.current.cmdb_locations.where(ancestry_depth: 0).length
      custom_lookup = tkt.find { |h| h["ticket_field"]["label"] == "custom_lookup_field" }["ticket_field"]
      custom_lookup["location_choices"].count.should == locations_count
      custom_lookup["label"].should == "custom_lookup_field"
  end

  it "should fetch a ticket in nmobile format with default nested field without label in portal" do
    begin
      category = @account.ticket_fields.category_field.nested_ticket_fields
      category[0].update(label_in_portal: "")
      category[1].update(label_in_portal: "")
      ticket = create_ticket
      get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
      tkt = JSON.parse(response.body)
      tkt = tkt["ticket_properties"]
      default_nested = tkt.find { |h| h["ticket_field"]["label"] == "Category" }["ticket_field"]
      default_nested["nested_levels"][0]["label"].should == "Sub-Category"
      default_nested["nested_levels"][1]["label"].should == "Item"
      default_nested["nested_levels"][0]["label_in_portal"].should == "Sub-Category"
      default_nested["nested_levels"][1]["label_in_portal"].should == "Item"
      default_nested["is_default_field"].should == true
    ensure
      category[0].update(label_in_portal: "Sub-Category")
      category[1].update(label_in_portal: "Item")
    end
  end

  it "should fetch a ticket in nmobile format with default nested field with label in portal" do
    ticket = create_ticket
    get :show, params: { id: ticket.display_id, prop_only: true }, format: :nmobile
    tkt = JSON.parse(response.body)
    tkt = tkt["ticket_properties"]
    default_nested = tkt.find { |h| h["ticket_field"]["label"] == "Category" }["ticket_field"]
    default_nested["nested_levels"][0]["label"].should == "Sub-Category"
    default_nested["nested_levels"][1]["label"].should == "Item"
    default_nested["nested_levels"][0]["label_in_portal"].should == "Sub-Category"
    default_nested["nested_levels"][1]["label_in_portal"].should == "Item"
    default_nested["is_default_field"].should == true
  end

  it 'should fetch filter options in mobile format workspace specific fields when workspace id is passed' do
    field_choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']
    cus_tkt_field = create_dropdown_field({field_alias: 'custom_dropdown', choices: field_choices})
    cus_tkt_field.save(validate: false)
    cus_tkt_field.reload
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    get :filter_options, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}, format: :nmobile
    response_data = JSON.parse(response.body)
    field = response_data['filter_options'].find { |e| e['ff_name'] == cus_tkt_field.name }
    (cus_tkt_field.name).should eql(field['ff_name'])
  end

  it 'should fetch filter options in mobile format but workspace specific fields should not be present when use dont have view ticket privilage in that workspace' do
    worksapce = @account.workspaces.create({ name: 'HR', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:hr], primary: 0 })
    @agent.workspace_privileges.create(workspace_id: worksapce.display_id)
    @agent.reload
    field_choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']
    cus_tkt_field = create_dropdown_field({field_alias: 'custom_dropdown', choices: field_choices})
    cus_tkt_field.save(validate: false)
    cus_tkt_field.reload
    create_ticket_field_mapping(@account.id, { workspace_id: worksapce.id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    get :filter_options, params: { workspace_id: worksapce.display_id}, format: :nmobile
    response_data = JSON.parse(response.body)
    field = response_data['filter_options'].find { |e| e['ff_name'] == cus_tkt_field.name }
    field.should be_nil
  end

  it 'Should fetch a ticket in nmobile format' do
    ticket_field = create_section_field
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    field_choices = ticket_field.picklist_values.map(&:value)
    ticket = create_ticket({ custom_field: { ticket_field.name => field_choices.first } })
    section = ticket_field.reload.sections.first
    section_field_id = section.section_fields.first.base_field_id
    section_field = @account.ticket_fields.find(section_field_id)
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    get :show, params: { id: ticket.display_id }, format: :nmobile
    expect(JSON.parse(response.body)['helpdesk_ticket'].key?(:archived)).to be_falsey
    response.body.should =~ /#{ticket.subject}/
    response.body =~ /#{ticket_field.name}/
    response.body.should =~ /#{section_field.name}/
  end

  it "should fetch current user's service request along with approval details for mobile format" do
    ticket = create_ticket(:ticket_type => 'Service Request')
    requested_approval = create_service_request_approval(:approvable => ticket,:member_id => @agent.id)
    get :show, params: { :id => ticket.display_id }, :format => :mobile
    response.body =~ /\"approval_status\":0/
    response.body =~ /\"token\":#{requested_approval.generate_jwt_token}/
  end

  it "should fetch service request delegated to logged in user for mobile format" do
    ticket = create_ticket(:ticket_type => 'Service Request')
    requested_approval = create_service_request_approval(:approvable => ticket,:delegatee_id => @agent.id)
    get :show, params: { :id => ticket.display_id }, :format => :mobile
    response.body =~ /\"approval_status\":0/
    response.body =~ /\"token\":#{requested_approval.generate_jwt_token(true)}/
  end

  it "should redirect to support portal when requester tries to access a ticket" do
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    log_in(ticket.requester)
    get :show, params: { id: ticket.display_id }
    response.body.should redirect_to(support_ticket_url(ticket))
  end

  it "should redirect to support portal when requester tries to access a ticket when ember features are enabled" do
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    log_in(ticket.requester)
    get :show, params: { id: ticket.display_id }
    response.body.should redirect_to(support_ticket_url(ticket))
  end

  # Added this test case for covering meta_helper_methods.rb
  it "should view a ticket created from portal" do
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    meta_data = { :user_agent => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                              (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36",
                   :referrer => ""}
    note = ticket.notes.build(
        :note_body_attributes => {:body => meta_data.map { |k, v| "#{k}: #{v}" }.join("\n")},
        :private => true,
        :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'],
        :account_id => ticket.account.id,
        :user_id => ticket.requester.id
    )
    note.save_note
    get :show, params: { :id => ticket.display_id }
    response.body.should =~ /#{ticket.description}/
  end

  it "should create a meta for created by for phone tickets" do
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN, :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]})
    get :show, params: { :id => ticket.display_id }
    note = ticket.notes.find_by(source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'])
    note.body.should_not be_nil
  end

  it "should not create a meta for created by if user and requester are the same" do
    user = FactoryBot.build(:user, name: "new_user_contact", account: @acc, phone: Faker::PhoneNumber.phone_number,
                                    :email => Faker::Internet.email, :user_role => 3, :active => true)
    user.save
    user.make_current
    ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], requester_id: user.id})
    get :show, params: { :id => ticket.display_id }
    note = ticket.notes.find_by(source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'])
    note.should be_nil
  end

  it "should create a meta for created by for portal tickets" do
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN, :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]})
    get :show, params: { :id => ticket.display_id }
    note = ticket.notes.find_by(source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'])
    note.should_not be_nil
  end

  it "should strip the control characters from the file names of the attachment" do
    file = fixture_file_upload('/shib%E2%80%AE3pm.spf', 'text/plain', :binary)
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    note_body_text = Faker::Lorem.sentence
    stub_attachment_virus_check
    note = ticket.notes.build(
        :to_emails =>"#{@agent.email}",
        :note_body_attributes => {:body => note_body_text, :body_html => "<div>#{note_body_text}</div>" },
        :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
        :account_id => ticket.account.id,
        :user_id => ticket.requester.id
    )
    note.attachments.build(:content => file,
                           :description => Faker::Lorem.characters(number: 10) ,
                           :account_id => note.account_id)
    note.save_note
    get :show, params: { :id => ticket.display_id }
    response.body.should =~ /shib_E2_80_AE3pm.spf/
    response.body.should_not =~ /shib%E2%80%AE3pm.spf/
  end

  # Added this test case for covering note_actions.rb and attachment_helper.rb
  it "should view a ticket with notes(having to_emails & attachments)" do
    file = fixture_file_upload('/attachment.txt', 'text/plain', :binary)
    ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN},@group)
    note_body_text = Faker::Lorem.sentence
    stub_attachment_virus_check
    note = ticket.notes.build(
        :to_emails =>"#{@agent.email}",
        :note_body_attributes => {:body => note_body_text, :body_html => "<div>#{note_body_text}</div>" },
        :private => true,
        :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'],
        :account_id => ticket.account.id,
        :user_id => ticket.requester.id
    )
    note.attachments.build(:content => file,
                           :description => Faker::Lorem.characters(number: 10) ,
                           :account_id => note.account_id)
    note.save_note
    get :show, params: { :id => ticket.display_id }
    response.body.should =~ /#{ticket.description_html}/
  end

  it 'should load reply form for private note' do
    begin
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN})
      note = ticket.notes.build({ note_body_attributes: {body: 'private_note'} , user_id: ticket.requester_id,
                               incoming: false, private: true})
      note.save_note
      get :reply_to_conv, params: { note_id: note.id, id: ticket.display_id }
      response.should render_template 'helpdesk/tickets/show/_reply_form'
    ensure
      ticket.destroy!
    end
  end

  # Following 2 tests are added to cover survey models
  it "should load the reply template with survey link" do
    @account.survey.update(:send_while => 1)
    notification = @account.email_notifications.find_by(notification_type: EmailNotification::COMMENTED_BY_AGENT)
    notification.update(:requester_notification => true,
                                   :requester_template => "#{notification.requester_template} {{ticket.satisfaction_survey}}")
    ticket = create_ticket
    get :show, params: { :id => ticket.display_id }
    response.body.should =~ /#{ticket.description_html}/
  end

  it "should show the survey remark of a ticket" do
    ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
    note_body_text = Faker::Lorem.sentence
    note = ticket.notes.build({:note_body_attributes => {:body => note_body_text, :body_html => "<div>#{note_body_text}</div>"}, :user_id => @agent.id})
    note.save_note
    send_while = rand(1..4)
    s_handle = create_survey_handle(ticket, send_while, note)
    s_handle.create_survey_result 101
    remark = Faker::Lorem.sentence
    s_handle.survey_result.add_feedback(remark)
    s_handle.destroy
    get :show, params: { :id => ticket.display_id }
    expect(response.body).to include(remark)
  end

  it "should create a new ticket" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
    @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
  end

  it "should sanitize the video tag in  ticket description before creating the ticket" do
    now = Time.zone.now.to_i
    dummy_text = "Testing"
    ticket_description_html = "<video src=“https://t.securityrise.com/” preload=“auto” controls=“controls” autoplay=“autoplay”></video>"
    ticket_description_html = ticket_description_html + dummy_text
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                     requester_id: "",
                                     subject: "New Ticket #{now}",
                                     ticket_type: SpecConstants::QUESTION,
                                     source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                     status: ::Ticket::TicketField::TicketStatus::OPEN,
                                     priority: "1",
                                     ticket_body_attributes: {"description_html" => ticket_description_html}
                                    } }, format: :json
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket.ticket_body.description.should eql? dummy_text
    ticket&.destroy
  end

  it "should sanitize the video tag in  ticket description before updating the ticket" do
    now = Time.zone.now.to_i
    ticket = create_ticket({ helpdesk_ticket: { email: Faker::Internet.email,
      requester_id: "",
      subject: "New Ticket #{now}",
      ticket_type: SpecConstants::QUESTION,
      source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
      status: ::Ticket::TicketField::TicketStatus::OPEN,
      priority: "1",
      ticket_body_attributes: {"description_html" => "<p>Testing</p>"}
     } })

    dummy_text = "Testing"
    ticket_description_html = "<video src=“https://t.securityrise.com/” preload=“auto” controls=“controls” autoplay=“autoplay”></video>"
    ticket_description_html = ticket_description_html + dummy_text
    put :update, params: { id: ticket.display_id,
      helpdesk_ticket: { email: Faker::Internet.email,
                            requester_id:  "",
                            subject: "Edit Ticket #{now}",
                            ticket_type: SpecConstants::QUESTION,
                            source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
                            status: ::Ticket::TicketField::TicketStatus::OPEN,
                            priority: "3",
                            group_id: "",
                            responder_id:  "",
                            ticket_body_attributes:  {"description_html" => ticket_description_html}
                           } }
    ticket = @account.tickets.find_by(subject: "Edit Ticket #{now}")
    ticket.ticket_body.description.should eql? dummy_text
    ticket&.destroy
  end

  it "should create a new ticket with planned attributes" do
    now = Time.zone.now.to_i
    start_date = Time.zone.now
    end_date = Time.zone.now + 3.days
    effort = "1h 30m"
    post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                     requester_id: "",
                                     subject: "New Ticket #{now}",
                                     ticket_type: SpecConstants::QUESTION,
                                     source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                     status: ::Ticket::TicketField::TicketStatus::OPEN,
                                     priority: "1",
                                     group_id: "",
                                     responder_id: "",
                                     planned_start_date: start_date,
                                     planned_end_date: end_date,
                                     planned_effort: effort,
                                     ticket_body_attributes: {"description_html" => "<p>Testing</p>"}
                                    } }, format: :json
    assert_response 200
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket.planned_start_date.to_i.should eql start_date.to_i
    ticket.planned_end_date.to_i.should eql end_date.to_i
    ticket.planned_effort.should eql effort
    ticket.should be_an_instance_of(Helpdesk::Ticket)
  end

  it "should create a service request" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       :ticket_type => "Service Request",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      },
                                      :requested_for_id => @account.users.first.id }
    @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
  end

  # it 'should create a new ticket with custom multiselect dropdown field' do
  #   @account.ticket_fields.custom_fields.destroy_all
  #   ms_tkt_field = create_multiselect_dropdown_field
  #   create_multiselect_dropdown_field # dummy field
  #   field_choices = ms_tkt_field.picklist_values.pluck(:display_id)
  #   now = (Time.now.to_f * 1000).to_i
  #   post :create, helpdesk_ticket: {  email: Faker::Internet.email,
  #                                     requester_id: '',
  #                                     subject: "New Ticket #{now}",
  #                                     ticket_type: SpecConstants::QUESTION,
  #                                     source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
  #                                     status: ::Ticket::TicketField::TicketStatus::OPEN,
  #                                     priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
  #                                     group_id: '',
  #                                     responder_id: '',
  #                                     ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
  #                                     custom_field: { "#{ms_tkt_field.name}" => field_choices.join(",") }
  #                                   }
  #   ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
  #   ticket_ms_values = ticket.multi_select_values.multi_dropdown_data
  #   expect(ticket_ms_values[ms_tkt_field.prefered_ff_col]).to match_array(field_choices)
  #   expect(ticket.active_ticket_multiselect_fields_data[ms_tkt_field.name]).to be_present
  #   expect(ticket.active_ticket_multiselect_fields_data[ms_tkt_field.name].map { |x| x[:id] }.sort).to eq(field_choices.sort)
  #   @account.ticket_fields.all_custom_fields.destroy_all
  # end

  it 'should create a new ticket with custom lookup field' do
    @account.ticket_fields.all_custom_fields.destroy_all
    lookup_field = create_ticket_lookup_field
    create_ticket_lookup_field({ data_source: 0 }) # dummy field
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                      requester_id: '',
                                      subject: "New Ticket #{now}",
                                      ticket_type: SpecConstants::QUESTION,
                                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                      group_id: '',
                                      responder_id: '',
                                      ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                      custom_field: { "#{lookup_field.name}" => @agent.id }
                                    } }
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    lookup_field_value = ticket.additional_data.safe_send(lookup_field.prefered_ff_col)
    expect(lookup_field_value).to eql(@agent.id)
    expect(ticket.active_ticket_lookup_fields_data[lookup_field.name]).to be_present
    expect(ticket.active_ticket_lookup_fields_data(:ember_field)[lookup_field.name][:id]).to eq(lookup_field_value)
    expect(ticket.active_ticket_lookup_fields_data(:value_as_str)[lookup_field.name]).to eq(@agent.deactivated_name)
    @account.ticket_fields.all_custom_fields.destroy_all
  end

  it 'should create a new ticket with custom multi lookup field' do
    @account.ticket_fields.all_custom_fields.destroy_all
    ms_lookup_field = create_multi_lookup_field
    ad_user = create_ad_user
    user_ids = [@agent.id, ad_user.user_id]
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                      requester_id: '',
                                      subject: "New Ticket #{now}",
                                      ticket_type: SpecConstants::QUESTION,
                                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                      group_id: '',
                                      responder_id: '',
                                      ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                      custom_field: { "#{ms_lookup_field.name}" => user_ids.join(',') }
                                    } }
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket_ms_lookup_values = ticket.multi_select_values.multi_dropdown_data
    expect(ticket_ms_lookup_values[ms_lookup_field.prefered_ff_col]).to match_array(user_ids)
    @account.ticket_fields.all_custom_fields.destroy_all
  end

  context 'Ticket custom object lookup fields' do

    before do
      @test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
    end

    after do
      @test_bo.destroy
    end

    it 'should create a new ticket with custom object lookup field' do
      begin
        lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        dummy_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        now = (Time.now.to_f * 1000).to_i
        lookup_value = record_stub.data[0].data[:bo_display_id]
        post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                          requester_id: '',
                                          subject: "New Ticket #{now}",
                                          ticket_type: SpecConstants::QUESTION,
                                          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                          status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                          group_id: '',
                                          responder_id: '',
                                          ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                          custom_field: { "#{lookup_field.name}" => lookup_value, "#{dummy_field.name}" => '' }
                                        } }
        ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
        lookup_field_value = ticket.additional_data.safe_send(lookup_field.prefered_ff_col)
        expect(lookup_field_value).to eql(lookup_value)
        expect(ticket.active_ticket_lookup_fields_data[lookup_field.name]).to be_present
        expect(ticket.active_ticket_lookup_fields_data(:ember_field)[lookup_field.name][:id]).to eq(lookup_field_value)
      ensure
        lookup_field.destroy
        dummy_field.destroy
      end
    end

    it 'should create a new ticket with custom object multi lookup field' do
      begin
        ms_lookup_field = create_multi_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
        now = (Time.now.to_f * 1000).to_i
        lookup_value = record_stub.data[0].data[:bo_display_id]
        post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                          requester_id: '',
                                          subject: "New Ticket #{now}",
                                          ticket_type: SpecConstants::QUESTION,
                                          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                          status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                          group_id: '',
                                          responder_id: '',
                                          ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                          custom_field: { "#{ms_lookup_field.name}" => [lookup_value] }
                                        } }
        ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
        ticket_ms_lookup_values = ticket.multi_select_values.multi_dropdown_data
        expect(ticket.active_ticket_multiselect_fields_data[ms_lookup_field.name]).to be_present
        expect(ticket_ms_lookup_values[ms_lookup_field.prefered_ff_col]).to match_array([lookup_value])
      ensure
        ms_lookup_field.destroy
      end
    end
  end

  context 'Non Filterable Ticket Fields' do

    before do
      @account.reload
      @account.ticket_fields.reload.all_custom_fields.destroy_all
      @account.clear_ticket_fields_from_cache
    end

    it 'should create a ticket with new text fields' do
      old_text_field = create_custom_text_field(old_limit: true)
      field_value = Faker::Lorem.characters(number: 100)
      new_text_field = create_custom_text_field(old_limit: true)
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      subject = "New Ticket #{(Time.now.to_f * 1000).to_i}"
      post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                        requester_id: '',
                                        subject: subject,
                                        ticket_type: 'Incident',
                                        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                        status: ::Ticket::TicketField::TicketStatus::OPEN,
                                        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                        group_id: '',
                                        responder_id: '',
                                        ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                        custom_field: {
                                          "#{old_text_field.name}" => field_value,
                                          "#{new_text_field.name}" => field_value
                                        }
                                      } }
      ticket = @account.tickets.find_by(subject: subject)
      expect(ticket.safe_send(old_text_field.name)).to eq(field_value)
      expect(ticket.safe_send(new_text_field.name)).to eq(field_value)
      expect(ticket.non_filterable_data).to be_present
      expect(ticket.non_filterable_data.text_blob[old_text_field.prefered_ff_col]).to eq(field_value)
      expect(ticket.non_filterable_data.text_blob[new_text_field.prefered_ff_col]).to eq(field_value)
    end

    it 'should update a ticket with new text fields' do
      old_text_field = create_custom_text_field(old_limit: true)
      field_value = Faker::Lorem.characters(number: 100)
      new_text_field = create_custom_text_field(old_limit: true)
      ticket = create_ticket({
                              status: ::Ticket::TicketField::TicketStatus::OPEN,
                              source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                              custom_field: { "#{old_text_field.name}" => field_value, "#{new_text_field.name}" => field_value }
                            })
      new_field_value = Faker::Lorem.characters(number: 100)
      put :update, params: { id: ticket.display_id,
                   helpdesk_ticket: {
                      ticket_type: 'Incident',
                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                      ticket_body_attributes: { 'description_html' => '<p>Editing...</p>' },
                      custom_field: {
                                      "#{old_text_field.name}" => new_field_value,
                                      "#{new_text_field.name}" => new_field_value
                                    }
                    } }
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.safe_send(old_text_field.name)).to eq(new_field_value)
      expect(ticket.safe_send(new_text_field.name)).to eq(new_field_value)
      expect(ticket.non_filterable_data).to be_present
      expect(ticket.non_filterable_data.text_blob[old_text_field.prefered_ff_col]).to eq(new_field_value)
      expect(ticket.non_filterable_data.text_blob[new_text_field.prefered_ff_col]).to eq(new_field_value)
    end

    it 'Central payload verification for new text/para fields' do
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:workspace).and_return(Workspace.primary_workspace))
      old_text_field = create_custom_text_field(old_limit: false, options: {workspace_id: Workspace.primary_workspace.display_id})
      field_value = Faker::Lorem.characters(number: 100)
      new_text_field = create_custom_text_field(old_limit: false, options: {workspace_id: Workspace.primary_workspace.display_id})
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace.display_id})
      ticket = nil
      Sidekiq::Testing.fake! do
        ticket = create_ticket({
                                status: ::Ticket::TicketField::TicketStatus::OPEN,
                                workspace_id: Workspace.primary_workspace.display_id,
                                source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                custom_field: { "#{old_text_field.name}" => field_value, "#{new_text_field.name}" => field_value }
                              })
      end
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
      v2_params.each { |x| x.deep_symbolize_keys! }
      v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
      v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
      v2_response = v2_obj.safe_send(:build_payload, v2_params)
      model_properties_fields = v2_response.dig(:payload, :model_properties, :custom_fields)
      field_columns = model_properties_fields.map { |x| x[:column] }
      expect(field_columns).to include(old_text_field.prefered_ff_col)
      model_changes_fields = v2_response.dig(:payload, :changes, :model_changes, :custom_fields).map { |x| x[:name] }
      expect(model_changes_fields).to include(old_text_field.label)
      expect(model_changes_fields).to include(new_text_field.label)
    end
  end

  it 'should create a new ticket with custom multi lookup field and nullify the forgotten user' do
    @account.ticket_fields.all_custom_fields.destroy_all
    @account.make_current
    ms_lookup_field = create_multi_lookup_field
    user = add_test_agent(@account)
    user_ids = [@agent.id, user.id]
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                      requester_id: '',
                                      subject: "New Ticket #{now}",
                                      ticket_type: SpecConstants::QUESTION,
                                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                      group_id: '',
                                      responder_id: '',
                                      ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                      custom_field: { "#{ms_lookup_field.name}" => user_ids.join(',') }
                                    } }
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket_ms_lookup_values = ticket.multi_select_values.multi_dropdown_data
    expect(ticket_ms_lookup_values[ms_lookup_field.prefered_ff_col]).to match_array(user_ids)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      user.forget(agent: true)
      ticket.reload
    end
    NullifyLookupFields.jobs.size.should eql(1)
    @account.ticket_fields.all_custom_fields.destroy_all
  end

  it 'should create a new ticket with custom lookup field and nullify the forgotten user' do
    @account.ticket_fields.all_custom_fields.destroy_all
    lookup_field = create_ticket_lookup_field
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    user = add_test_agent(@account)
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                      requester_id: '',
                                      subject: "New Ticket #{now}",
                                      ticket_type: SpecConstants::QUESTION,
                                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                      group_id: '',
                                      responder_id: '',
                                      ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                      custom_field: { "#{lookup_field.name}" => user.id }
                                    } }
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    lookup_field_value = ticket.additional_data.safe_send(lookup_field.prefered_ff_col)
    expect(lookup_field_value).to eql(user.id)
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      user.forget(agent: true)
      ticket.reload
    end
    NullifyLookupFields.jobs.size.should eql(1)
    @account.ticket_fields.all_custom_fields.destroy_all
  end

  it 'ticket v2 create' do
    allow_any_instance_of(Helpdesk::Ticket).to(receive(:workspace).and_return(Workspace.primary_workspace))
    Sidekiq::Worker.clear_all
    Sidekiq::Testing.fake! do
      @tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] })
    end
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_params.each { |x| x.deep_symbolize_keys! }
    v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
    v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    v2_response = v2_obj.safe_send(:build_payload, v2_params)
    tkt_associations = @tkt1.class.blueprint.render_as_hash(@tkt1, view: :central_associations)
    tkt_v2_opts = v2_response[:payload].except(:changes, :model_properties, :associations)
    v2_hash = common_properties_v2('ticket', 'create', { payload: tkt_v2_opts })
    v2_hash[:payload].merge!({ model_properties: ticket_v2_model_properties(@tkt1), changes: ticket_v2_model_create_changes(@tkt1), associations: tkt_associations})
    expect(v2_hash[:payload][:changes][:model_changes][:status]).to include(::Ticket::TicketField::TicketStatus::OPEN)
    expect(v2_hash[:payload][:changes][:model_changes][:source]).to include(Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone])
  end

  it 'ticket v2 update' do
    Sidekiq::Testing.fake! do
      @tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] })
      Sidekiq::Worker.clear_all
      @tkt1.instance_variable_set(:@model_changes_data, nil)
      @tkt1.update(status: ::Ticket::TicketField::TicketStatus::PENDING, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal])
    end
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_params.each { |x| x.deep_symbolize_keys! }
    v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
    v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    v2_response = v2_obj.safe_send(:build_payload, v2_params)

    tkt_associations = @tkt1.class.blueprint.render_as_hash(@tkt1, view: :central_associations)
    tkt_v2_opts = v2_response[:payload].except(:changes, :model_properties, :associations)
    v2_hash = common_properties_v2('ticket', 'update', { payload: tkt_v2_opts })
    v2_hash[:payload].merge!({ model_properties: ticket_v2_model_properties(@tkt1), changes: ticket_v2_model_changes(@tkt1, 'update'), associations: tkt_associations})
    expect(v2_response[:payload][:changes][:model_changes][:status]).to include(::Ticket::TicketField::TicketStatus::PENDING)
    expect(v2_response[:payload][:changes][:model_changes][:source]).to include(Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal])
  end

  it 'ticket v2 update - closed, inbound-true' do
    Sidekiq::Testing.fake! do
      @tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] })
      Sidekiq::Worker.clear_all
      @tkt1.instance_variable_set(:@model_changes_data, nil)
      @tkt1.update(status: ::Ticket::TicketField::TicketStatus::CLOSED, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal])
    end
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_params.each { |x| x.deep_symbolize_keys! }
    v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
    v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    v2_response = v2_obj.safe_send(:build_payload, v2_params)

    tkt_associations = @tkt1.class.blueprint.render_as_hash(@tkt1, view: :central_associations)
    tkt_v2_opts = v2_response[:payload].except(:changes, :model_properties, :associations)
    v2_hash = common_properties_v2('ticket', 'update', { payload: tkt_v2_opts })
    v2_hash[:payload].merge!({ model_properties: ticket_v2_model_properties(@tkt1), changes: ticket_v2_model_changes(@tkt1, 'update'), associations: tkt_associations})
    expect(v2_response[:payload][:changes][:model_changes][:status]).to include(::Ticket::TicketField::TicketStatus::CLOSED)
  end

  it 'ticket v2 update - closed, inbound-false' do
    Sidekiq::Testing.fake! do
      @tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] })
      Sidekiq::Worker.clear_all
      @tkt1.instance_variable_set(:@model_changes_data, nil)
      @tkt1.ticket_states.inbound_count = 0
      @tkt1.update(status: ::Ticket::TicketField::TicketStatus::CLOSED, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal])
    end
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_params.each { |x| x.deep_symbolize_keys! }
    v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Helpdesk::Ticket' }.first[:args][0][:params]
    v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    v2_response = v2_obj.safe_send(:build_payload, v2_params)

    tkt_associations = @tkt1.class.blueprint.render_as_hash(@tkt1, view: :central_associations)
    tkt_v2_opts = v2_response[:payload].except(:changes, :model_properties, :associations)
    v2_hash = common_properties_v2('ticket', 'update', { payload: tkt_v2_opts })
    v2_hash[:payload].merge!({ model_properties: ticket_v2_model_properties(@tkt1), changes: ticket_v2_model_changes(@tkt1, 'update'), associations: tkt_associations})
    expect(v2_response[:payload][:changes][:model_changes][:status]).to include(::Ticket::TicketField::TicketStatus::CLOSED)
  end

  it 'should create a new ticket with custom multiselect dropdown field - JSON format' do
    @account.ticket_fields.custom_fields.destroy_all
    ms_tkt_field = create_multiselect_dropdown_field
    field_choices = ms_tkt_field.picklist_values
    now = (Time.now.to_f * 1000).to_i
    post :create, params: { helpdesk_ticket: {  email: Faker::Internet.email,
                                      requester_id: '',
                                      subject: "New Ticket #{now}",
                                      ticket_type: SpecConstants::QUESTION,
                                      source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                      group_id: '',
                                      responder_id: '',
                                      ticket_body_attributes: { "description_html" => "<p>Testing</p>" },
                                      custom_field: { "#{ms_tkt_field.name}" => field_choices.pluck(:value) }
                                    } },
                                    format: 'json'
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket_ms_values = ticket.multi_select_values.multi_dropdown_data
    expect(ticket_ms_values[ms_tkt_field.prefered_ff_col]).to match_array(field_choices.pluck(:display_id))
    @account.ticket_fields.all_custom_fields.destroy_all
  end

  it "should create a new ticket with cc emails" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => "rachel@freshdesk.com",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      },
                                      :cc_emails => "superman@marvel.com,avengers@marvel.com"
                  }
    ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
    ticket.cc_email_hash[:cc_emails].should eql ticket.cc_email_hash[:reply_cc]
  end

  it "should not create a new ticket without email - Mobile Format" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => "",
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } },
                  :format => 'mobile'
    @account.tickets.find_by(subject: "New Ticket #{now}").should_not be_an_instance_of(Helpdesk::Ticket)
  end

  it "Error should be thrown when empty params passed in api_v1" do
    post :create,  params: { helpdesk_ticket: {} }, format: 'json'
    expect(response.status).to be_eql 400
  end

  it 'when ticket params has different fields, should be silently ignored' do
    post :create,  params: {helpdesk_ticket: {email: Faker::Internet.email, invalid_field: Faker::Lorem.sentence(word_count: 4)} }, format: 'json'
    expect(response.status).to be_eql 200
  end

  it "should not create a new ticket without email - Widget Format" do
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => "",
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } },
                  :format => 'widget'
    @account.tickets.find_by(subject: "New Ticket #{now}").should_not be_an_instance_of(Helpdesk::Ticket)
  end

  it "should create a new ticket with RabbitMQ enabled" do
    RabbitMq::Keys::TICKET_SUBSCRIBERS = ["auto_refresh"]
    RABBIT_MQ_ENABLED = true
    allow_any_instance_of(Account).to receive(:rabbit_mq_exchange).and_return([])
    allow_any_instance_of(Array).to receive(:publish).and_return(true)
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
    @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    RABBIT_MQ_ENABLED = false
  end

  it "should create a new ticket with RabbitMQ enabled and with RabbitMq publish error" do
    RabbitMq::Keys::TICKET_SUBSCRIBERS = ["auto_refresh"]
    RABBIT_MQ_ENABLED = true
    allow_any_instance_of(Account).to receive(:rabbit_mq_exchange).and_return([])
    allow_any_instance_of(Array).to receive(:publish).and_raise(StandardError)
    now = (Time.now.to_f*1000).to_i
    post :create, params: { :helpdesk_ticket => {:email => Faker::Internet.email,
                                       :requester_id => "",
                                       :subject => "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
    @account.tickets.find_by(subject: "New Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    RABBIT_MQ_ENABLED = false
  end

  # Ticket Updates

    it "should edit a ticket" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id,
                   :helpdesk_ticket => { :email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "Edit Ticket #{now}",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
                                         :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                         :priority => "3",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Editing...</p>"}
                                        } }
      @account.tickets.find_by(subject: "Edit Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should edit a ticket with planned attributes" do
      start_date = DateTime.now
      end_date = DateTime.now + 3.days
      effort = "1h 30m"
      put :update, params: { id: @test_ticket.display_id,
                   helpdesk_ticket: { subject: "Edit Ticket #{start_date.to_i}",
                                      ticket_type: SpecConstants::QUESTION,
                                      status: ::Ticket::TicketField::TicketStatus::OPEN,
                                      priority: "3",
                                      group_id: "",
                                      responder_id: "",
                                      planned_start_date: start_date,
                                      planned_end_date: end_date,
                                      planned_effort: effort
                                    } }, format: :json
      assert_response 200
      @test_ticket.reload
      @test_ticket.planned_start_date.to_i.should eql start_date.to_i
      @test_ticket.planned_end_date.to_i.should eql end_date.to_i
      @test_ticket.planned_effort.should eql effort
    end

    it "should call ams to close alerts if alert_management feature is present" do
      Sidekiq::Worker.clear_all
      @account.features.alert_management.create unless @account.features_included?(:alert_management)
      save_alert_config if Ams.account_config.blank?
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
      @request.env["HTTP_REFERER"] = "sessions/new"
      Sidekiq::Testing.fake! do
        put :update_ticket_properties, params: { helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                        id: ticket.display_id }
      end
      ticket.reload
      expect(ticket.status).to be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      Ams::UpdateTicketAlertsWorker.jobs.size.should eql(1)
    end

    it "should call ams to close alerts if alert_management feature is destroyed but retention period is not over yet" do
      Sidekiq::Worker.clear_all
      @account.features.alert_management.destroy! if @account.features_included?(:alert_management)
      save_alert_config unless Ams.enabled_in_current_account?
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
      @request.env["HTTP_REFERER"] = "sessions/new"
      Sidekiq::Testing.fake! do
        put :update_ticket_properties, params: { helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                        id: ticket.display_id }
      end
      ticket.reload
      expect(ticket.status).to be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      Ams::UpdateTicketAlertsWorker.jobs.size.should eql(1)
    end

    it "should not call ams to close alerts if alert_management feature is destroyed and retention period is over" do
      Sidekiq::Worker.clear_all
      @account.features.alert_management.destroy! if @account.features_included?(:alert_management)
      Config.destroy_alert_management!
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
      @request.env["HTTP_REFERER"] = "sessions/new"
      put :update_ticket_properties, params: { helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                      id: ticket.display_id }
      ticket.reload
      expect(ticket.status).to be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      Ams::UpdateTicketAlertsWorker.jobs.size.should eql(0)
    end

    it "should not close alert if incident type is not alert" do
      Sidekiq::Worker.clear_all
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] }, @group)
      @request.env["HTTP_REFERER"] = "sessions/new"
      put :update_ticket_properties, params: { helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED },
                                      id: ticket.display_id }
      ticket.reload
      expect(ticket.status).to be_eql(::Ticket::TicketField::TicketStatus::CLOSED)
      closed_tickets = @account.tickets.where(status: 5).map(&:id)
      closed_tickets.include?(ticket.id).should be_truthy
      Ams::UpdateTicketAlertsWorker.jobs.size.should eql(0)
    end

    it "should fail dueby validation" do
      now = (Time.now.to_f*1000).to_i
      @test_ticket.manual_dueby = 1
      @test_ticket.save
      put :update, params: { id: @test_ticket.display_id,
                   helpdesk_ticket: {     status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          due_by: "due_by",
                                          frDueBy: "frDueBy"
                                    } }
      expect(response.body).to eq("Invalid date")
    end

    it "should fail dueby validation for json" do
      test_ticket = create_ticket({status: 2}, @group)
      test_ticket.manual_dueby = 1
      test_ticket.save
      put :update, params: { id: test_ticket.display_id,
                   helpdesk_ticket: {  status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          due_by: "0/0/0",
                                          frDueBy: "0/0/0"
                                        } },
                    format: "json"
      expect(response.body).to include("Invalid date")
    end

    it "should fail dueby validation for xml" do
      test_ticket = create_ticket({status: 2}, @group)
      test_ticket.manual_dueby = 1
      test_ticket.save
      put :update, params: { id: test_ticket.display_id,
                   helpdesk_ticket: {  status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          due_by: "01/02/0",
                                          frDueBy: "0/02/2019"
                                        } },
                    format: "xml"
      expect(response.body).to include("Invalid date")
    end

    it 'should pass dueby & frDueBy validation and update the ticket' do
      test_ticket = create_ticket({ status: 2, created_at: '01/01/2019'}, @group)
      test_ticket.manual_dueby = 1
      test_ticket.save
      put :update, params: { id: test_ticket.display_id,
                   helpdesk_ticket: {  status: ::Ticket::TicketField::TicketStatus::OPEN,
                                          due_by: "01/01/2020",
                                          frDueBy: "02/02/2020"
                                        } },
                    format: :json
      assert_response 200
      test_ticket.reload
      expect(test_ticket.due_by).to eq(Time.zone.parse("01/01/2020"))
      expect(test_ticket.frDueBy).to eq(Time.zone.parse("02/02/2020"))
      expect(JSON.parse(response.body)['ticket']['display_id']).to eq(test_ticket.display_id)
    end

    it "should edit a ticket for nmobile format" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id,
                   :helpdesk_ticket => { :email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "Edit Ticket #{now}",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
                                         :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                         :priority => "3",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Editing...</p>"}
                                        } }, format: :nmobile
      @account.tickets.find_by(subject: "Edit Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should render error when an edit for a ticket fails for nmobile format" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id, :helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                                                         priority: "13"} }, format: :nmobile
      response.body.should =~ /failure/
    end

    it "should fetch user's tickets in json format for gmail gadget" do
      test_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      get :user_tickets, params: { :email => @agent.email }, :format => :json
      response.body.should =~ /subject/
      response.body.should =~ /#{test_ticket.subject}/
    end

    it "should fetch user's tickets in widget format for gmail gadget" do
      test_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      get :user_tickets, params: { :email => @agent.email }, :format => :widget
      response.should render_template "widgets/contacts"
      response.body.should =~ /#{test_ticket.subject}/
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should return empty json if user email is invalid' do
    #   get :user_tickets, params: { email: 'dum122210@gmail.com' }, format: :json
    #   assert_response 200
    #   expect(JSON.parse(response.body)).to be_nil
    # end

    it "should fetch new tickets template in widget format for gmail gadget" do
      test_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      get :new, params: { :id => test_ticket.display_id }, :format => :widget
      response.should render_template "widgets/contacts"
    end

    it "should fetch new tickets template as sidepanel for gmail gadget" do
      test_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      get :new, params: { :id => test_ticket.display_id }, :format => :sidepanel
      response.include? render_template "itil/sidepanel/get_ticket_form"
    end

    it 'should not render any format if format is other than widget or sidepanel' do
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id, subject: Faker::Lorem.sentence(word_count: 4) })
      get :new, params: { id: test_ticket.display_id }, format: :all
      assert_response 406
      response.body.should =~ /The response format you were looking for isn't supported/
    end

    it "should redirect the edit page access" do
       get :edit, params: { :id => @test_ticket.display_id }
       response.body.should be_eql "<html><body>You are being <a href=\"#{helpdesk_ticket_url(@test_ticket)}\">redirected</a>.</body></html>"
    end

    it "should render error when an edit for a ticket fails for xml format" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id, :helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                                                         :priority => "13"} }, :format => :xml
      response.body.should =~ /error/
    end

    it "should render error when an edit for a ticket fails for html format" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id, :helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                                                         :priority => "13"} }, :format => :html
      flash[:notice].should be_eql("The ticket could not be updated.")
    end

    it "should edit a ticket for xml format" do
      now = (Time.now.to_f*1000).to_i
      put :update, params: { :id => @test_ticket.display_id,
                   :helpdesk_ticket => { :email => Faker::Internet.email,
                                         :requester_id => "",
                                         :subject => "Edit Ticket #{now}",
                                         ticket_type: SpecConstants::QUESTION,
                                         :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal],
                                         :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                         :priority => "3",
                                         :group_id => "",
                                         :responder_id => "",
                                         :ticket_body_attributes => {"description_html"=>"<p>Editing...</p>"}
                                        } }, :format => :xml
      @account.tickets.find_by(subject: "Edit Ticket #{now}").should be_an_instance_of(Helpdesk::Ticket)
    end

    it "should update a ticket's properties" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       helpdesk: { tags: 'tag1,tag2'},
                                       :id => @test_ticket.display_id
                                      }
      updated_ticket = @account.tickets.find(@test_ticket.id)
      updated_ticket.ticket_type.should be_eql(SpecConstants::LEAD)
      updated_ticket.source.should be_eql(9)
    end

    it "should keep ticket group to as it is while updating a ticket's group to 0" do
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      expect(test_ticket.group_id).to be_nil
      put :update, params: { helpdesk_ticket: { group_id: 0,
                                        status: ::Ticket::TicketField::TicketStatus::OPEN
                                      },
                     id: test_ticket.display_id }, format: :json
      ticket_from_db = @account.tickets.find(test_ticket.id)
      expect(ticket_from_db.group_id).to be_nil
    end

    it 'should thrown access denied error if worksapce id is invalid' do
      test_ticket = create_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets) })
      add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      put :update, params: { helpdesk_ticket: { workspace_id: Faker::Number.number(digits: 3), group_id: 1, status: ::Ticket::TicketField::TicketStatus::OPEN }, id: test_ticket.display_id }, format: :json
      expect(JSON.parse(response.body)['access_denied']).to be_truthy
    end

    it "should keep ticket group to as it is while updating a ticket's group to non-integer value" do
      test_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      expect(test_ticket.group_id).to be_nil
      put :update, params: { helpdesk_ticket: { group_id: "test",
                                        status: ::Ticket::TicketField::TicketStatus::OPEN
                                      },
                     id: test_ticket.display_id }, format: :json
      ticket_from_db = @account.tickets.find(test_ticket.id)
      expect(ticket_from_db.group_id).to be_nil
    end

    it "should update a ticket's properties for xml format" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       helpdesk: { tags: 'tag1'},
                                       :id => @test_ticket.display_id }, format: :xml
      updated_ticket = @account.tickets.find(@test_ticket.id)
      updated_ticket.ticket_type.should be_eql(SpecConstants::LEAD)
      updated_ticket.source.should be_eql(9)
    end

    it "should fail updating the ticket's properties as the status is blank" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { priority: "4",
                                                             status: "",
                                                             source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             group_id: "",
                                                             responder_id: ""
                                                            },
                                       id: @test_ticket.display_id }, format: :html
        expect(flash[:error]).to be_eql(I18n.t("change_deleted_status_msg"))
    end

    it "should fail updating a ticket's properties in html format" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { priority: "",
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: TicketConstants::SOURCES.length + 1,
                                                             ticket_type: "",
                                                             group_id: "",
                                                             responder_id: ""
                                                            },
                                       id: @test_ticket.display_id }, format: :html
        expect(flash[:notice]).to be_eql(I18n.t(:'flash.general.update.failure', :human_name => "ticket".humanize.downcase))
    end

    it "should fail updating a ticket's properties in json format" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { priority: "",
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: TicketConstants::SOURCES.length + 1,
                                                             ticket_type: "",
                                                             group_id: "",
                                                             responder_id: ""
                                                            },
                                       id: @test_ticket.display_id }, format: :json
      expect(response.body).to include("Source #{I18n.t("activerecord.errors.messages.inclusion")}")
    end

     it "should fail updating a ticket's properties in nmobile format" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { priority: "",
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: TicketConstants::SOURCES.length + 1,
                                                             ticket_type: "",
                                                             group_id: "",
                                                             responder_id: ""
                                                            },
                                       id: @test_ticket.display_id }, format: :nmobile
      expect(response.body).to include("Source #{I18n.t("activerecord.errors.messages.inclusion")}")
    end

    it "should fail updating a ticket's properties in xml format" do
      put :update_ticket_properties, params: { :helpdesk_ticket => { priority: "",
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: TicketConstants::SOURCES.length + 1,
                                                             ticket_type: "",
                                                             group_id: "",
                                                             responder_id: ""
                                                            },
                                       id: @test_ticket.display_id }, format: :xml
      expect(response.body).to include("Source #{I18n.t("activerecord.errors.messages.inclusion")}")
    end

    it "should update a ticket's properties for xml format" do
      @account.features.ml_tfs.create
      @test_ticket.show_ml_tfs = true
      @test_ticket.ml_tfs_attributes[:fields]= {status: ""}
      @test_ticket.save
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => @test_ticket.display_id }, :format => :xml
      updated_ticket = @account.tickets.find(@test_ticket.id)
      updated_ticket.status.should be_eql(3)
    end

    it "should render error when an edit for a ticket's properties fail for xml format" do
      test_ticket = create_ticket({ status: 2 })
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "14",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => test_ticket.display_id }, :format => :xml
      response.body.should =~ /error/
    end

    it "should render error when an edit for a ticket's properties fail for json format" do
      test_ticket = create_ticket({ status: 2 })
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "14",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => test_ticket.display_id }, :format => :json
      response.body.should =~ /errors/
      response.body.should =~ /Priority should be a valid priority/
    end

    it "should render error when an edit for a ticket's properties fail for nmobile format" do
      test_ticket = create_ticket({ status: 2 })
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "14",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => test_ticket.display_id }, format: :nmobile
      response.body.should =~ /errors/
      response.body.should =~ /Priority should be a valid priority/
    end

    it "should render error when an edit for a ticket's properties fail" do
      test_ticket = create_ticket({ status: 2 })
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "14",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => test_ticket.display_id
                                      }
      expect(flash[:notice]).to eq("The ticket could not be updated.")
      expect(response).to have_http_status(302)
    end

    it "should update a ticket's properties with agent collision feature" do
      @account.features.agent_collision.create
      test_ticket = create_ticket
      put :update_ticket_properties, params: { :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => test_ticket.display_id
                                      }
      @account.features.agent_collision.destroy
      updated_ticket = @account.tickets.find(test_ticket.id)
      updated_ticket.ticket_type.should be_eql(SpecConstants::LEAD)
      updated_ticket.source.should be_eql(9)
    end

    it "should update the due date of a ticket" do
      due_date = (Time.now+10.days).to_date.strftime("%a %b %d %Y %H:%M:%S")
      put :change_due_by, params: { :due_date_options => "specific",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => due_date,
                            :id => @test_ticket.display_id
                          }
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should update the due date of a ticket for nmobile format" do
      due_date = (Time.now+10.days).to_date.strftime("%a %b %d %Y %H:%M:%S")
      put :change_due_by, params: { due_date_options: "specific",
                              due_by_hour: "3",
                              due_by_minute: "00",
                              due_by_am_pm: "PM",
                              due_by_date_time: due_date,
                              id: @test_ticket.display_id }, format: :nmobile
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should update the due date of a ticket to end of the day" do
      due_date = Time.zone.now.end_of_day
      put :change_due_by, params: { :due_date_options => "today",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => due_date,
                            :id => @test_ticket.display_id
                          }
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should update the due date of a ticket to end of the next day" do
      due_date = Time.zone.now.tomorrow.end_of_day
      put :change_due_by, params: { :due_date_options => "tomorrow",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => due_date,
                            :id => @test_ticket.display_id
                          }
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should update the due date of a ticket to end of the week" do
      due_date = Time.zone.now.end_of_week
      put :change_due_by, params: { :due_date_options => "thisweek",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => due_date,
                            :id => @test_ticket.display_id
                          }
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should update the due date of a ticket to end of the next week" do
      due_date = Time.zone.now.next_week.end_of_week
      put :change_due_by, params: { :due_date_options => "nextweek",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => due_date,
                            :id => @test_ticket.display_id
                          }
      @account.tickets.find(@test_ticket.id).due_by.to_date.should be_eql(due_date.to_date)
    end

    it "should not update the due date of a ticket" do
      ticket =  @account.tickets.find(@test_ticket.id)
      old_due_date = ticket.due_by.to_date
      new_due_date = (Time.now - 4000.years).to_date.strftime("%a %b %d %Y %H:%M:%S")
      put :change_due_by, params: { :due_date_options => "specific",
                            :due_by_hour => "3",
                            :due_by_minute => "00",
                            :due_by_am_pm => "PM",
                            :due_by_date_time => new_due_date,
                            :id => @test_ticket.display_id
                          }
      ticket.due_by.to_date.should_not be_eql(new_due_date.to_date)
      ticket.due_by.to_date.should be_eql(old_due_date.to_date)
    end

    it "should save draft for a ticket" do
      draft_key = Redis::RedisKeys::HELPDESK_REPLY_DRAFTS % { account_id: @account.id, user_id: @agent.id,
                                                              ticket_id: @test_ticket.id }
      post :save_draft, params: { :draft_data => "<p>Testing save_draft</p>", :id => @test_ticket.display_id }
      get_tickets_redis_key(draft_key).should be_eql("<p>Testing save_draft</p>")
    ensure
      remove_tickets_redis_key(draft_key)
    end

     it "should clear draft for a ticket" do
      draft_key = Redis::RedisKeys::HELPDESK_REPLY_DRAFTS % { account_id: @account.id, user_id: @agent.id,
                                                              ticket_id: @test_ticket.id }
      post :save_draft, params: { :draft_data => "<p>Testing save_draft</p>", :id => @test_ticket.display_id }
      get_tickets_redis_key(draft_key).should be_eql("<p>Testing save_draft</p>")
      post :clear_draft, params: { :draft_data => "<p>Testing save_draft</p>", :id => @test_ticket.display_id }
      get_tickets_redis_key(draft_key).should_not be_eql("<p>Testing save_draft</p>")
     ensure
      remove_tickets_redis_key(draft_key)
    end

    it "should catch exception if setting redis key fails during save draft" do
      draft_key = Redis::RedisKeys::HELPDESK_REPLY_DRAFTS % { account_id: @account.id, user_id: @agent.id,
                                                              ticket_id: @test_ticket.id }
      allow_any_instance_of(Helpdesk::TicketsController).to receive(:set_tickets_redis_key).and_raise(StandardError)
      post :save_draft, params: { :draft_data => "<p>Testing save_draft</p>", :id => @test_ticket.display_id }
      get_tickets_redis_key(draft_key).should_not be_eql("<p>Testing save_draft</p>")
    ensure
      remove_tickets_redis_key(draft_key)
    end

    it "should execute a scenario" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = @account.scn_automations.find_by(name: "Mark as #{SpecConstants::FEATURE_REQUEST}")
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should execute a scenario for adding task" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule(:account_id => @account.id,
                                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], :user_ids=>[@agent.id]},
                                        :action_data => [{:name=> "add_task", :value=>"3"}, {:name=>"ticket_type", :value=>"Service Request"}, {:name=>"group_id", :value=>3}]
                                      )
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should execute a scenario for adding comments" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule(:account_id => @account.id,
                                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], :user_ids=>[@agent.id]},
                                        :action_data => [{:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"},
                                          {:name=>"ticket_type", :value=>"Service Request"}, {:name=>"group_id", :value=>3}]
                                      )
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should execute a scenario for email sending action" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule(:account_id => @account.id,
                                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], :user_ids=>[@agent.id]},
                                        :action_data => [{:name=> "send_email_to_requester", :value=>"send_email_to_requester"}, {:name=>"ticket_type", :value=>"Service Request"}, {:name=>"group_id", :value=>3}]
                                      )
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should execute a scenario for adding both tasks and comments" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = create_scn_automation_rule(:account_id => @account.id,
                                        :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users], :user_ids=>[@agent.id]},
                                        :action_data => [{:name=> "add_task", :value=>"3"},
                                          {:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"}, {:name=> "add_comment", :value=>"3"},
                                          {:name=> "send_email_to_requester", :value=>"send_email_to_requester"}, {:name=>"ticket_type", :value=>"Service Request"}, {:name=>"group_id", :value=>3}]
                                      )
      put :execute_scenario, params: { :scenario_id => scenario.id, :id => scenario_ticket.display_id }
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should rexecute a scenario for js format" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = @account.scn_automations.find_by(name: "Mark as #{SpecConstants::FEATURE_REQUEST}")
      put :execute_scenario, params: { :id => scenario_ticket.display_id, :scenario_id => scenario.id }, :format => :js
      @account.tickets.find(scenario_ticket.id).ticket_type.should be_eql(SpecConstants::FEATURE_REQUEST)
    end

    it "should return failure message if a scenario execution fails" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = @account.scn_automations.find_by(name: "Mark as #{SpecConstants::FEATURE_REQUEST}")
      allow_any_instance_of(ScenarioAutomation).to receive(:visible_to_me?).and_return(false)
      put :execute_scenario, params: { :id => scenario_ticket.display_id, :scenario_id => scenario.id }
      expect(flash[:warning]).to eq(I18n.t('admin.automations.failure'))
    end

     it "should return failure message if a scenario execution fails in nmobile format" do
      @request.env['HTTP_REFERER'] = 'sessions/new'
      scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      scenario = @account.scn_automations.find_by(name: "Mark as #{SpecConstants::FEATURE_REQUEST}")
      allow_any_instance_of(ScenarioAutomation).to receive(:visible_to_me?).and_return(false)
      put :execute_scenario, params: { id: scenario_ticket.display_id, scenario_id: scenario.id }, format: :nmobile
      expect(flash[:warning]).to eq(I18n.t('admin.automations.failure'))
      expect(json_response["failure"]).to be(true)
    end

    it "should close a ticket without notifying the customer on shift_close_ticket+Close" do
      shift_close_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      put :update_ticket_properties,params:  { :helpdesk_ticket => { :priority => "1",
                                                             :status => ::Ticket::TicketField::TicketStatus::CLOSED,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                                             ticket_type: SpecConstants::QUESTION,
                                                             :group_id => "",
                                                             :responder_id => ""
                                                            },
                                       :helpdesk => {"tags"=>""},
                                       :disable_notification => "true",
                                       :redirect => "true",
                                       :id => shift_close_ticket.display_id
                                      }
      @account.tickets.find(shift_close_ticket.id).status.should be_eql(5)
    end

    it 'should close a ticket without enqueuing Survey Matcher on shift_close_ticket+Close' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      shift_close_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      put :update_ticket_properties, params:  { helpdesk_ticket: { priority: '1',
                                                             status: ::Ticket::TicketField::TicketStatus::CLOSED,
                                                             source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                                             ticket_type: SpecConstants::QUESTION,
                                                             group_id: '',
                                                             responder_id: '' },
                                       helpdesk: { 'tags' => '' },
                                       disable_notification: 'true',
                                       redirect: 'true',
                                       id: shift_close_ticket.display_id
                                      }
      @account.tickets.find(shift_close_ticket.id).status.should be_eql(5)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
    end

    it 'should close a ticket without enqueuing Survey Matcher if skip notification is set' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original

      shift_close_ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      shift_close_ticket.skip_survey_notification = true

      RSpec::Mocks.space.proxy_for(SidekiqWorker).reset
      put :update_ticket_properties, params: {
        helpdesk_ticket: {
          priority: '1',
          status: ::Ticket::TicketField::TicketStatus::CLOSED,
          source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
          ticket_type: SpecConstants::QUESTION,
          group_id: '',
          responder_id: ''
        },
        helpdesk: { 'tags' => '' },
        redirect: 'true',
        id: shift_close_ticket.display_id
      }

      @account.tickets.find(shift_close_ticket.id).status.should be_eql(5)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
    end

    # Ticket Quick Assign Triplet

    it "should quick-assign an agent to a ticket" do
      new_agent = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      new_ticket = create_ticket
      patch :quick_assign, params: { assign: "agent", value: new_agent.id, id: new_ticket.display_id,
                             disable_notification: false, _method: "put" }
      response.body.should include("\"success\":true")
      @account.tickets.find(new_ticket.id).responder_id.should be_eql(new_agent.id)
    end

    it "should quick-assign status and close the ticket" do
      patch :quick_assign, params: { assign: "status", value: 5, id: @test_ticket.display_id }
      response.body.should include("\"success\":true")
      @account.tickets.find(@test_ticket.id).status.should be_eql(5)
    end

    it 'should quick-assign status and close the ticket and enqueuing SurveyMatcher if disable notification is not set' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      patch :quick_assign, params: { assign: 'status', value: 5, id: @test_ticket.display_id, disable_notification: false }
      @account.tickets.find(@test_ticket.id).status.should be_eql(5)
      expect(SidekiqWorker).to have_received(:enqueue).with(Csat::SurveyMatchWorker, anything)
    end

    it 'should quick-assign status and close the ticket and does not enqueue SurveyMatcher if disable notification is set' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      patch :quick_assign, params: { assign: 'status', value: 5, id: @test_ticket.display_id, disable_notification: true }
      @account.tickets.find(@test_ticket.id).status.should be_eql(5)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
    end

    it "should quick-assign priority of a ticket" do
      patch :quick_assign, params: { assign: "priority", value: 3, id: @test_ticket.display_id }
      response.body.should include("\"success\":true")
      @account.tickets.find(@test_ticket.id).priority.should be_eql(3)
    end

    it "should fail quick assigning status to resolved when mandatory fields empty" do
      allow_any_instance_of(Helpdesk::TicketsController).to receive(:mandatory_fields_validation).and_return(false)
      patch :quick_assign, params: { assign: "status", value: 4, id: @test_ticket.display_id }
      response.body.should include("\"success\":false")
    end

    it 'should not quick-assign if assign params is other than priority, status and agent field' do
      new_ticket = create_ticket
      expect(controller).not_to receive(:mandatory_fields_validation)
      patch :quick_assign, params: { assign: 'subject', value: Faker::Lorem.words(number: 10).join(" "), id: new_ticket.display_id,
                             disable_notification: false, _method: 'put' }
      assert_response 204
      expect(JSON.parse(response.body)).to be_nil
    end

    it 'should unassign agent via quick-assing' do
      new_ticket = create_ticket({ responder_id: @agent.id })
      expect(new_ticket.responder.present?).to be_truthy
      patch :quick_assign, params: { assign: 'agent', value: '-', id: new_ticket.display_id,
                             disable_notification: false, _method: "put" }
      new_ticket.reload
      assert_response 200
      expect(new_ticket.responder).to be_nil
    end

    it 'should render closure rule validation error in native_mobile case' do
      parent_tkt = create_ticket
      child_tkt = create_ticket({
                    requester_id: @agent.id,
                    subject: "#{parent_tkt.subject}_child_tkt",
                    status: ::Ticket::TicketField::TicketStatus::OPEN })
      parent_tkt.minor_tickets_association.build(minor_ticket_id: child_tkt.id)
      parent_tkt.save
      allow(controller).to receive(:is_native_mobile?).and_return(true)
      patch :quick_assign, params: { assign: 'status', value: 4, id: parent_tkt.display_id,
                             disable_notification: false, _method: "put" }
      resp = JSON.parse(response.body)
      assert_response 200
      expect(resp['success']).to be_falsey
      expect(resp['closure_rules_errors'][0]['error_type']).to eq('check_child_tickets_closed_or_resolved')
      expect(resp['mandatory_fields_error']).to be_nil
    end

    # Ticket Top Nav Bar

    it "should assign multiple tickets to the current user" do
      pick_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      pick_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :pick_tickets, params: { :id => "multiple",
                           :ids => ["#{pick_ticket1.display_id}", "#{pick_ticket2.display_id}"]}
      picked_tickets = @account.tickets.where(responder_id: @agent.id).map(&:id)
      picked_tickets.include?(pick_ticket1.id).should be_truthy
      picked_tickets.include?(pick_ticket2.id).should be_truthy
    end

    it "should assign multiple tickets to the current user - nmobile" do
      pick_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      pick_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :pick_tickets, format: :nmobile, params: { id: "multiple",
                           :ids => ["#{pick_ticket1.display_id}", "#{pick_ticket2.display_id}"]}
      picked_tickets = @account.tickets.where(responder_id: @agent.id).map(&:id)
      picked_tickets.include?(pick_ticket1.id).should be_truthy
      picked_tickets.include?(pick_ticket2.id).should be_truthy
    end

    it 'should not assign ticket to user if br validation is failed' do
      group = create_group(@account, workspace_id: Workspace.primary_workspace.display_id)
      pick_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      pick_ticket2 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, group)
      pick_ticket3 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
      pick_ticket1.priority = nil
      allow(pick_ticket1).to receive(:set_bh_policy).and_return(nil)
      pick_ticket1.save(validate: false)
      br_create_options = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, module_type: 1, form_type: 2, flags: 13, rule_data: ({ form_type: 2, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: (['priority']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }) }
      create_business_rule(br_create_options)
      put :pick_tickets, format: :nmobile, params: { id: "multiple",
                           ids: ["#{pick_ticket1.display_id}", "#{pick_ticket2.display_id}", "#{pick_ticket3.display_id}"] }
      expect(flash['bulk_failed_items_hash'][:invalid_business_rules_tkts]).to eq([pick_ticket1.display_id])
      expect(flash['bulk_failed_items_hash'][:invalid_agent_group_items]).to eq([pick_ticket2.display_id])
      picked_tickets = @account.tickets.where(responder_id: @agent.id).map(&:id)
      picked_tickets.include?(pick_ticket1.id).should be_falsey
      picked_tickets.include?(pick_ticket2.id).should be_falsey
      picked_tickets.include?(pick_ticket3.id).should be_truthy
    end

    it 'should fail to assign ticket if ticket got assigned with invalid groupid' do
      pick_ticket1 = create_ticket
      allow_any_instance_of(Helpdesk::Ticket).to receive(:group_id).and_return(Faker::Number.number(digits: 4))
      put :pick_tickets, format: :nmobile, params: { id: "multiple", ids: ["#{pick_ticket1.display_id}"] }
      assert_response 200
      expect(JSON.parse(response.body)['invalid_agent_group_items']).to eq([pick_ticket1.display_id])
    end

    it 'should fail to assign ticket if unprivileged_tickets is there' do
      pick_ticket1 = create_ticket
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets) })
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      allow(controller).to receive(:check_privilege).and_return(true)
      allow(controller).to receive(:current_user).and_return(restricted_agent)
      put :pick_tickets, format: :nmobile, params: { id: "multiple", ids: ["#{pick_ticket1.display_id}"] }
      assert_response 200
      expect(JSON.parse(response.body)['unprivileged_tickets']).to eq([pick_ticket1.display_id])
    end

    it "should assign multiple tickets to a specific agent" do
      new_agent = add_agent(@account, {  :name => Faker::Name.name,
                                        :email => Faker::Internet.email,
                                        :active => 1,
                                        :role => SpecConstants::DEFAULT_USER_ROLE,
                                        :agent => 1,
                                        :ticket_permission => 1,
                                        :role_ids => ["#{@account.roles.first.id}"] })

      assign_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      assign_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :assign, params: { :id => "multiple", :responder_id => new_agent.id,
                    :ids => ["#{assign_ticket1.display_id}", "#{assign_ticket2.display_id}"]}
      assigned_tickets = @account.tickets.where(responder_id: new_agent.id).map(&:id)
      assigned_tickets.include?(assign_ticket1.id).should be_truthy
      assigned_tickets.include?(assign_ticket2.id).should be_truthy
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should fallback to root path if failure occured during ticket assing' do
    #   assign_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    #   assign_ticket1.priority = nil
    #   br_create_options = { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, module_type: 1, form_type: 2, rule_data: ({ form_type: 2, user_type: 1, rule_type: 3, action_data: ({ action: ([{ name: (['priority']), property: 'mandate' }]) }), condition_data: ({ all: nil }) }) }
    #   create_business_rule(br_create_options)
    #   assign_ticket1.save(validate: false)
    #   @request.env['HTTP_REFERER'] = 'sessions/new'
    #   put :assign, params: { id: "multiple", responder_id: @agent.id, ids: ["#{assign_ticket1.display_id}"] }
    #   assert_response 302
    #   response.body.should =~ /localhost.freshgenie.comsessions/
    # end

    it "should assign multiple tickets to logged in agent" do
      assign_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :assign, params: { :id => "multiple",
                    :ids => ["#{assign_ticket1.display_id}"]}
      assigned_tickets = @account.tickets.where(responder_id: @agent.id).map(&:id)
      assigned_tickets.include?(assign_ticket1.id).should be_truthy
    end

    it "should allow a group agent to assign tickets that are visible to him to others in the group" do
      test_group = create_group(@account, {:name => "Group-Bulk -Test1 #{Time.now}"})
      test_role = create_ticket_group_role
      group_role_arr = [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      group_user_1 = add_agent(@account, { :name => Faker::Name.name,
                                              :email => Faker::Internet.email,
                                              :active => 1,
                                              role: SpecConstants::DEFAULT_USER_ROLE,
                                              :agent => 1,
                                              :ticket_permission => 2,
                                              :role_ids => [test_role.id] ,
                                              user_roles_attributes: group_role_arr,
                                              :group_id => test_group.id  })
      group_user_2 = add_agent(@account, { :name => Faker::Name.name,
                                              :email => Faker::Internet.email,
                                              :active => 1,
                                              role: SpecConstants::DEFAULT_USER_ROLE,
                                              :agent => 1,
                                              :ticket_permission => 1,
                                              :role_ids => [@account.roles.first.id],
                                              group_id: test_group.id })
      global_agent_ticket = create_ticket({ :status => 2 , :responder_id => @agent.id })
      global_group_ticket = create_ticket({ :status => 2 },@group)
      group_agent_ticket = create_ticket({ :status => 2 , :responder_id =>group_user_1.id }, test_group)
      local_group_ticket = create_ticket({ :status => 2 },test_group)
      log_in(group_user_1)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :assign, params: { :id => "multiple", :responder_id=>group_user_2.id,:ids => [global_agent_ticket.display_id,global_group_ticket.display_id,group_agent_ticket.display_id, local_group_ticket.display_id] }
      expect(@account.tickets.find(global_agent_ticket.id).responder_id).to eql(@agent.id)
      expect(@account.tickets.find(global_group_ticket.id).responder_id).to eql(nil)
      expect(@account.tickets.find(group_agent_ticket.id).responder_id).to eql(group_user_2.id)
      expect(@account.tickets.find(local_group_ticket.id).responder_id).to eql(group_user_2.id)
    end

    # it "should close multiple tickets for mobile format" do
    #   Sidekiq::Worker.clear_all
    #   close_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
    #   close_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
    #   @request.env['HTTP_REFERER'] = 'sessions/new'
    #   put :close_multiple, { :id => "multiple",
    #                          :ids => ["#{close_ticket1.display_id}", "#{close_ticket2.display_id}"],
    #                          :format => :mobile }
    #   closed_tickets = @account.tickets.where(status: 5).map(&:id)
    #   closed_tickets.include?(close_ticket1.id).should be_truthy
    #   closed_tickets.include?(close_ticket2.id).should be_truthy
    #   expect(Sidekiq::Worker.jobs[Ticket::TicketBulkClosure].size).to eq(1)
    # end

    it "should close multiple tickets" do
      close_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      close_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      Sidekiq::Worker.clear_all
      @request.env['HTTP_REFERER'] = 'sessions/new'
      Sidekiq::Testing.inline! do
        put :close_multiple, params: { id: 'multiple',
                               ids: ["#{close_ticket1.display_id}", "#{close_ticket2.display_id}"]}
      end
      assert_response 302
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should rescue error if any exception occured during validate_business_rules' do
    #   close_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    #   expect(controller).to receive(:validate_business_rules).and_raise('Exception')
    #   expect(NewRelic::Agent).to receive(:notice_error)
    #   put :close_multiple, params: { id: 'multiple', ids: ["#{close_ticket1.display_id}"] }
    #   assert_response 302
    #   closed_tickets = @account.tickets.where(status: 5).map(&:id)
    #   expect(closed_tickets.size).to eq(0)
    # end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should do nothing if item is already in closed state' do
    #   close_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::CLOSED })
    #   expect(controller).not_to receive(:validate_business_rules)
    #   put :close_multiple, params: { id: 'multiple', ids: ["#{close_ticket1.display_id}"] }
    #   closed_tickets = @account.tickets.where(status: 5).map(&:id)
    #   assert_response 302
    #   expect(closed_tickets.size).to eq(1)
    # end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should not allow to close ticket if user don\'t have edit_ticket_properties privilige' do
    #   close_ticket1 = create_ticket
    #   allow(controller).to receive(:filter_edit_privileged_param_ids).and_return(true)
    #   controller.instance_variable_set('@unprivileged_ids', [])
    #   allow(controller).to receive(:check_privilege).and_return(true)
    #   role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets) })
    #   restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
    #   allow(controller).to receive(:current_user).and_return(restricted_agent)
    #   expect(controller).not_to receive(:mandatory_fields_validation)
    #   put :close_multiple, params: { id: 'multiple', ids: ["#{close_ticket1.display_id}"]}
    #   assert_response 302
    #   closed_tickets = @account.tickets.where(status: 5).map(&:id)
    #   expect(closed_tickets.size).to eq(0)
    # end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should failed to close the ticket' do
    #   close_ticket1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN })
    #   close_ticket1.priority = 7
    #   close_ticket1.save(validate: false)
    #   put :close_multiple, params: { id: 'multiple', ids: ["#{close_ticket1.display_id}"]}
    #   assert_response 302
    #   closed_tickets = @account.tickets.where(status: 5).map(&:id)
    #   expect(closed_tickets.size).to eq(0)
    # end

    context "when format is mobile" do
      before do
        @account.reload
        api_login
      end

      it "should get ticket properties alone" do
         ticket_prop1 = create_ticket({ :status => 2 }, @group)
         get :show, params: { :id => ticket_prop1.display_id ,:prop_only => true }
         ((!response.body.include?"user")&&(!response.body.include?"helpdesk_ticket")&&(response.body.include?"ticket_properties")).should be_truthy
      end

       it "should get all ticket details" do
         ticket_prop2 = create_ticket({ :status => 2 }, @group)
         get :show, params: { :id => ticket_prop2.display_id }
         ((response.body.include?"user")&&(response.body.include?"helpdesk_ticket")&&(response.body.include?"ticket_properties")).should be_truthy
      end

      it "should bulk close multiple tickets" do
        bulk_ticket1 = create_ticket({ :status => 2 }, @group)
        bulk_ticket2 = create_ticket({ :status => 2 }, @group)
        put :close_multiple, params: { :id => "multiple",
                       :ids => ["#{bulk_ticket1.display_id}","#{bulk_ticket2.display_id}"]}
        bulk_ticket1.reload
        bulk_ticket2.reload
        expect(bulk_ticket1.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        expect(bulk_ticket2.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end

      it "should not bulk close multiple tickets with custom arguments and it should return the failed_ticket_ids" do
        field_alias = "multi_#{@account.id}"
        flexifield_def_entry = FactoryBot.build(
                                                  :flexifield_def_entry,
                                                  flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                  flexifield_alias: "#{field_alias}",
                                                  flexifield_name: "ffs_08",
                                                  flexifield_coltype: "text",
                                                  account_id: @account.id
                                                )
        flexifield_def_entry.save
        custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
          :name => "#{field_alias}", :field_type => "custom_text", :required => true, :visible_in_portal => true,
          :required_in_portal => true, :required_for_closure => true, :flexifield_def_entry_id => flexifield_def_entry.id)
        custom_field.save
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        @account.reload
        close_ticket1 = create_ticket({ :status => 2 ,:customField => {"#{field_alias}" => 1}})
        close_ticket2 = create_ticket({ :status => 2 ,:customField => {"#{field_alias}" => 1}})
        pre_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
        put :close_multiple, params: { :id => "multiple",
                         :ids => ["#{close_ticket1.display_id}","#{close_ticket2.display_id}"]}
        post_closed_tickets_length = @account.tickets.where(status: 5).map(&:id).length
        expect(post_closed_tickets_length).to eq(pre_closed_tickets_length)
      end

      it "should quick_assign status and throw mandatory_fields_error" do
        field_alias = "multi_#{@account.id}"
        flexifield_def_entry = FactoryBot.build(:flexifield_def_entry,
                                                 flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                 flexifield_alias: "#{field_alias}", flexifield_name: "ffs_09",
                                                 flexifield_coltype: "text", account_id: @account.id)
        flexifield_def_entry.save
        custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                          name: "#{field_alias}", field_type: "custom_text", required: true, visible_in_portal: true,
                                          required_in_portal: true, required_for_closure: true, flexifield_def_entry_id: flexifield_def_entry.id)
        custom_field.save
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        @account.reload
        close_ticket1 = create_ticket({ status: 2 , customField: {"#{field_alias}" => 1}})
        patch :quick_assign, params: {id: "#{close_ticket1.display_id}", assign: "status", value: 5}
        json_response.should include("success", "mandatory_fields_error")
        json_response["mandatory_fields_error"]["error_value"].should be_eql(I18n.t("closure_rules.ticket_errors.mandatory_fields"))
      end

      it "should quick_assign status" do
        patch :quick_assign, params: { assign: "status", value: 5, id: @test_ticket.display_id }
        json_response.each do |inside_response|
          inside_response.should_not include("error_message")
        end
      end

    it "should return tickets for tickets created today in created at filter for nmobile format" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, format: "nmobile"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

   end

    it "should mark multiple tickets as spam" do
      spam_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      spam_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :spam, params: { :id => "multiple",
                   :ids => ["#{spam_ticket1.display_id}", "#{spam_ticket2.display_id}"]}
      spammed_tickets = @account.tickets.where(spam: 1).map(&:id)
      spammed_tickets.include?(spam_ticket1.id).should be_truthy
      spammed_tickets.include?(spam_ticket2.id).should be_truthy
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should mark the ticket as spam and render empty user_list' do
    #   spam_ticket1 = create_ticket
    #   allow_any_instance_of(User).to receive(:is_real_customer?).and_return(false)
    #   put :spam, format: :nmobile, params: { id: "multiple",
    #                ids: ["#{spam_ticket1.display_id}"] }
    #   assert_response 200
    #   resp = JSON.parse(response.body)
    #   expect(resp['success']).to be_truthy
    #   expect(resp['success_message']).to eq('1 Ticket flagged as spam. Undo')
    # end

    it "should empty spam" do
      spam_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      spam_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      @request.env['HTTP_REFERER'] = 'sessions/new'
      put :spam, params: { :id => "multiple",
                   :ids => ["#{spam_ticket1.display_id}", "#{spam_ticket2.display_id}"]}
      delete :empty_spam, params: { :id => "multiple",
                   :ids => ["#{spam_ticket1.display_id}", "#{spam_ticket2.display_id}"]}
      spammed_tickets = @account.tickets.where(spam: 1).map(&:id)
      spammed_tickets.should eql([])
    end

    it "should delete multiple tickets" do
      Sidekiq::Worker.clear_all
      del_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      del_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      Sidekiq::Testing.inline! do
        delete :destroy, params: { id: 'multiple',
                           ids: ["#{del_ticket1.display_id}", "#{del_ticket2.display_id}"]}
      end
      assert_response 302
    end

  # Spam and Delete

    it "should mark a ticket as spam" do
      put :spam, params: { :id => @test_ticket.display_id }
      @test_ticket.reload
      expect(@test_ticket.spam).to be(true)
      expect(flash[:no_fade_notice]).to include("flagged as spam")
      expect(flash[:no_fade_notice]).to include("Do you want to block the requester")
    end

    it "should not be show block/delete an user message during ticket spam, if logged in user doesn't have enough privileges" do
      log_in(@restricted_agent)
      tkt = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, responder_id: @restricted_agent.id })
      put :spam, params: { :id => tkt.display_id }
      tkt.reload
      expect(tkt.spam).to be(true)
      expect(flash[:no_fade_notice]).to include("flagged as spam")
      expect(flash[:no_fade_notice]).not_to include("Do you want to block the requester")
    end

    it "should delete a ticket" do
      delete :destroy, params: { :id => @test_ticket.display_id }
      @account.tickets.find(@test_ticket.id).deleted.should be_truthy
    end

    it "should unspam a ticket from spam view" do
      tkt1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      tkt2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      spam_tkt_arr = []
      spam_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
      put :spam, params: { :id => "multiple", :ids => spam_tkt_arr }
      tkt1.reload
      tkt2.reload
      get :filter_options, params: { :filter_name => "spam" }
      put :unspam, params: { :id => "multiple", :ids => spam_tkt_arr }
      tkt1.reload
      tkt2.reload
      @account.tickets.find(tkt1.id).spam.should be false
      @account.tickets.find(tkt2.id).spam.should be false
    end

  it "should fail unspamming tickets from spam view for restricted user in html format" do
      tkt1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      tkt2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      spam_tkt_arr = []
      spam_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
      put :spam, params: { :id => "multiple", :ids => spam_tkt_arr }
      tkt1.reload
      tkt2.reload
      get :filter_options, params: { :filter_name => "spam" }
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      put :unspam, params: { :id => "multiple", :ids => spam_tkt_arr }, format: "html"
      expect(flash[:notice]).to be_eql(I18n.t("flash.general.access_denied"))
    end

    it "should fail unspamming tickets from spam view for restricted user in json format" do
      tkt1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      tkt2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      spam_tkt_arr = []
      spam_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
      put :spam, params: { :id => "multiple", :ids => spam_tkt_arr }
      tkt1.reload
      tkt2.reload
      get :filter_options, params: { :filter_name => "spam" }
      allow_any_instance_of(User).to receive(:has_ticket_permission?).and_return(false)
      put :unspam, params: { :id => "multiple", :ids => spam_tkt_arr }, format: "json"
      expect(flash[:notice]).to be_eql(I18n.t("flash.general.access_denied"))
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should fail to unspam ticket' do
    #   spam_ticket1 = create_ticket({ spam: true })
    #   spam_ticket1.priority = 7
    #   spam_ticket1.save(validate: false)
    #   put :unspam, params: { id: "multiple", ids: [spam_ticket1.display_id.to_s] }, format: :html
    #   spam_ticket1.reload
    #   assert_response 302
    #   expect(spam_ticket1.spam).to be_truthy
    # end

    it "should fetch filter options for mobile in json format" do
      get :filter_options, params: { filter_name: "new_and_my_open" }, format: :nmobile
      expect(response.body).to include("filter_options")
      expect(response.body).to include("\"name\":\"status\"","\"selected_val\":[\"2\"]")
      expect(response.body).to include("\"name\":\"responder_id\"","\"selected_val\":[\"-1\",\"0\"]")
    end

  # Tickets filter
     it "should return ticket for tickets created today in created at filter" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return ticket for tickets created today in created at filter with json format" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'json'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "json"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

     it "should return first page for when a page no that doesnt exist is given" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "today"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 100,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created yesterday" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.yesterday.beginning_of_day.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.yesterday.beginning_of_day+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "yesterday"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created within this week" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_week.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_week+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "week"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created within this month" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_month.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_month+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "month"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created within 2 months" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_day.ago(2.months).to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day.ago(2.months)+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "two_months"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created within 6 months" do
      created_at_timestamp = "#{Time.now.to_f} - #{Time.zone.now.beginning_of_day.ago(6.months).to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_day.ago(6.months)+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "six_months"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets created within mins of integer values" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now}, create_group(@account, {:name => "Tickets_list"}))
       @request.env['HTTP_ACCEPT'] = 'text/javascript'
       get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "20"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return unresolved tickets using Unresolved filter view" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "filter_name" => "unresolved",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets which are unresolved" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now}, create_group(@account, {:name => "Tickets_list"}))
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "status", operator: "is_in", ff_name: "default", value: "0"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should return tickets which have ML predictions" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.to_i}"
      ticket_created = create_ticket({
                                        status: ::Ticket::TicketField::TicketStatus::OPEN,
                                        subject: created_at_timestamp,
                                        created_at: Time.zone.now
                                      })
      ticket_created.show_ml_tfs = true
      ticket_created.save
      @request.env['HTTP_ACCEPT'] = 'text/javascript'
      get "custom_search" , params: {
        data_hash: ActiveSupport::JSON.encode([{  condition: "helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}",
                                                  operator: 'contains',
                                                  value: 'show_predicted: true'
                                              }]),
        filter_name: 'ml_predicted',
        wf_order: 'updated_at',
        wf_order_type: 'desc',
        page: 1,
        total_entries: 0,
        unsaved_view: true }, format: 'js'
      (assigns(:items).include? ticket_created).should be_truthy
      (response.body.include? created_at_timestamp).should be_truthy
    end

    it "should show the custom view save popup" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_week.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_week+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      get "custom_search" , params: {
        "data_hash" => ActiveSupport::JSON.encode([{condition: "created_at", operator: "is_greater_than", ff_name: "default", value: "week"}]),
        "filter_name" => "all_tickets",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      get :custom_view_save, :operation => "save_as"
      response.should render_template "helpdesk/tickets/customview/_new"
    end

    it 'Should show the filtered response when email and department_name are passed as query params for Tags filter' do
      begin
        ticket_ids = []
        @account.tags.destroy_all
        tag = FactoryBot.create(:tag, name: 'testfiltertag1')
        3.times do
          ticket = create_ticket
          FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
          ticket_ids << ticket.id
        end
        filter = create_filter(WfFilterHelper::TAGS_FILTER)
        result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids }.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        allow_any_instance_of(Helpdesk::Filters::CustomTicketFilter).to receive(:has_permission?).and_return(true)
        get :index, format: :json, params: { filter_key: filter.id, department_name: Account.current.departments.first.name, email: Account.current.requesters.first.email }.merge(filter.data)
        res = JSON.parse(response.body)
        expect(response).to be_successful
        expect(res.size).to eq(3)
      ensure
        @account.tags.destroy_all
      end
    end

    it 'should show the filtered response in the xml format' do
      allow_any_instance_of(User).to receive(:ticket_ui_preference).and_return(TicketConstants::CARD_VIEW)
      allow(controller).to receive(:show_ml_tfs?).and_return(true)
      @account.tags.destroy_all
      tag = FactoryBot.create(:tag, name: 'testfiltertag1')
      ticket = create_ticket
      ticket1 = create_ticket
      FactoryBot.create(:tag_uses, tag_id: tag.id, taggable_type: 'Helpdesk::Ticket', taggable_id: ticket.id)
      ticket_ids = []
      ticket_ids << { 'id' => ticket.id }
      ticket_ids << { 'id' => ticket1.id }
      allow(controller).to receive(:flash).and_return({ bulk_failed_items_hash: { 'invalid_mandatory_fields_tkts' => [ticket1.display_id], 'invalid_agent_group_items' => [Faker::Number.number(digits: 3)] }})
      filter = create_filter(WfFilterHelper::TAGS_FILTER)
      result_hash = { 'total' => 1, 'results' => ticket_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      get :index, format: :xml, params: { filter_key: filter.id, department_name: Account.current.departments.first.name, email: Account.current.requesters.first.email }.merge(filter.data)
      assert_response 200
    end

    it 'should render xml error if @response_errors is not nil' do
      controller.instance_variable_set('@response_errors', {})
      get :index, format: :xml
      assert_response 200
      response.header['Content-Type'].should include 'application/xml'
      response.body.should =~ /<errors>/
    end

    it 'should redirected page to 1 if request page is not found' do
      ticket = create_ticket
      ticket_ids = []
      ticket_ids << { 'id' => ticket.id }
      result_hash = { 'total' => 1, 'results' => ticket_ids }.to_json
      allow_any_instance_of(User).to receive(:business_agent?).and_return(true)
      filter = create_filter(WfFilterHelper::TAGS_FILTER)
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      controller.instance_variable_set('@items', [])
      allow(controller).to receive(:api_call?).and_return(true)
      allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
      get :index, format: :html, params: { filter_key: filter.id, page: 3 }.merge(filter.data)
      expect(response).to be_successful
      response.header['Content-Type'].should include 'text/html'
      response.should render_template "helpdesk/tickets/index"
    end

    it "should show the custom view edit popup" do
      created_at_timestamp = "#{Time.zone.now.to_f} - #{Time.zone.now.beginning_of_week.to_i}"
      ticket_created = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :subject => created_at_timestamp, :created_at => Time.zone.now.beginning_of_week+1.hour}, create_group(@account, {:name => "Tickets_list"}))
      get :custom_view_save, params: { operation: "edit", filter_key: 1 }
      response.body.should =~ /My Open and Pending Tickets/
      response.should render_template "helpdesk/tickets/customview/_new"
    end

    it "should display latest note for ticket" do
      tkt1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      body = "Latest note for the ticket is being displayed"
      tkt1_note = create_note({:source => tkt1.source,
                               :ticket_id => tkt1.id,
                               :body => body,
                               :user_id => @agent.id})
      tkt1.reload
      tkt1_note.reload
      get :latest_note , params: { :id => tkt1.display_id }
      response.should render_template "helpdesk/shared/_ticket_overlay"
      response.body.should =~ /#{body}/
      tkt2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      tkt2.reload
      get :latest_note , params: { :id => tkt2.display_id }
      response.should render_template "helpdesk/shared/_ticket_overlay"
      response.body.should =~ /#{tkt2.description}/
    end

    it "should display error when latest note of a non permissible ticket is accessed" do
      get :latest_note, params: { id: Faker::Number.number(digits: 3) }
      assert_response 200
      expect(response.body).to eql(I18n.t('flash.general.access_denied'))
    end

    it "should get summary of a view in json format" do
      get :summary, :format => :json
      response.header['Content-Type'].should include 'application/json'
      response.body.should =~ /view_count/
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should render unsupported view name' do
    #   get :summary, params: { view_name: 'invalid' }, format: :json
    #   assert_response 200
    #   response.header['Content-Type'].should include 'application/json'
    #   response.body.should =~ /Unsupported view name/
    # end

    it "should get summary of a view in xml format" do
      get :summary, :format => :xml
      response.header['Content-Type'].should include 'application/xml'
      response.body.should =~ /view-count/
    end

    it "should get 404 error while fetching summary of a view in any format other than json" do
      get :summary
      response.status.should eql(404)
      response.body.should =~ /The page you were looking for doesn't exist/
    end

    it "should get ticket's status" do
      tkt = create_ticket
      get :status, params: { :id => tkt.display_id }
      expect(response).to render_template("helpdesk/tickets/show/_status")
    end

    it "should get ticket's status with close status" do
      tkt = @account.tickets.first
      tkt.status = 4
      tkt.save!
      get :status, params: { id: tkt.display_id }
      expect(response).to render_template("helpdesk/tickets/show/_status")
    end

    it "should fetch all children of a ticket" do
      parent_tkt = create_ticket
      child_tkt = create_ticket({
                    :requester_id => @agent.id,
                    :subject => "#{parent_tkt.subject}_child_tkt" })
      parent_tkt.minor_tickets_association.build(:minor_ticket_id => child_tkt.id)
      parent_tkt.save
      get :fetch_all_children, params: { :id => parent_tkt.display_id }
      response.header['Content-Type'].should include 'application/json'
      response.body.should =~ /#{parent_tkt.subject}_child_tkt/
    end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should not fetch child tickets if parent ticket do not have major_incident assoc' do
    #   parent_tkt = create_ticket
    #   get :fetch_all_children, params: { id: parent_tkt.display_id }
    #   assert_response 200
    #   expect(JSON.parse(response.body)).to eq([])
    # end

    # commenting out as part of bd_logs_for_no_coverage
    # it 'should render similar tickets modal' do
    #   get :similar_tickets_details_modal
    #   assert_response 200
    #   response.body.should =~ /similar-tickets-details standlone-article-details-pane/
    # end

    it " should load reply form for note" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN})
      @account.reload
      tickets_count = @account.tickets.count
      note_body = Faker::Lorem.sentence
      note = tkt.notes.build({ :note_body_attributes => {:body => note_body} , :user_id => tkt.requester_id,
                               :incoming => true, :private => false})
      note.save_note
      get :reply_to_conv, params: { :note_id => note.id, :id => tkt.display_id }
      response.should render_template "helpdesk/tickets/show/_reply_form"
    end

    it 'should not load note if note_id is not present in params' do
      tkt = create_ticket
      allow_any_instance_of(Account).to receive(:freshcaller_linked?).and_return(true)
      expect(controller.instance_variable_get('@note')).to be_nil
      get :reply_to_conv, params: { id: tkt.display_id }
      expect(response.status).to eq(200)
      expect(controller.instance_variable_get('@note')).to be_nil
      response.should render_template "helpdesk/tickets/show/_reply_form"
    end

    it "should load the next and previous tickets of a ticket" do
      ticket_1 = create_ticket
      ticket_2 = create_ticket
      ticket_3 = create_ticket
      get :index
      response.should render_template "helpdesk/tickets/index"
      get :prevnext, params: { :id => ticket_2.display_id }
      assigns(:previous_ticket).to_i.should eql ticket_1.display_id
      assigns(:next_ticket).to_i.should eql ticket_3.display_id
    end

    it "should load the next ticket of a ticket from the adjacent page" do
      begin
        allow_any_instance_of(Helpdesk::TicketsController).to receive(:card_view?).and_return(true)
        get :index
        response.should render_template "helpdesk/tickets/index"
        ticket = assigns(:items).first
        ticket_ids = []
        30.times do
          ticket = create_ticket
          (ticket_ids << ticket.id)
        end
        result_hash = { 'total' => ticket_ids.count, 'results' => ticket_ids}.to_json
        req_client = Response.new('')
        req_client.status = 200
        req_client.body = result_hash
        allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
        get :index
        response.should render_template "helpdesk/tickets/index"
        last_ticket = assigns(:items).last
        get :prevnext, params: { id: last_ticket.display_id }
        assert_response 200
      end
    end

    it "should not set random filters in cookies" do
      random_filter_name = "random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name_random_filter_name"
      random_order_type = "random_order_type_random_order_type_random_order_type_random_order_type"
      random_order = "random_order_random_order_random_order_random_order_random_order"
      get :index, params: { filter_name: random_filter_name, wf_order_type: random_order_type, wf_order: random_order }
      cookies["filter_name"].should_not eq(random_filter_name)
      cookies["wf_order_type"].should_not eq(random_order_type)
      cookies["wf_order"].should_not eq(random_order)
    end

    it "should set proper filters in cookies" do
      cookies.clear
      get :index
      cookies["filter_name"].should eql("new_and_my_open")
      cookies["wf_order_type"].should eql("desc")
      cookies["wf_order"].should eql("created_at")
    end

    # Empty Trash
    it "should empty(delete) all tickets in trash view" do
      tkt1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      tkt2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      delete_tkt_arr = []
      items = []
      delete_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
      items.push(tkt1,tkt2)
      delete :destroy, params: { :id => "multiple", :ids => delete_tkt_arr }
      #delete :delete_forever, @items => items
      Sidekiq::Testing.inline! do
        delete :empty_trash
      end
      @account.tickets.find_by(id: tkt1.id).should be_nil
      @account.tickets.find_by(id: tkt2.id).should be_nil
    end

    # Ticket actions
    it "should split the note and as ticket" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN})
      @account.reload
      tickets_count = @account.tickets.count
      note_body = Faker::Lorem.sentence
      note = tkt.notes.build({ :note_body_attributes => {:body => note_body} , :user_id => tkt.requester_id,
                               :incoming => true, :private => false})
      note.save_note
      post :split_the_ticket, params: { :id => tkt.display_id,
          :note_id => note.id
      }
      tkt.notes.find_by(id: note.id).should be_nil
      ticket_incremented? tickets_count
      @account.tickets.last.ticket_body.description_html.should =~ /#{note_body}/
    end

    it "should get cc/to in splited ticket" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN})
      @account.reload
      note_body = Faker::Lorem.sentence
      current_account = @account ||= Account.current
      note = tkt.notes.build({ :to_emails =>["to1@example.com","to2@example.com"]+current_account.all_email_configs.pluck(:to_email, :reply_email).flatten,
                               :cc_emails =>["cc1@example.com","cc2@example.com"],
                               :note_body_attributes => {:body => note_body} , :user_id => tkt.requester_id,
                               :incoming => true, :private => false})
      note.save_note
      post :split_the_ticket, params: { :id => tkt.display_id,
          :note_id => note.id
      }
      ticket = @account.tickets.last
      ticket.cc_email[:cc_emails].should match_array(["to1@example.com","cc1@example.com","to2@example.com","cc2@example.com"])
    end

    it "should close a ticket" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      post :close, params: { :id => tkt.display_id }
      tkt.reload
      expect(tkt.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
    end

    it "should render failure message if closure of a ticket fails" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
      post :close, params: { :id => tkt.display_id }
      flash[:error].should be_eql(I18n.t("helpdesk.flash.closing_the_ticket_failed"))
    end

    it "should render failure message if closure of a ticket fails for nmobile format" do
      tkt = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
      post :close, params: { id: tkt.display_id }, format: :nmobile
      flash[:error].should be_eql(I18n.t("helpdesk.flash.closing_the_ticket_failed"))
      response.header['Content-Type'].should include 'application/json'
      response.body.should =~ /\"success\":false/
    end

    it "should get solution article details" do
      sol_article = create_solution_article
      get :get_solution_detail, params: { :id => sol_article.id }
      response.body.should =~ /#{sol_article.description}/
    end

    it "should clear the filter_ticket values and set new values from tags" do
      ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
      tag = ticket.tags.create(:name=> "Tag - #{Faker::Name.name}", :account_id =>@account.id)
      get :index, params: { :tag_name => tag.name, :tag_id => tag.id }
      expect(response).to be_successful
    end

    # it "should clear the filter_ticket values and set new values from company page" do
    #   company = create_company
    #   user = FactoryBot.build(:user,:name => "new_user_contact", :account => @acc, :phone => Faker::PhoneNumber.phone_number,
    #                                 :email => Faker::Internet.email, :user_role => 3, :active => true, :customer_id => company.id)
    #   user.save
    #   ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => user.id}, @group)
    #   ticket_1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
    #   get :index, :company_id => company.id
    #   response.body.should =~ /#{company.name}/
    #   response.body.should =~ /#{ticket.subject}/
    #   response.body.should =~ /##{ticket.display_id}/
    #   response.body.should_not =~ /#{ticket_1.subject}/
    # end

    it "should clear the filter_ticket values and set new values from contact page" do
      user = add_new_user(@account)
      ticket_1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => user.id}, @group)
      ticket_2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
      begin
        allow_any_instance_of(Helpdesk::TicketsController).to receive(:card_view?).and_return(true)
        get :index, params: { requester_id: user.id }
        expect(response).to be_successful
      end
    end

    # it "should clear the filter_ticket values and set new values from contact page without using cache" do
    #   user = add_new_user(@account)
    #   ticket_1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => user.id})
    #   get :index, :report_type => report_type = "agent_glance" , format: "xml"
    #   expect(response).to redirect_to support_ticket_url(ticket_1)
    #   response.body.should =~ /#{user.name}/
    #   response.body.should =~ /#{ticket_1.subject}/
    #   response.body.should =~ /#{ticket_1.display_id}/
    # end

    it "should return the paginated values" do
      ticket_1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
      ticket_2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
      tag = ticket_1.tags.create(:name=> "Tag - #{Faker::Name.name}", :account_id =>@account.id)
      tag_uses = FactoryBot.build(:tag_uses, tag_id: tag.id, taggable_type: "Helpdesk::Ticket", taggable_id: ticket_2.id)
      tag_uses.save(:validate => false)
      get 'index', params: { :tag_name => tag.name, :tag_id => tag.id }
      tickets_count = @account.tags.find(tag.id).tag_uses_count
      get :full_paginate
      assigns["ticket_count"].should eql tickets_count
      expect(response).to be_successful
    end

    it "should configure the export" do
      allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
      begin
        get :configure_export
        response.should render_template 'helpdesk/tickets/_configure_export'
        response.body.should =~ /Export as/
        response.body.should =~ /Filter tickets by/
      end
    end

    it "should export a ticket csv file" do
      create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })
      create_ticket({ :status => ::Ticket::TicketField::TicketStatus::CLOSED, :requester_id => @agent.id, :subject => Faker::Lorem.sentence(word_count: 4) })

      start_date = Date.parse((Time.now - 2.day).to_s).strftime("%d %b, %Y");
      end_date = Date.parse((Time.now).to_s).strftime("%d %b, %Y");

      Resque.inline = true
      stub_attachment_virus_check
      post :export_csv, params: { :data_hash => "[]", :format => "csv", :ticket_state_filter=>"created_at",
                        :date_filter => 30, :start_date => "#{start_date}",
                        :end_date => "#{end_date}", :export_fields => { :display_id => "Ticket Id",
                                                                        :subject => "Subject",
                                                                        :description => "Description",
                                                                        :status_name => "Status",
                                                                        :requester_name => "Requester Name",
                                                                        :requester_info => "Requester Email",
                                                                        :responder_name => "Agent",
                                                                        :created_at => "Created Time",
                                                                        :updated_at => "Last Updated Time"
                        } }
      Resque.inline = false
      expect(response.headers['Content-Type']).to eq("text/html; charset=utf-8")
      expect(flash[:info]).to eq(I18n.t("export_data.ticket_export.info"))
    end

    it "should render assign tickets to agent page" do
      post :assign_to_agent
      response.should render_template 'helpdesk/tickets/_assign_agent'
      expect(response).to be_successful
    end

    it "should render update_multiple_tickets page" do
      get :update_multiple_tickets
      response.should render_template 'helpdesk/tickets/_update_multiple'
      expect(response).to be_successful
    end

    it "should render component page" do
      ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
      get :component, params: { :component => "ticket_fields", :id => ticket.id }
      assigns["ticket"].id.should eql ticket.id
      response.should render_template 'helpdesk/tickets/show/_ticket_fields'
      expect(response).to be_successful
    end

    it "should render component page with custom fields" do
      Account.current.reload
      Account.current.features.multi_language.create
      CustomTranslate.enable!
      cus_tkt_field = create_nested_field_ticket({labels: %w(custom_parent custom_child)})
      create_sample_attachment_for_custom_fields_translation
      ticket = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, custom_field: { "#{cus_tkt_field.name}" => "value_for_custom_nested" } }, @group)
      get :component, params: { component: "ticket_fields", id: ticket.id }
      assigns["ticket"].id.should eql ticket.id
      response.should render_template 'helpdesk/tickets/show/_ticket_fields'
      response.should be_successful
    end

    it "should render requester's recent ticket page" do
      ticket = create_ticket({ requester_id:  @group_agent.id, status: ::Ticket::TicketField::TicketStatus::OPEN , created_at: Time.zone.now.beginning_of_day.ago(2.months)
                              })
      put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED , due_by: Time.zone.now.beginning_of_day.ago(20.days)},
                                        id: ticket.display_id}
      get :component, params: { component: "requester_tickets", id: ticket.id }
      assigns["ticket"].id.should eql ticket.id
      response.should render_template "helpdesk/shared/expanded/_ticket"
      expect(response).to be_successful
    end

  # Ticket Template - starts here
  describe "Ticket Template" do

    describe "Apply Template" do
      before_all { create_sample_tkt_templates }

      it "user accessible template" do
        get :apply_template, params: {:template_form=>"new_ticket", :template_id=> "#{@all_agents_template.id}",
                              :requester_email=>"dummyuser@freshdesk.com",
                              :cc_email=>"dummycc@gmail.com, dummycc1@fhdk.com" }, :format => "json"
        json_response.values.first.detect{|x| x['ticket_field']['field_name']=='subject'}.values.first["field_value"].should be_eql @all_agents_template.template_data[:subject]
      end

      it "user restricted template" do
        get :apply_template, params: {:template_form=>"new_ticket", :template_id=> "#{@grps_template.id}",
                              :requester_email=>"dummyuser@freshdesk.com",
                              :cc_email=>"dummycc@gmail.com, dummycc1@fhdk.com" }, :format => "json"
        json_response.values.first.detect{|x| x['ticket_field']['field_name']=='subject'}.values.first["field_value"].should be_nil
      end

      it "user accessible js template" do
        get :apply_template, params: {:template_form=>"new_ticket", :template_id=> "#{@all_agents_template.id}",
                              :requester_email=>Faker::Internet.email,
                              :cc_email=>"#{Faker::Internet.email}, #{Faker::Internet.email}" }, :format => "js"
        assigns(:template).should be_eql(@all_agents_template)
        assigns[:ticket].subject.should be_eql @all_agents_template.template_data[:subject]
        assigns[:ticket].source.should be_eql Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone]
      end

      it "user restricted js template" do
        get :apply_template, params: {:template_form=>"new_ticket", :template_id=> "#{@grps_template.id}",
                              :requester_email=>Faker::Internet.email,
                              :cc_email=>"#{Faker::Internet.email},#{Faker::Internet.email}" }, :format => "js"
        flash[:notice].should be_eql(I18n.t('ticket_templates.not_available'))
      end

      # commenting out as part of bd_logs_for_no_coverage
      # it 'should not get template if invalid workspace' do
      #   get :apply_template, format: :json, params: { helpdesk_ticket: { workspace_id: Faker::Number.number(digits: 4) }, template_form: 'new_ticket', template_id: "#{@grps_template.id}",
      #                         requester_email: Faker::Internet.email,
      #                         cc_email: "#{Faker::Internet.email},#{Faker::Internet.email}" }, format: 'js'
      #   assert_response 200
      #   response.body.should =~ %r{\/helpdesk\/tickets\/apply_template}
      # end

    end

  end
  # Ticket Template - ends here

  it "should restrict the access for group ticket_permission agent if the ticket is not assigned to him or his group" do
      ticket = create_ticket({requester_id:  @group_agent.id})
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(ticket))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_show')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
      response.body.should =~ /redirected/
  end

    it "should not restrict the access for group ticket_permission agent if the ticket is assigned to him" do
      ticket = create_ticket({requester_id:  @group_agent.id , responder_id: @group_agent.id})
      log_in(@group_agent)
      get :show, params: { :id => ticket.display_id }
      response.body.should =~ /#{ticket.description_html}/
    end

    it "should not show a ticket to a group restricted agent" do
    ticket = create_ticket({status: 2})
    log_in(@group_agent)
    get :show, params: { :id => ticket.display_id }
    flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
    end

    it "should restrict the access for restricted ticket_permission agent if the ticket is not assigned to him" do
      ticket = create_ticket({requester_id:  @restricted_agent.id})
      log_in(@restricted_agent)
      get :show, params: { :id => ticket.display_id }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(ticket))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_show')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
      response.body.should =~ /redirected/
    end

    it "should not restrict the access for restricted ticket_permission agent if the ticket is assigned to him" do
      ticket = create_ticket({requester_id:  @restricted_agent.id, responder_id:  @restricted_agent.id})
      log_in(@restricted_agent)
      get :show, params: { :id => ticket.display_id }
      response.body.should =~ /#{ticket.description_html}/
    end

    it "should not show a ticket to a restricted agent" do
      ticket = create_ticket({status:  2})
      log_in(@restricted_agent)
      get :show, params: { :id => ticket.display_id }
      flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
    end

    it "should not return requested tickets using Tickets I requested filter view when he does not have permission" do
      log_in(@group_agent)
      ticket_created = create_ticket({:requester_id => @group_agent.id})
      get "custom_search" , params: {
        "filter_name" => "requested_by_me",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should_not be_truthy
    end

    it "should return requested tickets using Tickets I requested filter view if ticket assigned to him" do
      ticket_created = create_ticket({requester_id: @group_agent.id, responder_id:  @group_agent.id } )
      log_in(@group_agent)
      get "custom_search" , params: {
        "filter_name" => "requested_by_me",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
    end

    it "should not return requested tickets using Tickets I requested filter view when he does not have permission" do
      log_in(@restricted_agent)
      ticket_created = create_ticket({requester_id:  @restricted_agent.id})
      get "custom_search" , params: {
        "filter_name" => "requested_by_me",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should_not be_truthy
    end

    it "should return requested tickets using Tickets I requested filter view if ticket assigned to him" do
      ticket_created = create_ticket({requester_id: @restricted_agent.id, responder_id:  @restricted_agent.id } )
      log_in(@restricted_agent)
      get "custom_search" , params: {
        "filter_name" => "requested_by_me",
        "wf_order" => "updated_at",
        "wf_order_type" => "desc",
        "page" => 1,
        "total_entries" => 0,
        "unsaved_view" => true }, :format => "js"
      (assigns(:items).include? ticket_created).should be_truthy
    end

    it "should redirect to helpdesk tickets page if a ticket is created by a group access agent " do
      log_in(@group_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @group_agent.id,
                                       :subject => "New Ticket #{now}",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(@account.tickets.find_by(subject: "New Ticket #{now}")))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_create')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
      response.body.should =~ /redirected/
    end

    it "should redirect to helpdesk tickets page if a ticket is created by a group access agent for json format" do
      log_in(@group_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @group_agent.id,
                                       :subject => "New Ticket #{now}",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"},
                                       :created_at => "invalidformat"
                                      } },
                                      :format => :json
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(@account.tickets.find_by(subject: "New Ticket #{now}")))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_create')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
      response.body.should =~ /#{view_on_portal_msg}/
    end

    it "should redirect to ticket details page if a ticket is created by a group access agent and assigned to him " do
      log_in(@group_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @group_agent.id,
                                       :subject => "New Ticket1 #{now}",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => @group_agent.id,
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
     response.body.should be_eql "<html><body>You are being <a href=\"#{helpdesk_ticket_url(@account.tickets.find_by(subject: "New Ticket1 #{now}"))}\">redirected</a>.</body></html>"
    end

    it 'should create and close the ticket' do
      log_in(@group_agent)
      now = (Time.now.to_f * 1000).to_i
      post :create, params: { helpdesk_ticket: {
                                       requester_id: @group_agent.id,
                                       subject: "New Ticket1 #{now}",
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::OPEN,
                                       priority: '1',
                                       group_id: '',
                                       responder_id: @group_agent.id,
                                       ticket_body_attributes: { description_html: '<p>Testing</p>' }
                                      }, save_and_close: true }
      last_created_ticket = Helpdesk::Ticket.last
      assert_response 302
      expect(last_created_ticket.subject).to eq("New Ticket1 #{now}")
      expect(last_created_ticket.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
    end

    it 'should create and close the ticket without enqueuing SurveyMatcher' do
      allow_any_instance_of(Account).to receive(:csat_survey_serv?).and_return(true)
      allow(SidekiqWorker).to receive(:enqueue).and_call_original
      log_in(@group_agent)
      now = (Time.now.to_f * 1000).to_i
      post :create, params: { helpdesk_ticket: {
                                       requester_id: @group_agent.id,
                                       subject: "New Ticket1 #{now}",
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::OPEN,
                                       priority: '1',
                                       group_id: '',
                                       responder_id: @group_agent.id,
                                       ticket_body_attributes: { description_html: '<p>Testing</p>' }
                                      }, save_and_close: true }
      last_created_ticket = Helpdesk::Ticket.last
      assert_response 302
      expect(last_created_ticket.subject).to eq("New Ticket1 #{now}")
      expect(last_created_ticket.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      expect(SidekiqWorker).not_to receive(:enqueue).with(Csat::SurveyMatchWorker, anything)
    end

    it 'should assign created_at and closed at timestamp for ticket states' do
      now = Time.zone.now.to_i
      dummy_text = "Testing"
      ticket_description_html = "<video src=“https://t.securityrise.com/” preload=“auto” controls=“controls” autoplay=“autoplay”></video>"
      ticket_description_html = ticket_description_html + dummy_text
      allow(controller).to receive(:convert_to_time).and_return(Time.zone.parse('2012-10-10'))
      post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                       requester_id: "",
                                       subject: "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::CLOSED,
                                       priority: "1",
                                       created_at: '2012-10-10',
                                       ticket_body_attributes: {"description_html" => ticket_description_html}
                                      }, closed_at: '2012-10-10' }, format: :json
      ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
      assert_response 200
      expect(ticket.ticket_states.created_at).to eq(Time.zone.parse('2012-10-10'))
      expect(ticket.ticket_states.closed_at).to eq(Time.zone.parse('2012-10-10'))
      expect(ticket.ticket_states.resolved_at).to eq(Time.zone.parse('2012-10-10'))
      ticket.ticket_body.description.should eql? dummy_text
    end

    it 'should rescue time format mismatch error' do
      now = Time.zone.now.to_i
      dummy_text = "Testing"
      ticket_description_html = "<video src=“https://t.securityrise.com/” preload=“auto” controls=“controls” autoplay=“autoplay”></video>"
      ticket_description_html = ticket_description_html + dummy_text
      expect(controller).to receive(:puts)
      post :create, params: { helpdesk_ticket: { email: Faker::Internet.email,
                                       requester_id: '',
                                       subject: "New Ticket #{now}",
                                       ticket_type: SpecConstants::QUESTION,
                                       source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       status: ::Ticket::TicketField::TicketStatus::CLOSED,
                                       priority: '1',
                                       created_at: '2012-10-10',
                                       ticket_body_attributes: {"description_html" => ticket_description_html}
                                      }, closed_at: '' }, format: :json
      ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
      assert_response 200
      ticket.ticket_body.description.should eql? dummy_text
    end

    it "should redirect to helpdesk tickets page if a ticket is created by a restricted access agent " do
      log_in(@restricted_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @restricted_agent.id,
                                       :subject => "New Ticket #{now}",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => "",
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(@account.tickets.find_by(subject: "New Ticket #{now}")))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_create')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
      response.body.should =~ /redirected/
    end

    it "should redirect to ticket details page if a ticket is created by a restricted access agent and assigned to him " do
      log_in(@restricted_agent)
      now = (Time.now.to_f*1000).to_i
      post :create, params: { :helpdesk_ticket => {
                                       :requester_id => @restricted_agent.id,
                                       :subject => "New Ticket1 #{now}",
                                       :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone],
                                       :status => ::Ticket::TicketField::TicketStatus::OPEN,
                                       :priority => "1",
                                       :group_id => "",
                                       :responder_id => @restricted_agent.id,
                                       :ticket_body_attributes => {"description_html"=>"<p>Testing</p>"}
                                      } }

     response.body.should be_eql "<html><body>You are being <a href=\"#{helpdesk_ticket_url(@account.tickets.find_by(subject: "New Ticket1 #{now}"))}\">redirected</a>.</body></html>"
    end

    it "should flash appropriate message when his requested ticket agent is changed from the ticket properties section" do
      log_in(@group_agent)
      ticket_created = create_ticket({requester_id: @group_agent.id, responder_id:  @group_agent.id } )
       put :update_ticket_properties, :format => 'json', params: { :xhr=>"true", :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             :group_id => "",
                                                             :responder_id => @restricted_agent.id                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => ticket_created.display_id
                                          }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(ticket_created))
      redirect_msg =  "#{I18n.t('flash.agent_as_requester.ticket_show')} #{view_on_portal_msg}"
      flash[:notice].should be_eql(redirect_msg)
    end

    it "should flash appropriate message when his requested ticket agent is changed and set redirect as true if request is xhr from the ticket properties section" do
      log_in(@group_agent)
      allow_any_instance_of(ActionController::TestRequest).to receive(:xhr?).and_return(true)
      ticket_created = create_ticket({requester_id: @group_agent.id, responder_id:  @group_agent.id } )
      put :update_ticket_properties, format: 'json', params: { xhr: 'true', helpdesk_ticket: { priority: '4',
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             group_id: '',
                                                             responder_id: @restricted_agent.id },
                                       helpdesk: { tags: ''},
                                       id: ticket_created.display_id
                                          }
      view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(ticket_created))
      redirect_msg = "#{I18n.t('flash.agent_as_requester.ticket_show')} #{view_on_portal_msg}"
      expect(JSON.parse(response.body)['redirect']).to be_truthy
      flash[:notice].should be_eql(redirect_msg)
    end

    it "should flash appropriate message when someone else's ticket agent is changed from the ticket properties section" do
      log_in(@group_agent)
      ticket_created = create_ticket({requester_id: @restricted_agent.id, responder_id:  @group_agent.id } )
       put :update_ticket_properties, :format => 'json', params: { :xhr=>"true", :helpdesk_ticket => { :priority => "4",
                                                             :status => ::Ticket::TicketField::TicketStatus::PENDING,
                                                             :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             :group_id => "",
                                                             :responder_id => @restricted_agent.id                                                            },
                                       :helpdesk => { :tags => ""},
                                       :id => ticket_created.display_id
                                          }
      flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
    end

    it "should flash appropriate message when someone else's ticket agent is changed and set redirect as true if request is xhr from the ticket properties section" do
      log_in(@group_agent)
      allow_any_instance_of(ActionController::TestRequest).to receive(:xhr?).and_return(true)
      ticket_created = create_ticket({requester_id: @restricted_agent.id, responder_id:  @group_agent.id } )
      put :update_ticket_properties, format: 'json', params: { xhr: 'true', helpdesk_ticket: { priority: '4',
                                                             status: ::Ticket::TicketField::TicketStatus::PENDING,
                                                             source: Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:'walk-up'],
                                                             ticket_type: SpecConstants::LEAD,
                                                             group_id: '',
                                                             responder_id: @restricted_agent.id },
                                       helpdesk: { tags: ""},
                                       id: ticket_created.display_id
                                          }
      flash[:notice].should be_eql(I18n.t(:'flash.general.access_denied'))
      expect(JSON.parse(response.body)['redirect']).to be_truthy
    end

    it "should include oncall details when ticket is updated and is an oncall ticket" do
      @account.features.oncall_scheduling.create
      group = create_group_with_agents(@account, { ocs_schedule_id: 15, agent_ids: [@agent.id] })
      ticket = create_ticket({}, group)
      ticket.acknowledged_by_id = @agent.id
      ticket.save
      xhr :put, :update_ticket_properties, format: :json, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::PENDING }, helpdesk: { tags: ""}, id: ticket.display_id
      expect(response).to be_successful
      response_body = JSON.parse(response.body)
      response_body.keys.should include('schedule_id', 'acknowledged_by_id', 'acknowledged_at')
      response_body['schedule_id'].should be_eql(group.ocs_schedule_id)
      response_body['acknowledged_by_id'].should be_eql(@agent.id)
      @account.features.oncall_scheduling.destroy
    end

    it 'should include oncall details but those value will be nil and include planned effort' do
      @account.features.oncall_scheduling.create
      planned_effort = Faker::Number.number(digits: 2)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:show_ml_tfs?).and_return(true)
      expect(Config).to receive(:ml_tfs_config).and_return({ fields: %w(category sub_category item_category urgency priority impact group_id), eligible_fields: %w(category sub_category item_category urgency priority impact group_id), threshold: 'high', enabled: true })
      allow_any_instance_of(Helpdesk::Ticket).to receive(:oncall_ticket?).and_return(true)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:planned_effort).and_return(planned_effort)
      ticket = create_ticket
      xhr :put, :update_ticket_properties, format: :json, set_status: ::Ticket::TicketField::TicketStatus::CLOSED, helpdesk_ticket: {}, helpdesk: { tags: ""}, id: ticket.display_id
      ticket.reload
      expect(ticket.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      expect(response).to be_successful
      response_body = JSON.parse(response.body)
      response_body.keys.should include('schedule_id', 'acknowledged_by_id', 'acknowledged_at')
      response_body['schedule_id'].should be_eql(nil)
      response_body['acknowledged_by_id'].should be_eql(nil)
      response_body['planned_effort'].should be_eql(planned_effort)
      @account.features.oncall_scheduling.destroy
    end

    it 'should update ticket properties and redirect to new helpdesk ticket path' do
      ticket = create_ticket
      xhr :put, :update_ticket_properties, format: :html, helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::PENDING }, helpdesk: { tags: ""}, id: ticket.display_id, save_and_create: true
      assert_response 302
      response.body.should =~ %r{\/helpdesk\/tickets\/new}
    end

    it "should not include oncall details when ticket is updated and is not an oncall ticket" do
      @account.features.oncall_scheduling.create
      group = create_group_with_agents(@account, { ocs_schedule_id: 1, agent_ids: [@agent.id] })
      ticket = create_ticket({}, group)
      xhr :put, :update_ticket_properties, format: 'json', helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::PENDING, group_id: nil }, helpdesk: { tags: ""}, id: ticket.display_id
      expect(response).to be_successful
      response_body = JSON.parse(response.body)
      response_body.keys.should_not include('schedule_id', 'acknowledged_by_id', 'acknowledged_at')
      @account.features.oncall_scheduling.destroy
    end

    describe '#ticket_properties' do
        before do
          @account.reload
          api_login
        end

        before_all do
           @account.ticket_fields_with_nested_fields.custom_fields.destroy_all
        end
        it "should return response for valid template id" do
            template = create_tkt_template({:name => Faker::Name.name,:account_id => @account.id,
                    :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
            get :ticket_properties, params: { template_id: template.id }, format: :nmobile
            expect(response).to be_successful
            json_response["ticket_properties"].detect { |temp| temp["ticket_field"]["field_value"] == template.template_data[:subject]}.should_not be_nil
        end

        it "should return response for invalid template id" do
            @account.ticket_templates.reload.destroy_all
            get :ticket_properties, format: :nmobile
            expect(response).to be_successful
            template_data_found = false
            json_response["ticket_properties"].each do |ticket_properties|
            template_data_found = true if !ticket_properties["ticket_field"]["field_value"].nil? && !ticket_properties["ticket_field"]["field_value"]["category_val"].nil?
            end
            expect(template_data_found).to eql(false)
        end

        it "should return response for deleted custom field" do
          create_ticket_fields
          custom_field = @account.ticket_fields_with_nested_fields.custom_fields.find_by(name: "branch_#{@account.id}")
          template = create_tkt_template({:name => Faker::Name.name,:account_id => @account.id,:template_data => {custom_field.name => Faker::Name.name,:requester =>Faker::Name.name,
                                          :tags => Faker::Name.name,:group => Faker::Name.name,:agent => Faker::Name.name,:department =>Faker::Name.name},
                    :accessible_attributes => {:access_type=>Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]}})
          @account.ticket_fields_with_nested_fields.custom_fields.destroy_all
          get :ticket_properties, params: { template_id: template.id }, format: :nmobile
          expect(response).to be_successful
          json_response["ticket_properties"].detect { |temp| temp["ticket_field"]["name"] == custom_field.name}.should be_nil
        end
    end

    it "should assign the responder as nil invalid group agent combo is given" do
      @account.add_feature(:agent_assignability)
      agent1 = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
      user1 = add_new_user(@account)
      ticket = create_ticket({:status => ::Ticket::TicketField::TicketStatus::OPEN, :source => Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone], :requester_id => user1.id, responder_id: agent1.id },@group)
      ticket.responder_id.should be_nil
      @account.remove_feature(:agent_assignability)
    end

    it "should ignore ML prediction when ml predicted group id alone and user assigned agent doen't belongs to group" do
      @account.features.ml_tfs.create
      @test_ticket = create_ticket({:status => 2}, @group)
      @test_ticket.responder_id = @test_ticket.requester_id
      @test_ticket.group_id = nil
      @test_ticket.show_ml_tfs = true
      predicted_fields = {"group_id" => "2"}
      @test_ticket.ml_tfs_attributes[:fields]= predicted_fields
      expect(@test_ticket.show_group_prediction?).to eq(false)
    end

    context "when the user does not have edit ticket properties privileges" do
      before do
        @account.reload
      end

      it "should not be able to execute the scenario automations for a ticket" do
        log_in(@no_edit_tkt_agent)
        @request.env['HTTP_REFERER'] = 'sessions/new'
        scenario_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        scenario = @account.scn_automations.find_by(name: "Mark as #{SpecConstants::FEATURE_REQUEST}")
        put :execute_scenario, params: { :scenario_id  => scenario.id, :id => scenario_ticket.display_id }
        @account.tickets.find(scenario_ticket.id).ticket_type.should_not be_eql(SpecConstants::FEATURE_REQUEST)

      end

      it "should not be able to pick up the tickets" do
        log_in(@no_edit_tkt_agent)
        pick_ticket1 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        pick_ticket2 = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        @request.env['HTTP_REFERER'] = 'sessions/new'
        put :pick_tickets, params: { :id => "multiple",
                             :ids => ["#{pick_ticket1.display_id}", "#{pick_ticket2.display_id}"]}
        picked_tickets = @account.tickets.where(responder_id: @no_edit_tkt_agent.id).map(&:id)
        picked_tickets.include?(pick_ticket1.id).should be false
        picked_tickets.include?(pick_ticket2.id).should be false

      end

      it "should not populate department(when department search is enabled) choices and tags value in filter option" do
         allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
         ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN}, @group)
         tag = ticket.tags.create(:name=> "Tag - #{Faker::Name.name}", :account_id =>@account.id)
         department = create_itil_department
         get :filter_options, params: { :filter_name => "new_and_my_open" }
         response.body.should_not  =~ /#{department.name}/
         response.body.should_not  =~ /#{tag.name}/
      end

    end

    describe "full paginate count" do
      ['all tickets', 'unresolved', 'new_and_my_open'].each do |filter_name|
        it "should return the paginated values for #{filter_name}" do
          Sidekiq::Testing.inline! do
            ticket = create_ticket({ requester_id: @agent.id,status: ::Ticket::TicketField::TicketStatus::OPEN}, @group)
          end
          allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(true)
          get 'index', params: { :filter_name => filter_name }
          get :full_paginate
          search_count = assigns["ticket_count"]
          get 'index', params: { :filter_name => filter_name }
          allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(false)
          get :full_paginate
          db_count = assigns["ticket_count"]
          search_count.should eql db_count
        end
      end

      it "should return the paginated values for 'Urgent and High priority Tickets'" do
        Sidekiq::Testing.inline! do
          ticket = create_ticket({ requester_id: @agent.id,status: ::Ticket::TicketField::TicketStatus::OPEN}, @group)
          ticket.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          ticket.save
        end
        filter_key = @account.ticket_filters.where(name: 'Urgent and High priority Tickets').first.id
        allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(true)
        get 'index', params: { :filter_key => filter_key }
        get :full_paginate
        search_count = assigns["ticket_count"]
        get 'index', params: { :filter_key => filter_key }
        allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(false)
        get :full_paginate
        db_count = assigns["ticket_count"]
        search_count.should eql db_count
      end

       it "should return the paginated values for a custom filter" do
        Sidekiq::Testing.inline! do
          ticket = create_ticket({ source: 3,status: ::Ticket::TicketField::TicketStatus::OPEN}, @group)
        end
        data_hash = "[{\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"six_months\"},
                                  {\"condition\": \"source\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"3\"}]"
        allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(true)
        get 'custom_search', params: { data_hash: data_hash, filter_name: "all_tickets", unsaved_view: true }, format: :js
        get :full_paginate
        search_count = assigns["ticket_count"]
        get 'custom_search', params: { data_hash: data_hash, filter_name: "all_tickets", unsaved_view: true }, format: :js
        allow_any_instance_of(Account).to receive(:ticket_count_from_db?).and_return(false)
        get :full_paginate
        db_count = assigns["ticket_count"]
        search_count.should eql db_count
      end
    end

    it "should do full paginate" do
      releases = []
      50.times do
        releases << create_ticket
      end
      get :full_paginate, params: { page: "1" }
      response.should be_successful
      response.should render_template "helpdesk/tickets/full_paginate"
      response.body.should =~ /span class='current'.*1.*span/
      (response.body.include? "href='\/helpdesk\/tickets\?page=2'").should be true
    end

    it "should do full paginate giving page no 2" do
      releases = []
      90.times do
        releases << create_ticket
      end
      get :full_paginate, params: { page: "2" }
      response.should be_successful
      response.should render_template "helpdesk/tickets/full_paginate"
      response.body.should =~ /span class='current'.*2.*span/
      (response.body.include? "href='\/helpdesk\/tickets\?page=3'").should be true
    end

    it "should return the unsaved filter options for a custom filter with cache true" do
      data_hash = "[{\"condition\": \"created_at\", \"operator\": \"is_greater_than\", \"ff_name\": \"default\", \"value\": \"six_months\"},
                                {\"condition\": \"source\", \"operator\": \"is_in\", \"ff_name\": \"default\", \"value\": \"3\"}]"
      get 'custom_search', params: { data_hash: data_hash, filter_name: "all_tickets", cache: "true" }, format: :js
      get :index, format: :html
      response.should render_template "helpdesk/tickets/index"
      get :filter_options, format: :html
      response.body.should =~ /class=\"unsaved tooltip ellipsis link-item\" id=\"active_filter\"/
    end

    it 'should return default new & open ticket filter option if filter name is nil in requested params' do
      allow(controller).to receive(:is_custom_filter_ticket?).and_return(false)
      get :filter_options, format: :html
      assert_response 200
      expect(response.body).to include('New & My Open Tickets')
    end

    {ui: :html, api: :json}.each do |type , format_|
      it "should edit ticket with duplicate tags through #{type}" do
          tag = Faker::Name.name
          test_ticket = create_ticket({ :status => ::Ticket::TicketField::TicketStatus::OPEN })
          @account.tags.where("Lower(name) = ?",tag).destroy_all
          put :update, params: { helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::PENDING },
                      helpdesk: { tags: "#{tag},#{tag.upcase}" },
                      id: test_ticket.display_id }, format: format_
          updated_ticket_tags = @account.tickets.find(test_ticket.id).tags
          updated_ticket_tags.count.should be_eql(1)    #since previous tags get overwritten and duplicates are removed, there will be only one tag present after update
          updated_ticket_tags.first.name.should be_eql(tag)

      end
    end

    context "Access Control Cases" do
      before_all do
        @view_ticket_role = create_role({ :name => "View_Tkt_role #{(Time.now.to_f*1000).to_i}",
          :privilege_list => ["manage_tickets"]})
        @edit_ticket_role = create_role({ :name => "View_Tkt_role #{(Time.now.to_f*1000).to_i}",
          :privilege_list => ["manage_tickets", "edit_ticket_properties"]})
      end

      before(:each) do
        @view_ticket_role.reload
        @edit_ticket_role.reload
        log_in(@agent)
        clear_json
      end

      it "should list only the group tickets and tickets assigned to him if agent has group scope " do
        group = create_group(@account)
        group_view_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, observer_of: [], member_of: [group.id], roles: ([{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }]) }]))

        tkt1 = create_ticket({ status: 2 },group)
        tkt2 = create_ticket({ status: 2 ,responder_id: group_view_agent.id})
        log_in(group_view_agent)
        get 'index', format: :json
        response_ids = JSON.parse(response.body).map{|tkt| tkt["id"]}
        expect(response_ids).to match_array([tkt1.id,tkt2.id])
      end

      it "should list only the assigned tickets when the agent has restricted scope" do
        restricted_view_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, roles: ([{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], role_type: 2 }]) }]))
        tkt = create_ticket({ status: 2 ,responder_id: restricted_view_agent.id})
        log_in(restricted_view_agent)
        get 'index', format: :json
        response_ids = JSON.parse(response.body).map{|tkt| tkt["id"]}
        expect(response_ids).to match_array([tkt.id])
      end

      it "should list only the one group tickets when the agent has specific group scope" do
        stub_access_control(true)
        group1 = create_group(@account)
        group2 = create_group(@account)
        spec_group_view_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, observer_of: [], member_of: [group1.id, group2.id], roles: ([{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group1.id, role_type: 2 }]) }]))
        tkt1 = create_ticket({ status: 2 },group1)
        tkt2 = create_ticket({ status: 2 },group2)
        log_in(spec_group_view_agent)
        get 'index', format: :json
        response_ids = JSON.parse(response.body).map{|tkt| tkt["id"]}
        expect(response_ids).to match_array([tkt1.id])
      end

      it "should  be able to view agents group tickets if the agent has view tickets in group scope" do
        group = @account.groups.first
        group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account,{user_roles_attributes: group_role_arr,group_id: group.id })
        tkt = create_ticket({ status: 2 },group)
        log_in(group_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /#{tkt.subject}/
      end

      it "should  be able to view agents tickets if the agent has view tickets in restricted scope" do
        restricted_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
        restricted_view_agent = add_agent(@account,{user_roles_attributes: restricted_role_arr})
        tkt = create_ticket({ status: 2, responder_id: restricted_view_agent.id})
        log_in(restricted_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /#{tkt.subject}/
      end

      it "should be able to view agent's privileged group tickets when the agent has specific group scope" do
        stub_access_control(true)
        group1 = create_group(@account)
        group2 = create_group(@account)
        spec_group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group1.id }]
        spec_group_view_agent = add_agent(@account,{user_roles_attributes: spec_group_role_arr, member_of: [group1.id,group2.id]})
        tkt = create_ticket({ status: 2 },group1)
        log_in(spec_group_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /#{tkt.subject}/
      end

      it "should not be able to view other groups tickets if the agent has view tickets in group scope" do
        group = create_group(@account)
        group1 = create_group(@account)
        group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account,{user_roles_attributes: group_role_arr,group_id: group.id })
        tkt = create_ticket({ status: 2 },group1)
        log_in(group_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /\/helpdesk\/tickets\">redirected/
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

      it "should not be able to view other tickets if the agent has view tickets in restricted scope" do
        restricted_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
        restricted_view_agent = add_agent(@account,{user_roles_attributes: restricted_role_arr})
        tkt = create_ticket({ status: 2})
        log_in(restricted_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /\/helpdesk\/tickets\">redirected/
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

      it "should not be able to view other group tickets when the agent has specific group scope" do
        stub_access_control(true)
        group1 = create_group(@account)
        group2 = create_group(@account)
        spec_group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group1.id }]
        spec_group_view_agent = add_agent(@account,{user_roles_attributes: spec_group_role_arr, member_of: [group1.id,group2.id]})
        tkt = create_ticket({ status: 2 },group2)
        log_in(spec_group_view_agent)
        get :show, params: { :id => tkt.display_id }
        response.body.should =~ /\/helpdesk\/tickets\">redirected/
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

      it "should be able to edit other group ticket's properties when agent has edit tickets in all groups scope" do
        group = @account.groups.first
        group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account,{user_roles_attributes: group_role_arr,group_id: group.id })
        tkt = create_ticket({ status: 2 },group)
        log_in(group_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        tkt.reload
        expect(tkt.status).to be_eql(::Ticket::TicketField::TicketStatus::PENDING)
        expect(flash[:notice]).to be_eql('The ticket has been updated.')
      end

       it "should be able to edit agent's  tickets if the agent has edit tickets in restricted scope" do
        restricted_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
        restricted_view_agent = add_agent(@account,{user_roles_attributes: restricted_role_arr})
        tkt = create_ticket({ status: 2,responder_id: restricted_view_agent.id})
        log_in(restricted_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        tkt.reload
        expect(tkt.status).to be_eql(::Ticket::TicketField::TicketStatus::PENDING)
        expect(flash[:notice]).to be_eql('The ticket has been updated.')
      end

       it "should be able to edit agent's privileged group tickets when the agent has edit tickets in specific group scope" do
        stub_access_control(true)
        group1 = create_group(@account)
        group2 = create_group(@account)
        spec_group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group1.id }]
        spec_group_view_agent = add_agent(@account,{user_roles_attributes: spec_group_role_arr, member_of: [group1.id,group2.id]})
        tkt = create_ticket({ status: 2 },group1)
        log_in(spec_group_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        tkt.reload
        expect(tkt.status).to be_eql(::Ticket::TicketField::TicketStatus::PENDING)
        expect(flash[:notice]).to be_eql('The ticket has been updated.')
      end
      it "should not be able to edit other group ticket's properties when agent has edit tickets in all groups scope" do
        group = @account.groups.first
        group1 = create_group(@account)
        group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account,{user_roles_attributes: group_role_arr,group_id: group.id })
        tkt = create_ticket({ status: 2 },group1)
        log_in(group_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

       it "should not be able to edit other tickets if the agent has edit tickets in restricted scope" do
        restricted_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["assigned_items"] }]
        restricted_view_agent = add_agent(@account,{user_roles_attributes: restricted_role_arr})
        tkt = create_ticket({ status: 2})
        log_in(restricted_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

       it "should not be able to edit other group tickets when the agent edit tickets has specific group scope" do
        stub_access_control(true)
        group1 = create_group(@account)
        group2 = create_group(@account)
        spec_group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["specified_groups"], group_id: group1.id }]
        spec_group_view_agent = add_agent(@account,{user_roles_attributes: spec_group_role_arr, member_of: [group1.id,group2.id]})
        tkt = create_ticket({ status: 2 },group2)
        log_in(spec_group_view_agent)
        put :update_ticket_properties, params: {:helpdesk_ticket => { :status => ::Ticket::TicketField::TicketStatus::PENDING },
                                       :id => tkt.display_id
                                      }
        expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
      end

      it "should mark a ticket as spam in mobile" do
      tkt = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
      put :spam, params: { id: tkt.display_id }, format: :nmobile
      tkt.reload
      expect(tkt.spam).to be(true)
      response_json = JSON.parse(response.body)
      expect(response_json["success"]).to be_eql true
      response_json["success_message"].should =~ /1 Ticket flagged as spam./
      end

      it "should not allow the user to mark the ticket as spam when he does not have access to - mobile" do
        stub_access_control(true)
        group = @account.groups.first
        group1 = create_group(@account)
        group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group.id })
        tkt = create_ticket({ status: 2 }, group1)
        log_in(group_view_agent)
        put :spam, params: { id: tkt.display_id }, format: :nmobile
        response_json = JSON.parse(response.body)
        expect(response_json["success"]).to be_eql false
        expect(response_json["unprivileged_tickets"]).to be_eql [tkt.display_id]
        response_json["success_message"].should =~ /could not be flagged as spam - Not authorized to perform this operation/
      end

      it "should delete the selected tickets in trash view forever" do
        tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        tkt2 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        delete_tkt_arr = []
        items = []
        delete_tkt_arr.push(tkt1.display_id.to_s, tkt2.display_id.to_s)
        items.push(tkt1, tkt2)
        delete :destroy, params: { id: "multiple", ids: delete_tkt_arr }
        Sidekiq::Testing.inline! do
          delete :delete_forever, params: { ids: delete_tkt_arr }
        end
        @account.tickets.find_by(id: tkt1.id).should be_nil
        @account.tickets.find_by(id: tkt2.id).should be_nil
      end

      it 'should not allow sql injection in delete_forever method' do
        tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        tkt2 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        delete :destroy, params: { id: "multiple", ids: [tkt1.display_id.to_s, tkt2.display_id.to_s] }
        delete :delete_forever, params: { ids: ["1 OR 1=1"] }
        expect(tkt1.reload).to be_present
        expect(tkt2.reload).to be_present
      end

      it "should unspam a ticket  - mobile" do
        tkt1 = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN }, @group)
        put :spam, params: { id: tkt1.display_id }
        tkt1.reload
        put :unspam, params: { id: tkt1.display_id }, format: :nmobile
        tkt1.reload
        response_json = JSON.parse(response.body)
        expect(response_json["success"]).to be_eql true
        response_json["success_message"].should =~ /1 Ticket was removed from the spam folder./
        @account.tickets.find(tkt1.id).spam.should be false
      end

      it "should not allow the user to mark the ticket as spam when he does not have access to - mobile" do
        stub_access_control(true)
        group = @account.groups.first
        group1 = create_group(@account)
        group_role_arr = [{ role_id: @edit_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
        group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group.id })
        tkt = create_ticket({ status: 2 }, group1)
        tkt.spam = true
        tkt.save(validate: false)
        log_in(group_view_agent)
        put :unspam, params: { id: tkt.display_id }, format: :nmobile
        response_json = JSON.parse(response.body)
        expect(response_json["success"]).to be_eql false
        expect(response_json["unprivileged_tickets"]).to be_eql [tkt.display_id]
        response_json["success_message"].should =~ /could not be removed from spam folder - Not authorized to perform this operation/
      end
    end

  context 'New Column Mapping Cases' do
    before do
      @account.reload
    end

    before_all do
      @account.ticket_fields.reload.all_custom_fields.destroy_all
      @account.clear_ticket_fields_from_cache
    end

    it 'Should write the field values in new column mapping also' do
      begin
        field_choices = ['Get Smart', 'Pursuit of Happiness', 'Armaggedon']
        cus_tkt_field = create_dropdown_field({field_alias: "custom_dropdown", choices: field_choices})
        cus_tkt_field.field_options = { 'level1_col_mapping' => 'ffs_148' }
        cus_tkt_field.save(validate: false)
        cus_tkt_field.reload
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        now = (Time.now.to_f * 1000).to_i
        post :create, params: { helpdesk_ticket: {
                                        email: Faker::Internet.email,
                                        requester_id: '',
                                        subject: "New Ticket #{now}",
                                        ticket_type: SpecConstants::QUESTION,
                                        source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:phone],
                                        status: ::Ticket::TicketField::TicketStatus::OPEN,
                                        priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                        group_id: '',
                                        responder_id: '',
                                        ticket_body_attributes: { 'description_html' => '<p>Testing</p>' },
                                        custom_field: { "#{cus_tkt_field.name}" => field_choices[0] }
                                      } }
        ticket = @account.tickets.find_by(subject: "New Ticket #{now}")
        expect(ticket.flexifield.send(cus_tkt_field.column_name)).to eq(field_choices[0])
      ensure
        ticket&.destroy
      end
    end
  end

  context "Secret Group Cases" do
    before_all do
      @view_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
                                        privilege_list: ["manage_tickets"]})
      @edit_ticket_role = create_role({ name: "View_Tkt_role #{(Time.now.to_f * 1000).to_i}",
                                        privilege_list: %w(manage_tickets edit_ticket_properties)})
    end
    before do
      @account.reload
      @account.add_feature(:secret_groups)
      @view_ticket_role.reload
      @edit_ticket_role.reload
      allow_any_instance_of(Account).to receive(:secret_groups_enabled?).and_return(true)
      admin = get_admin
      log_in(admin)
    end

    it "should not list secret group ticket to global access agent" do
      group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
      secret_group_ticket = create_ticket({ status: 2 }, group)
      get :index , format: :json
      response_ids = JSON.parse(response.body).map { |tkt| tkt["id"] }
      response_ids.should_not match_array([secret_group_ticket.id])
    end

    it "should list secret group ticket to agent part of secret group" do
      group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
      group_view_agent = add_test_esm_agent(@account, workspace_info: ([{ workspace_id: Workspace.current.display_id, observer_of: [], member_of: [group.id], roles: ([{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }]) }]))
      secret_group_ticket = create_ticket({ status: 2 }, group)
      log_in(group_view_agent)
      get :index , format: :json
      response_ids = JSON.parse(response.body).map { |tkt| tkt["id"] }
      expect(response_ids).to include(secret_group_ticket.id)
    end

    it "should not show secret group ticket to global access agent" do
      group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
      secret_group_ticket = create_ticket({ status: 2 }, group)
      get :show, params: { id: secret_group_ticket.display_id }
      response.body.should =~ %r{\/helpdesk\/tickets\">redirected}
      expect(flash[:notice]).to be_eql(I18n.t('flash.general.access_denied'))
    end

    it "should show secret group ticket to agent part of secret group" do
      group = create_group(@account, restricted: true, agent_list: [@agent.id], leader_list: [@agent.id])
      group_role_arr = [{ role_id: @view_ticket_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN["member_groups"] }]
      group_view_agent = add_agent(@account, {user_roles_attributes: group_role_arr, group_id: group.id })
      secret_group_ticket = create_ticket({ status: 2 }, group)
      log_in(group_view_agent)
      get :show , params: { id: secret_group_ticket.display_id }
      response.body.should =~ /#{secret_group_ticket.subject}/
    end
  end

  context 'Ticket type changes' do
    before do
      @account.reload
    end

    it "should cancel approval" do
      ticket = create_ticket(ticket_type: 'Service Request')
      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} })
      event = create_event({data: {}, flow: {}, wf_node: 2, additional_config: {type: 1}, label: 'Test create parent'}, workflow.id)
      ticket.update(wf_event_id: event.id)
      create_service_request_approval(approvable: ticket, member_id: @agent.id)
      expect(ticket).to receive(:bulk_cancel_requested_approvals)
      ticket.update(ticket_type: 'Incident')
      ticket.reload
    end
  end

  describe 'ESM ticket PM' do
    it "should go to the index page" do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current

      primary_ws = Workspace.primary_workspace

      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields_from_cache)
      ws_pm = PriorityMatrix.first
			ws_pm.workspace_id = primary_ws.display_id
			ws_pm.save
      ticket = create_ticket(ticket_type: 'Service Request', workspace_id: primary_ws.display_id)
      ticket.priority.should eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
    ensure

      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end
  end

  context 'when ticket type is updated' do
    before_all do
      @test_problem = create_problem({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
    end

    it 'should detach all problems associated' do
      begin
        test_ticket = create_ticket
        map_itil_records(test_ticket, @test_problem.id, :problem, :link)
        log_in(@agent)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED , ticket_type: TicketConstants::SERVICE_REQUEST},
                                                id: test_ticket.display_id}
        test_ticket.reload.problems_attribute_for_getter.should be_nil
      ensure
        test_ticket.destroy
      end
    end

    it 'should detach all problems associated when multi-association is enabled' do
      begin
        test_ticket = create_ticket({subject: 'Test ticket', status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id})
        map_itil_records(test_ticket, @test_problem.id, :problem, :link)
        log_in(@agent)
        put :update_ticket_properties, params: {helpdesk_ticket: { status: ::Ticket::TicketField::TicketStatus::CLOSED , ticket_type: TicketConstants::SERVICE_REQUEST},
                                                id: test_ticket.display_id}
        test_ticket.reload.problems_attribute_for_getter.should be_nil
      ensure
        test_ticket.destroy
      end
    end
  end

  describe '#day_pass_revamp' do
    context 'when day pass revamp is enabled' do
      it 'should redirect to agents portal if day pass is consumed' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:accessible_in_helpdesk?).and_return(true)
        @user = create_dummy_customer
        log_in(@user)
        ticket = create_ticket
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response).not_to redirect_to(support_ticket_url(ticket.display_id))
      end
      it 'should show support portal if day pass is not consumed and user has access to support portal ticket' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:accessible_in_helpdesk?).and_return(true)
        @user = create_dummy_customer
        log_in(@user)
        ticket = create_ticket
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response).to redirect_to(support_ticket_url(ticket.display_id))
      end
      it 'should show support portal if day pass is not consumed and user has access to support portal ticket' do
        allow_any_instance_of(User).to receive(:agent?).and_return(true)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(User).to receive(:has_customer_ticket_permission?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:accessible_in_helpdesk?).and_return(true)
        @user = create_dummy_customer
        log_in(@user)
        ticket = create_ticket
        get :show, params: { id: ticket.display_id }, format: :html
        expect(response).not_to redirect_to(support_ticket_url(ticket.display_id))
      end
    end
  end

  # commenting out as part of bd_logs_for_no_coverage
  # describe '#move_workspace' do
  #   it 'should return status as false if item is not found' do
  #     ticket = create_ticket
  #     controller.instance_variable_set('@item', nil)
  #     allow(controller).to receive(:load_ticket).and_return(true)
  #     allow(controller).to receive(:load_or_show_error).and_return(true)
  #     put :move_workspace, params: construct_params({ id: ticket.display_id }, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
  #     assert_response 200
  #     expect(JSON.parse(response.body)).to eq({ 'errors' => ticket.display_id.to_s, 'status' => false })
  #   end

  #   it 'should move the ticket to other worksapce' do
  #     ticket = create_ticket
  #     allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(true)
  #     hr_ws = Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active])
  #     add_agent_to_workspace(@agent, {privilege_list: %w[edit_ticket_properties ticket_field_suggester manage_tickets], workspace_display_id: hr_ws.display_id})
  #     @account.clear_workspaces_from_cache
  #     ticket.update(workspace_id: hr_ws.display_id)
  #     put :move_workspace, params: construct_params({ id: ticket.display_id }, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
  #     assert_response 200
  #     expect(JSON.parse(response.body)).to eq({ 'status' => true })
  #   end

  #   it 'should return status as false if update failed' do
  #     ticket = create_ticket
  #     allow_any_instance_of(Helpdesk::Ticket).to receive(:update).and_return(false)
  #     put :move_workspace, params: construct_params({ id: ticket.display_id }, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })[:params]
  #     assert_response 200
  #     expect(JSON.parse(response.body)).to eq({ 'errors' => ticket.display_id, 'status' => false })
  #   end
  # end

  describe '#load_items_for_closure' do
    it 'should not load item if ids is not in params' do
      controller_obj = Helpdesk::TicketsController.new
      expect(controller_obj).to receive(:params).and_return({})
      expect(controller_obj.instance_variable_get('@items')).to be_nil
      controller_obj.send(:load_items_for_closure)
      expect(controller_obj.instance_variable_get('@items')).to be_nil
    end
  end

  describe '#show_ml_tfs?' do
    it 'should return false if no current_user' do
      controller_obj = Helpdesk::TicketsController.new
      allow(controller_obj).to receive(:current_user).and_return(nil)
      expect(controller_obj).to receive(:params).and_return({})
      expect(controller_obj.send(:show_ml_tfs?)).to be_falsey
    end
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end

  def wrap_cname(params)
    { helpdesk_ticket: params }
  end

end
