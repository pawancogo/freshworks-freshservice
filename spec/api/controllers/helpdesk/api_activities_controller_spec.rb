# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('spec/support/helpdesk/api_activities_helper.rb'))
require(Rails.root.join('components/ticket/spec/helpers/ticket/requested_items_test_helper.rb'))
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))
module Helpdesk
  RSpec.describe ApiActivitiesController, type: :controller, v2_controller: true do
    include ApiActivitiesHelper
    include TicketHelper
    include Itil::ProblemHelper
    include Itil::ChangeHelper
    include Cmdb::CmdbTestHelper
    include Cmdb::ProductHelper
    include JsonPattern
    include ControllerTestHelper
    include Itil::ItilModuleHelper
    include ::Ticket::RequestedItemsTestHelper
    include MultiLingual::TranslationsHelper
    include GroupHelper
    include ClientHelper
    include ::Ticket::TicketsTestHelper
    DEFAULT_PAGE_LIMIT = 30
    PER_PAGE = 20

    before do
      setup
      @agent.make_current
    end

    before_all do
      @agent.make_current
      generate_tickets((DEFAULT_PAGE_LIMIT * 2))
    end

    def expected_activity_match(action_type, action_content, user = User.current)
      expected = get_activity_pattern(last_activity, user, action_type, action_content)
      get(:index, controller_params(version: "private"))
      assert_response(200)
      assert_equal(expected, JSON.parse(@response.body)["activities"][0])
    end
    it "activities with no params" do
      get(:index, controller_params(version: "private"))
      assert_response(200)
      expect(JSON.parse(@response.body)["activities"].count).to(eq(DEFAULT_PAGE_LIMIT))
    end
    it "activities with before id" do
      create_ticket(requester_id: User.current.id)
      expected = get_activity_pattern(last_activity, User.current, "new_ticket", {})
      create_problem
      get(:index, controller_params(version: "private", before_id: last_activity.id))
      assert_response(200)
      expect(JSON.parse(@response.body)["activities"][0]).to(eq(expected))
    end
    it "activities with no ticket permission" do
      primary_workspace = Workspace.primary_workspace
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_solutions manage_solutions view_forums])
      ws_info = {
        workspace_info: [
          { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      create_ticket(requester_id: agent.id)
      expected = get_activity_pattern(last_activity, User.current, 'logged_user_ticket', {'responder' => {'data' => User.last.name, 'id' => User.last.id}})
      get(:index, controller_params(version: "private"))
      assert_response(200)
      expect(JSON.parse(@response.body)['activities'][0]).to eq(expected)
    end
    it "activities with since id" do
      create_ticket(requester_id: User.current.id)
      since_id = last_activity.id
      activities = []
      3.times do
        create_problem(requester_id: User.current.id)
        (activities << @account.activities.last)
      end
      expected = get_activity_pattern(activities[0], User.current, "new_problem", {})
      get(:index, controller_params(version: "private", since_id: since_id))
      assert_response(200)
      expect(JSON.parse(@response.body)["activities"][2]).to(eq(expected))
    end
    it "activities with since id and before id" do
      get(:index, controller_params(version: "private", since_id: 10, before_id: 10))
      match_json([bad_request_error_pattern(:since_id_or_before_id, nil, append_msg: I18n.t("validation.invalid_since_before_id"), code: :invalid_value)])
      assert_response(400)
    end
    it "activities with invalid params" do
      get(:index, construct_params(version: "private", invalid: "invalid_params"))
      assert_response(400)
    end
    it "activities ticket property update" do
      ticket = create_ticket(requester_id: User.current.id)
      ticket.update(priority: 2)
      expected_activity_match("property_update", "priority_name" => "Medium")
    end
    it "activities announcement new topic" do
      create_announcement
      expected_activity_match("new_topic", last_activity.activity_data.deep_stringify_keys)
    end
    it "activities group update" do
      ticket = create_ticket(requester_id: User.current.id)
      group = @account.groups.sample
      ticket.update(group_id: group.id)
      expected_activity_match("property_update", "group_name" => group.name)
    end
    it "activities department update" do
      ticket = create_ticket(requester_id: User.current.id)
      department = @account.departments.sample
      ticket.update(department_id_value: department.id)
      expected_activity_match("property_update", "department_name" => department.name, "msp_enabled" => Account.current.features_included?(:msp_plugin))
    end
    it "activities responder update" do
      ticket = create_ticket(requester_id: User.current.id)
      ticket.update(responder_id: @agent.id)
      expected_activity_match("property_update", "responder" => ({ "id" => @agent.id, "data" => @agent.name, "reassigned" => false }))
    end
    it "activities logged user" do
      ticket = create_ticket
      expected_activity_match("logged_user_ticket", "responder" => ({ "id" => ticket.requester_id, "data" => ticket.requester.name }))
    end
    it "activities timesheet new" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      timesheet = FactoryBot.build(:time_sheet, user_id: @agent.id, workable_id: ticket.id, account_id: @account.id, billable: 1, note: "test")
      timesheet.save
      expected_activity_match("tickets_timesheet", "timesheet" => ({ "new_sheet" => true }))
    end
    it "activities itil comment content" do
      ticket = create_ticket(requester_id: User.current.id)
      problem = create_problem
      itil_ticket = ticket.build_itil_ticket(requested_for: ticket.requester_id)
      itil_ticket.update(problem_id: problem.id)
      expected_activity_match("incident_link_problem", "parent_id" => ticket.display_id, "comment_id" => problem.display_id, "parent_type" => "ticket", "comment_type" => "Problem")
    end
    it "activities ticket due by" do
      ticket = create_ticket(requester_id: User.current.id)
      due_time = (Time.zone.now + 2.days)
      @account.activities.create(description: "activities.tickets.due_date_updated.long", short_descr: "activities.tickets.due_date_updated.short", user: (@agent), notable: ticket, activity_data: ({ "eval_args" => ({ "due_date_updated" => (["formatted_dueby_for_activity", due_time.to_i]) }) }))
      expected_activity_match("property_update", "due_by" => formatted_dueby_for_activity(due_time.to_i))
    end
    it "activities ticket planned start date" do
      ticket = create_ticket(requester_id: User.current.id)
      planned_start_date = (Time.now.utc - 2.days)
      @account.activities.create(description: "activities.tickets.planned_start_date_change.long", short_descr: "activities.tickets.planned_start_date_change.short", user: (@agent), notable: ticket, activity_data: ({ "eval_args" => ({ "planned_start_date" => (["format_date_for_activity", planned_start_date.to_i]) }) }))
      expected_activity_match('property_update', {'planned_start_date' => formated_date(Time.at(planned_start_date.to_i).utc, include_year: true)})
    end
    it "activities ticket planned end date" do
      ticket = create_ticket(requester_id: User.current.id)
      planned_end_date = (Time.now.utc + 2.days)
      @account.activities.create(description: "activities.tickets.planned_end_date_change.long", short_descr: "activities.tickets.planned_end_date_change.short", user: (@agent), notable: ticket, activity_data: ({ "eval_args" => ({ "planned_end_date" => (["format_date_for_activity", planned_end_date.to_i]) }) }))
      expected_activity_match('property_update', {'planned_end_date' => formated_date(Time.at(planned_end_date.to_i).utc, include_year: true)})
    end
    it "activities ticket planned effort" do
      ticket = create_ticket(requester_id: User.current.id)
      planned_effort = "1h 2m"
      @account.activities.create(description: "activities.tickets.planned_effort_change.long", short_descr: "activities.tickets.planned_effort_change.short", user: (@agent), notable: ticket, activity_data: ({ planned_effort: planned_effort }))
      expected_activity_match('property_update', {'planned_effort' => planned_effort})
    end
    it "activities timesheet timer started" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      timesheet = FactoryBot.build(:time_sheet, user_id: @agent.id, workable_id: ticket.id, account_id: @account.id, billable: 1, note: "test")
      timesheet.save
      @account.activities.create(description: "activities.tickets.timesheet.timer_started.long", short_descr: "activities.tickets.timesheet.timer_started.short", user: (@agent), notable: ticket, activity_data: ({ "eval_args" => ({ "timesheet_path" => (["timesheet_path", { "ticket_id" => ticket.id, "timesheet_id" => timesheet.id }]) }) }))
      expected_activity_match('tickets_timesheet', 'timesheet' => ({ 'new_sheet' => false, 'timer_running' => true }))
    end
    it "activities timesheet timer stopped" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      timesheet = FactoryBot.build(:time_sheet, user_id: @agent.id, workable_id: ticket.id, account_id: @account.id, billable: 1, note: "test")
      timesheet.save
      @account.activities.create(description: "activities.tickets.timesheet.timer_stopped.long", short_descr: "activities.tickets.timesheet.timer_stopped.short", user: (@agent), notable: ticket, activity_data: ({ "eval_args" => ({ "timesheet_path" => (["timesheet_path", { "ticket_id" => ticket.id, "timesheet_id" => timesheet.id }]) }) }))
      expected_activity_match('tickets_timesheet', 'timesheet' => ({ 'new_sheet' => false, 'timer_running' => false }))
    end
    it "activities ticket merge target" do
      ticket_one = create_ticket(requester_id: User.current.id)
      ticket_two = create_ticket(requester_id: User.current.id)
      @account.activities.create(description: "activities.tickets.ticket_merge.long", short_descr: "activities.tickets.ticket_merge.short", user: (@agent), notable: ticket_two, activity_data: ({ "eval_args" => ({ "merge_ticket_path" => (["merge_ticket_path", { "ticket_id" => ticket_one.display_id, "subject" => ticket_one.subject }]) }) }))
      expected_activity_match("ticket_merge_target", "target_ticket_id" => ticket_one.display_id, "title" => ticket_one.subject)
    end
    it "activities ticket split source" do
      ticket_one = create_ticket(requester_id: User.current.id)
      ticket_two = create_ticket(requester_id: User.current.id)
      @account.activities.create(description: "activities.tickets.ticket_split.long", short_descr: "activities.tickets.ticket_split.short", user: (@agent), notable: ticket_two, activity_data: ({ "eval_args" => ({ "split_ticket_path" => (["split_ticket_path", { "ticket_id" => ticket_one.display_id, "subject" => ticket_one.subject }]) }) }))
      expected_activity_match("ticket_split_source", "source_ticket_id" => ticket_one.display_id, "title" => ticket_one.subject)
    end
    it "activities ticket conv out email" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["email"], incoming: false, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket")
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(body: sample_body, body_html: sample_body)
      note.save_note
      expected_activity_match("note", "note" => ({ "id" => note.id, "source" => "email", "incoming" => false, "private" => nil, "to_emails" => nil }))
    end
    it "activities ticket conv out email private" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["forward_email"], incoming: false, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket", private: true)
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(body: sample_body, body_html: sample_body)
      note.save_note
      expected_activity_match("note", "note" => ({ "id" => note.id, "source" => "email", "incoming" => false, "private" => true, "to_emails" => @agent.email }))
    end
    it "activities ticket conv in email" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["email"], incoming: true, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket")
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(body: sample_body, body_html: sample_body)
      note.save_note
      expected_activity_match("note", "note" => ({ "id" => note.id, "source" => "email", "incoming" => true }))
    end
    it "activities ticket conv note" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"], incoming: false, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket")
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(body: sample_body, body_html: sample_body)
      note.save_note
      expected_activity_match("note", "note" => ({ "id" => note.id, "source" => nil, "incoming" => nil }))
    end
    it "activities ticket conv cssurvey" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["feedback"], incoming: true, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket")
      sample_body = Faker::Lorem.paragraph
      note.build_note_body(body: sample_body, body_html: sample_body)
      note.save_note
      expected_activity_match("note", "note" => ({ "id" => note.id, "source" => "feedback", "incoming" => true }))
    end
    it "activities change planned date change" do
      change = create_change
      start_time = DateTime.now
      @account.activities.create(description: "itil.activities.change.planned_start_date_change.long", short_descr: "itil.activities.change.planned_start_date_change.short", user: (@agent), notable: change, activity_data: ({ "eval_args" => ({ "start_date" => (["format_date_for_activity", start_time.to_i]) }) }))
      expected_activity_match("property_update", "start_date" => formated_date(Time.at(start_time.to_i).utc, include_year: true))
    end
    it "activities itil task assignment" do
      ticket = create_ticket(requester_id: User.current.id)
      Sidekiq::Testing.inline! do
        task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, skip_validation: true})
        update_task(task, {user_id: @agent.id, owner_id: @agent.id, skip_validation: true})
        expected_activity_match('task_assigned', 'responder' => ({ 'id' => @agent.id, 'data' => @agent.name, 'reassigned' => false }), 'parent_id' => ticket.display_id, 'comment_id' => task.id, 'parent_type' => 'Helpdesk::Ticket', 'comment_type' => 'task', 'task_name' => task.title, 'task_id' => ("TSK-#{task.display_id}"))
      end
    end
    it "activities itil task due date" do
      ticket = create_ticket(requester_id: User.current.id)
      Sidekiq::Testing.inline! do
        task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, user_id: @agent.id, owner_id: @agent.id, skip_validation: true})
        due_time = DateTime.now + 5.minutes
        update_task(task, {due_date: due_time.utc.iso8601, skip_validation: true})
        expected_activity_match('task_due_date_change', 'due_date' => formated_date(Time.zone.at(due_time.to_i), include_year: true), 'parent_id' => ticket.display_id, 'comment_id' => task.id, 'parent_type' => 'Helpdesk::Ticket', 'comment_type' => 'task', 'task_name' => task.title, 'task_id' => ("TSK-#{task.display_id}"))
      end
    end
    it "activities itil task planned start date" do
      ticket = create_ticket(requester_id: User.current.id)
      zone = Time.zone
      Sidekiq::Testing.inline! do
        task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, user_id: @agent.id, owner_id: @agent.id, skip_validation: true})
        Time.zone = 'UTC'
        planned_start_date = Time.zone.now
        update_task(task, {planned_start_date: planned_start_date.iso8601, skip_validation: true})
        Time.zone = zone
        expected_activity_match('task_planned_start_date_change', 'planned_start_date' => formated_date(Time.at(planned_start_date.to_i).utc, include_year: true), 'parent_id' => ticket.display_id, 'comment_id' => task.id, 'parent_type' => 'Helpdesk::Ticket', 'comment_type' => 'task', 'task_name' => task.title, 'task_id' => ("TSK-#{task.display_id}"))
      end
    end
    it "activities itil task status" do
      ticket = create_ticket(requester_id: User.current.id)
      Sidekiq::Testing.inline! do
        task = create_task({taskable_type: ticket.class.name, taskable_id: ticket.id, user_id: @agent.id, owner_id: @agent.id, skip_validation: true})
        update_task(task, {status: 2, skip_validation: true})
        expected_activity_match('task_status_change', 'status_name' => 'In Progress', 'parent_id' => ticket.display_id, 'comment_id' => task.id, 'parent_type' => 'Helpdesk::Ticket', 'comment_type' => 'task', 'task_name' => task.title, 'task_id' => ("TSK-#{task.display_id}"))
      end
    end
    it "activities contract delegatee" do
      contract = create_contract(current_data_attributes: ({ license_count: 5 }))
      @account.activities.create(description: "itil.activities.contract.active_delegatee.long", short_descr: "itil.activities.contract.active_delegatee.short", user: (@agent), notable: contract, activity_data: contract_delegatee_activity_data(@agent, contract))
      expected_activity_match("active_delegatee", "title" => ("#{contract.name} (##{contract.contract_id})"), "status" => "Active", "type" => "contract", "delegator_name" => @agent.name)
    end
    it "activities ci state" do
      ci = create_config_item
      @account.activities.create(description: "itil.activities.config_item.state_changed.long", short_descr: "itil.activities.config_item.state_changed.short", user: (@agent), notable: ci, activity_data: ci_state_activity_data(ci))
      expected_activity_match("state_changed", "path" => ("/cmdb/items/#{ci.display_id}"), "title" => ("'#{ci.name} (#Asset-#{ci.display_id})'"), "ci_path" => ({ "display_id" => ci.display_id, "id" => ci.id, "name" => ("'#{ci.name} (#Asset-#{ci.display_id})'") }), "asset_state" => "In Use")
    end
    it "activities ci path" do
      ci_one = create_config_item
      ci_two = create_config_item
      @account.activities.create(description: "itil.activities.config_item.ci_association.associated.long", short_descr: "itil.activities.config_item.ci_association.associated.short", user: (@agent), notable: ci_one, activity_data: ci_state_activity_data(ci_one, ci_two))
      expected_activity_match("ci_associated", "path" => ("/cmdb/items/#{ci_one.display_id}"), "title" => ("'#{ci_one.name} (#Asset-#{ci_one.display_id})'"), "ci_path" => ({ "display_id" => ci_two.display_id, "id" => ci_two.id, "name" => ("'#{ci_two.name} (#Asset-#{ci_two.display_id})'") }))
    end
    it "activities ci department" do
      department = @account.departments.sample
      ci = create_config_item(department_id: department.id)
      ci.update!(department: nil)
      expected_activity_match("department_assigned", "path" => ("/cmdb/items/#{ci.display_id}"), "title" => ("'#{ci.name} (#Asset-#{ci.display_id})'"), "department" => ({ "id" => department.id, "name" => department.name }))
    end
    it "activities ci group" do
      group = @account.groups.sample
      ci = create_config_item(group_id: group.id)
      ci.update(group: nil)
      expected_activity_match("group_assigned", "path" => ("/cmdb/items/#{ci.display_id}"), "title" => ("'#{ci.name} (#Asset-#{ci.display_id})'"), "group" => ({ "id" => group.id, "name" => group.name }))
    end
    it "activities ci responder" do
      ci = create_config_item(user_id: @agent.id)
      ci.update(user_id: nil)
      expected_activity_match("user_assigned", "path" => ("/cmdb/items/#{ci.display_id}"), "title" => ("'#{ci.name} (#Asset-#{ci.display_id})'"), "responder" => ({ "id" => @agent.id, "data" => @agent.name, "reassigned" => false }))
    end
    it "activities config item" do
      ci = create_config_item
      expected_activity_match("new_item", "path" => ("/cmdb/items/#{ci.display_id}"), "title" => ("'#{ci.name} (#Asset-#{ci.display_id})'"))
    end
    it "activities private note forward" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["forward_email"], incoming: false, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket", private: true)
      note.save
      @account.activities.create(description: "activities.tickets.conversation.out_email.private_note_fwd.long", short_descr: "activities.tickets.conversation.out_email.private_note_fwd.short", user: (@agent), notable: ticket, activity_data: ({ eval_args: ({ note_fwd_path: (["note_fwd_path", { ticket_id: ticket.display_id, comment_id: note.id }]) }), to_emails: (["privatenotefwd@yopmail.com"]) }))
      get(:index, controller_params(version: "private"))
      assert_response(200)
      expected = [{ "type" => "note", "content" => ({ "note" => ({ "id" => note.id, "source" => "forward", "incoming" => false, "private" => true, "to_emails" => (["privatenotefwd@yopmail.com"]) }) }) }]
      expect(JSON.parse(@response.body)["activities"][0]["actions"]).to(eq(expected))
    end
    it "activities private note reply" do
      ticket = create_ticket(requester_id: User.current.id, responder_id: @agent.id)
      note = FactoryBot.build(:helpdesk_note, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"], incoming: false, notable_id: ticket.id, user_id: @agent.id, account_id: @account.id, notable_type: "Helpdesk::Ticket", private: true)
      note.save
      @account.activities.create(description: "activities.tickets.conversation.out_email.private_note_reply.long", short_descr: "activities.tickets.conversation.out_email.private_note_reply.short", user: (@agent), notable: ticket, activity_data: ({ eval_args: ({ note_reply_path: (["note_reply_path", { ticket_id: ticket.display_id, comment_id: note.id }]) }), to_emails: (["privatenotereply@yopmail.com"]) }))
      get(:index, controller_params(version: "private"))
      assert_response(200)
      expected = [{ "type" => "note", "content" => ({ "note" => ({ "id" => note.id, "source" => "reply", "incoming" => false, "private" => true, "to_emails" => (["privatenotereply@yopmail.com"]) }) }) }]
      expect(JSON.parse(@response.body)["activities"][0]["actions"]).to(eq(expected))
    end

    context 'MultiLingual' do
      describe '#requested_item_activities' do
        before(:each) do
          remove_wrap_params
          @user = User.first.make_current
          @user.language = 'fr'
          @user.save
          workspace = Workspace.primary_workspace
          @item = @account.catalog_items.last
          ticket_id = create_service_request({item_id: @item.id})
          @ticket = get_ticket(ticket_id)
          language_entity = create_language_mapping( { workspace_id: workspace.display_id,
            lang_code: 'fr',
            module_type: 'service_catalog',
            updated_by: @user.id
          })
          setup_catalog_translations(language_entity, @item, workspace)
        end

        it 'should translate item name in requested_item_activity if multi_lingual enabled' do
          item_name = @item.translations.first.translated_values['name']
          @account.activities.create(description: 'catalog.activities.requested_item.initial.long', short_descr: 'catalog.activities.requested_item.initial.short', user: (@user), notable: @ticket, activity_data: ({item_name: item_name, item_id: @item.display_id}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).to(eq(@item.translated_name))
        end

        it 'should translate item name in stage updated requested_item_activity if multi_lingual enabled' do
          item_name = @item.translations.first.translated_values['name']
          @account.activities.create(description: 'catalog.activities.requested_item.stage.long', short_descr: 'catalog.activities.requested_item.stage.short', user: (@user), notable: @ticket, activity_data: ({stage: 'Cancelled', item_name: item_name, item_id: @item.display_id}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).to(eq(@item.translated_name))
        end

        it 'should not translate item name in requested_item_activity if multi_lingual enabled but item_id is not present in activity hash' do
          @account.activities.create(description: 'catalog.activities.requested_item.initial.long', short_descr: 'catalog.activities.requested_item.initial.short', user: (@user), notable: @ticket, activity_data: ({item_name: @item.name}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).not_to(eq(@item.translated_name))
        end

        it 'should not translate item name in requested_item_activity if multi_lingual enabled but item_name in activity hash is different than in translations' do
          item_name = 'Different'
          @account.activities.create(description: 'catalog.activities.requested_item.initial.long', short_descr: 'catalog.activities.requested_item.initial.short', user: (@user), notable: @ticket, activity_data: ({item_name: item_name, item_id: @item.display_id}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).not_to(eq(@item.translated_name))
        end

        it 'should not translate item name in requested_item_activity if multi_lingual enabled but translations are not present' do
          item = @account.catalog_items.first
          @account.activities.create(description: 'catalog.activities.requested_item.initial.long', short_descr: 'catalog.activities.requested_item.initial.short', user: (@user), notable: @ticket, activity_data: ({item_name: item.name, item_id: item.display_id}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).to(eq(item.name))
        end

        it "should not translate item name in requested_item_activity if multi_lingual enabled but locale is same as account's language" do
          item_name = @item.translations.first.translated_values['name']
          @account.activities.create(description: 'catalog.activities.requested_item.initial.long', short_descr: 'catalog.activities.requested_item.initial.short', user: (@user), notable: @ticket, activity_data: ({item_name: item_name, item_id: @item.display_id}))
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).not_to(eq(@item.translated_name))
        end

        it 'should not translate item name in stage updated requested_item_activity if multi_lingual enabled but item_id not passed' do
          @account.activities.create(description: 'catalog.activities.requested_item.stage.long', short_descr: 'catalog.activities.requested_item.stage.short', user: (@user), notable: @ticket, activity_data: ({stage: 'Cancelled', item_name: @item.name}))
          allow(I18n).to receive(:locale).and_return(@user.language)
          get :index, params: { version: 'private', format: :json }
          assert_response(200)
          expect(JSON.parse(@response.body)['activities'][0]['actions'][0]['content']['item_name']).to(eq(@item.name))
        end
      end
    end
    describe 'Dashboard Activity History Access Control - /api/v2/helpdesk/activities' do
      before(:each) do
        agent.make_current

        # Stub the validation to prevent parameter validation errors
        allow(controller).to receive(:validate_filter_params).and_return(true)
      end

      let(:account) { @account }
      let(:agent) { @agent }
      let(:global_workspace) { account.global_workspace_from_cache }
      let(:client1) { create_client }
      let(:client2) { create_client }
      let(:agent_group1) { create_group(account) }
      let(:group_agent) { add_agent(account) }
      let(:requester) { add_new_user(account) }

      # Helper methods for creating test data
      def create_ticket_in_workspace(client, responder = nil, group = nil)
        ticket = create_ticket({
          workspace_id: client.display_id,
          responder_id: responder&.id,
          group_id: group&.id,
          requester_id: requester.id
        })
        ticket
      end

      def create_activity_for_ticket(ticket, user = agent)
        Helpdesk::Activity.create!(
          account_id: account.id,
          user_id: user.id,
          notable: ticket,
          description: Faker::Lorem.sentence,
          activity_data: { test: Faker::Lorem.sentence }
        )
      end

      def get_dashboard_activities(user)
        user.make_current
        login_as(user)

        get :index, params: { version: 'v2' }, format: :json
        response
      end

      def activity_ids_from_response
        parsed_response['activities']&.map { |a| a['id'] } || []
      end

      context 'Agent with restricted workspace access', account_mode: :msp do
        let(:restricted_role) { create_role(privilege_list: %w[manage_tickets]) }
        let(:user_role_attributes) do
          [
            { role_id: restricted_role.id, workspace_id: client1.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
          ]
        end
        let(:restricted_agent) { add_test_agent(@account, { role: restricted_role.id, user_roles_attributes: user_role_attributes }) }

        let!(:accessible_ticket) { create_ticket_in_workspace(client1, restricted_agent) }
        let!(:inaccessible_ticket) { create_ticket_in_workspace(client2, agent) }
        let!(:accessible_activity) { create_activity_for_ticket(accessible_ticket, restricted_agent) }
        let!(:inaccessible_activity) { create_activity_for_ticket(inaccessible_ticket, agent) }

        before(:each) do
          account.enable_msp_client_acl!
        end

        after(:each) do
          account.clear_msp_client_acl!
        end

        it 'shows only activities from accessible workspaces' do
          response = get_dashboard_activities(restricted_agent)
          expect(response).to have_http_status(:ok)
          activity_ids = activity_ids_from_response
          expect(activity_ids).to include(accessible_activity.id)
        end

        it 'does not show activities from tickets in inaccessible workspaces' do
          response = get_dashboard_activities(restricted_agent)
          expect(response).to have_http_status(:ok)
          activity_ids = activity_ids_from_response
          expect(activity_ids).not_to include(inaccessible_activity.id)
        end
      end

      context 'Agent with assigned tickets only access', account_mode: :msp do
        let(:restricted_role) { create_role(privilege_list: %w[manage_tickets]) }
        let(:user_role_attributes) do
          [
            { role_id: restricted_role.id, workspace_id: client1.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }
          ]
        end
        let(:restricted_agent) { add_test_agent(@account, { role: restricted_role.id, user_roles_attributes: user_role_attributes }) }
        let!(:assigned_ticket) { create_ticket_in_workspace(client1, restricted_agent) }
        let!(:unassigned_ticket) { create_ticket_in_workspace(client1) }
        let!(:assigned_activity) { create_activity_for_ticket(assigned_ticket, restricted_agent) }
        let!(:unassigned_activity) { create_activity_for_ticket(unassigned_ticket, agent) }
        let!(:other_assigned_ticket) { create_ticket_in_workspace(client1, agent) }
        let!(:other_assigned_activity) { create_activity_for_ticket(other_assigned_ticket, agent) }

        it 'shows only activities from assigned tickets' do
          response = get_dashboard_activities(restricted_agent)

          expect(response).to have_http_status(:ok)
          activity_ids = activity_ids_from_response
          expect(activity_ids).to include(assigned_activity.id)
        end

        it 'does not show activities from tickets assigned to other agents' do
          response = get_dashboard_activities(restricted_agent)
          expect(response).to have_http_status(:ok)
          activity_ids = activity_ids_from_response
          expect(activity_ids).not_to include(other_assigned_activity.id)
        end
      end

      context 'Admin agent with full access', account_mode: :msp do
        let(:admin_role) { create_role(privilege_list: %w[manage_tickets manage_agents]) }
        let(:user_role_attributes) do
          [
            { role_id: admin_role.id, workspace_id: client1.display_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
          ]
        end
        let(:admin_agent) { add_test_agent(@account, { role: admin_role.id, user_roles_attributes: user_role_attributes }) }

        let!(:assigned_ticket) { create_ticket_in_workspace(client1, admin_agent) }
        let!(:group_ticket) { create_ticket_in_workspace(client1, nil, agent_group1) }
        let!(:unassigned_ticket) { create_ticket_in_workspace(client1) }
        let!(:assigned_activity) { create_activity_for_ticket(assigned_ticket, admin_agent) }
        let!(:group_activity) { create_activity_for_ticket(group_ticket, group_agent) }
        let!(:unassigned_activity) { create_activity_for_ticket(unassigned_ticket, agent) }

        it 'shows activities from all accessible tickets regardless of assignment' do
          response = get_dashboard_activities(admin_agent)
          expect(response).to have_http_status(:ok)
          activity_ids = activity_ids_from_response
          expect(activity_ids).to include(assigned_activity.id)
          expect(activity_ids).to include(group_activity.id)
          expect(activity_ids).to include(unassigned_activity.id)
        end
      end
    end
  end
end
