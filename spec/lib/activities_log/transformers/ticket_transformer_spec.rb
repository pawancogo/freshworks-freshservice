# frozen_string_literal: true

require 'spec_helper'
require './components/status_page/spec/helpers/status_page/configs_helper.rb'
require './spec/lib/activities_log/transformers/transformers_shared_examples.rb'
require './spec/lib/activities_log/transformers/ticket_activities_helper.rb'
require './spec/lib/activities_log/transformers/ocs_activities_helper.rb'
require './spec/lib/activities_log/transformers/communications_activities_helper.rb'
require './spec/lib/activities_log/transformers/post_incident_report_activities_helper.rb'
require './spec/lib/activities_log/transformers/status_page_activities_helper.rb'
require './spec/lib/activities_log/transformers/approval_activities_helper.rb'

describe ActivitiesLog::Transformers::TicketTransformer, type: :unit do
  include ActivitiesLog::Transformers::TicketActivitiesHelper
  include ActivitiesLog::Transformers::OcsActivitiesHelper
  include ActivitiesLog::Transformers::CommunicationsActivitiesHelper
  include ActivitiesLog::Transformers::PostIncidentReportActivitiesHelper
  include ActivitiesLog::Transformers::StatusPageActivitiesHelper
  include StatusPage::ConfigsHelper
  include GroupHelper
  include AutomationsHelper
  include TicketHelper
  include WorkspaceHelper
  include Catalog::ItemHelper
  include Itil::RequesterGroupHelper
  include TaskHelper
  include ActivitiesLog::Transformers::ApprovalActivitiesHelper
  setup :activate_authlogic

  let(:ocs_group) do
    create_group(@account, { ocs_schedule_id: 1, name: Faker::Lorem.word})
  end

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    # puts "Running test: #{RSpec.current_example.full_description}" # enable this to track which test is running and invoking a given code.
  end

  context 'when an service request is raised' do
    it 'should show SR in content when child ticket is a service request' do
      ticket_display_id = create_ticket(ticket_type: 'Service Request').display_id
      operation = 'create'
      content = {actor: {id: 230, name: "jony", type: 0}, timestamp: 1678785891965, object: {type: "ticket", id: 151}, account_id: "1", content: {actor_name: "jony", changes: {attached_association: [{id: ticket_display_id, name: "Request for jony : Development Laptop", type: "Major_Ticket"}], major_ticket_properties: {id: ticket_display_id, name: "Request for jony : Development Laptop"}}, system_changes: []}, action: "ticket_update"}.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket(operation, content)
      expect(result[:content]).to eq("created ticket,  added this ticket as child from parent ticket <a target='_blank' href='/helpdesk/tickets/#{ticket_display_id}'>Request for jony : Development Laptop(#SR-#{ticket_display_id})</a>")
    end

    it 'should show INC in content when child ticket is an incident' do
      ticket_display_id = create_ticket.display_id
      operation = 'create'
      content = {actor: {id: 230, name: "jony", type: 0}, timestamp: 1678785891965, object: {type: "ticket", id: 151}, account_id: "1", content: {actor_name: "jony", changes: {attached_association: [{id: ticket_display_id, name: "Request for jony : Development Laptop", type: "Major_Ticket"}], major_ticket_properties: {id: ticket_display_id, name: "Request for jony : Development Laptop"}}, system_changes: []}, action: "incident_update"}.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket(operation, content)
      expect(result[:content]).to eq("created ticket,  added this ticket as child from parent ticket <a target='_blank' href='/helpdesk/tickets/#{ticket_display_id}'>Request for jony : Development Laptop(#INC-#{ticket_display_id})</a>")
    end
  end

  context 'ticket activities'  do
    it "should transform ticket create with properties and move to workspace" do
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@account)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_ticket_activity_response(ticket_create_changes, 'create')
      transformed?(response, "created ticket,  set workspace as <b>IT</b>, set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>" )
    end

    it "should transform ticket update with properties and move to workspace" do

      response = construct_ticket_activity_response(ticket_create_changes, 'create')
      transformed?(response, "created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>")
    end

    it "should transform ticket create with properties and move to workspace" do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@account)
      response = construct_ticket_activity_response(ticket_create_changes, 'update')
      transformed?(response, " Moved ticket to <b>IT</b> workspace, set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>"  )
    end

    it 'should transform ticket update with sla_paused content and sub_content if status changes to pending' do
      due_by_today = Time.zone.now
      due_by_tomo = Time.zone.now + 1.day
      ticket_status_changes = { due_by: [due_by_today, due_by_tomo], sla_paused: %w[none true], status_name: %w[Open Pending], status: [2, 3] }
      response = construct_ticket_activity_response(ticket_status_changes, 'update')
      transformed?(response, ' set Status as <b>Pending</b>(SLA is paused)', ['System set due by time as ' + ActivitiesLog::Transformers::ActivityTransformer.new().bold_tag(ActivitiesLog::Transformers::ActivityTransformer.new().account_format_date_in_user_time_zone(due_by_tomo.to_s, {include_year: true})) + '. This is indicative and will be reset once the SLA timer resumes.'])
    end

    it 'should transform ticket skill tag changes in activities' do
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
      skill = Account.current.skills.create!(intent: 'issue', entities: 'macbook, window, laptop', name: 'issue, issue | password, macbook, window, laptop')
      ticket_status_changes = { skill_name: ['*', skill.name] }
      response = construct_ticket_activity_response(ticket_status_changes, 'update')
      transformed?(response, 'identified <b>"issue, issue | password, macbook, window, laptop"</b> as the skill required to resolve this ticket' )
    end

    it 'should not transform when flag is disable ticket skill tag changes in activities' do
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(false)
      skill = Account.current.skills.create!(intent: 'issue', entities: 'macbook, window, laptop', name: 'issue, issue | password, macbook, window, laptop')
      ticket_status_changes = { skill_name: ['*', skill.name] }
      response = construct_ticket_activity_response(ticket_status_changes, 'update')
      expect(response[:content]).to be_nil
    end

    it 'should transform system_activity with sla_paused content if status changes to pending' do
      due_by_today = Time.zone.now
      due_by_tomo = Time.zone.now + 1.day
      ticket_status_changes = { due_by: [due_by_today, due_by_tomo], sla_paused: %w[none true] }
      system_changes = { status: { id: 2, name: 'Inprogress' } }
      response = construct_system_ticket_response(ticket_status_changes, 'update', system_changes)
      system_transformed?(response, nil, ['set Status as <b>Inprogress</b>(SLA is paused)', 'set due by time as ' + ActivitiesLog::Transformers::ActivityTransformer.new().bold_tag(ActivitiesLog::Transformers::ActivityTransformer.new().account_format_date_in_user_time_zone(due_by_tomo.to_s, {include_year: true})) + '. This is indicative and will be reset once the SLA timer resumes.', 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform ticket update with migration tool content when ticket is moved via migration tool' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      operation = 'update'
      content = {actor: {id: 230, name: "jony", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "ticket", id: 151}, account_id: "1", content: {actor_name: "jony", changes: {workspace_name: %w[IT HR]}, system_changes: []}, action: "ticket_update"}.with_indifferent_access
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket(operation, content)
      expect(result[:content]).to eq(' Moved ticket to <b>HR</b> workspace <b>via Workspace Organizer</b>')
    end

    it 'should add set_description' do
      content = { 'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 }, 'timestamp' => 1733224239515, 'object' => { 'type' => 'ticket', 'id' => 81 }, 'account_id' => '1731573512', 'content' => { 'changes' => { 'description' => ['*', 'modified field'] }, 'actor_name' => 'Ticket Workflow', 'system_changes' => { 'name' => 'test_description_ticket', 'changes' => { 'set_description' => [{}] }, 'id' => 6, 'properties' => { 'current_event_name' => 'Ticket is raised ' }, 'workspace_id' => 2 } }, 'action' => 'ticket_update' }.with_indifferent_access
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      response = test_instance.parse_system_activity(content)
      expect(response[:sub_contents]).not_to be_empty
    end

    it 'should not do anything when system changes are not present' do
      content = { 'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14
                  }, 'timestamp' => 1733224239515, 'object' => { 'type' => 'ticket', 'id' => 81
                  }, 'account_id' => '1731573512', 'content' => { 'changes' => { 'description' => ['*', 'modified field'
                          ]
                      }, 'actor_name' => 'Ticket Workflow'
                  }, 'action' => 'ticket_update'
              }.with_indifferent_access
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      response = test_instance.parse_system_activity(content)
      expect(response).to be_empty
    end

    context 'when system activity content is blank in transform' do
      it 'should skip activity in transform when system_changes key is missing' do
        response = {
          'links' => [],
          'data' => [{
            'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
            'timestamp' => 1733224239515,
            'object' => { 'type' => 'ticket', 'id' => 81 },
            'account_id' => '1731573512',
            'content' => {
              'changes' => { 'description' => ['*', 'modified field'] },
              'actor_name' => 'Ticket Workflow'
            },
            'action' => 'ticket_update'
          }]
        }

        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response).transform
        expect(transformed).to be_empty
      end

      it 'should skip activity in transform when system_changes is nil' do
        response = {
          'links' => [],
          'data' => [{
            'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
            'timestamp' => 1733224239515,
            'object' => { 'type' => 'ticket', 'id' => 81 },
            'account_id' => '1731573512',
            'content' => {
              'changes' => {},
              'actor_name' => 'Ticket Workflow',
              'system_changes' => nil
            },
            'action' => 'ticket_update'
          }]
        }

        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response).transform
        expect(transformed).to be_empty
      end

      it 'should skip workflow note_create activity with no system_changes in transform' do
        response = {
          'links' => [],
          'data' => [{
            'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
            'timestamp' => 1766486108929,
            'object' => { 'type' => 'ticket', 'id' => 164 },
            'account_id' => '713873',
            'content' => {
              'actor_name' => 'Ticket Workflow',
              'child_id' => 34010037547
            },
            'action' => 'note_create'
          }]
        }

        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response).transform
        expect(transformed).to be_empty
      end

      it 'should process valid activities while skipping ones with blank content' do
        response = {
          'links' => [],
          'data' => [
            {
              'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
              'timestamp' => 1733224239515,
              'object' => { 'type' => 'ticket', 'id' => 81 },
              'account_id' => '1731573512',
              'content' => {
                'actor_name' => 'Ticket Workflow'
              },
              'action' => 'ticket_update'
            },
            {
              'actor' => { 'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14 },
              'timestamp' => 1733224239516,
              'object' => { 'type' => 'ticket', 'id' => 81 },
              'account_id' => '1731573512',
              'content' => {
                'changes' => { 'description' => ['*', 'modified field'] },
                'actor_name' => 'Ticket Workflow',
                'system_changes' => {
                  'name' => 'test_workflow',
                  'changes' => { 'set_description' => [{}] },
                  'id' => 6,
                  'properties' => { 'current_event_name' => 'Ticket is raised ' },
                  'workspace_id' => 2
                }
              },
              'action' => 'ticket_update'
            }
          ]
        }

        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response).transform
        expect(transformed.length).to eq(1)
        expect(transformed.first[:sub_contents]).not_to be_empty
      end
    end
  end

  context 'task_update activities' do
    before_all do
      @operation = 'update'
      @test_instance = ActivitiesLog::Transformers::TicketTransformer.new
    end

    it 'should transform task update with migration tool content when task is moved via migration tool and with group is present at first' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {group_id: [ nil, 31 ], group_name: [ '*', 'Change Team' ], workspace_name: %w[IT HR], description: %w(test testdsccds)}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("Moved task  to <b>HR</b> workspace <b>via Workspace Organizer</b> with group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>")
    end

    it 'should add activity for send_email_to action' do
      activity = { actor: { id: 0, name: 'Task Workflow', type: 18 },
                   timestamp: 1_732_105_194_361,
                   object: { type: 'ticket', id: 5 },
                   account_id: '970000108',
                   content: { actor_name: 'Task Workflow',
                              system_changes: { name: 'send email to group',
                                                changes: { update_task: { send_email_to_group: [{ id: 133, name: 'Capacity Management Team' }],
                                                                          send_email_to_agent: [{ id: 57,
                                                                                                  name: 'heisenberg' }],
                                                                          properties: { title: 'Task 2',
                                                                                        display_id: 'TSK-3' } } },
                                                id: 148,
                                                properties: { current_event_name: 'Task is created ' },
                                                workspace_id: 2 } },
                   action: 'ticket_update' }
      result = @test_instance.parse_system_activity(activity)
      expect(result[:sub_contents].first).to eq("updated a task <a target='_blank' href='/a/tickets/5?current_tab=tasks'>Task 2 (#TSK-3)</a> with Sent email to group <a target='_blank' href='/groups/133'>Capacity Management Team</a> and Sent email to agent <a target='_blank' href='/users/57'>heisenberg</a>")
    end

    it 'should transform task title update with migration tool content when task is moved via migration tool' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = { actor: {id: 230, name: "ajmal", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: { actor_name: "ajmal", changes: { title: %w[test testing], group_id: [ nil, 31 ], group_name: [ '*', 'Change Team' ], workspace_name: %w[IT HR]}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("Moved task <a target='_blank' href='/a/tickets/151?current_tab=tasks'>test</a> to <b>HR</b> workspace <b>via Workspace Organizer</b> with  group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>")
    end

    it 'should transform task update with migration tool content when task is moved via migration tool and with group is present at last' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {workspace_name: %w[IT HR], group_id: [ nil, 31 ], description: %w(test testdsccds), group_name: [ '*', 'Change Team' ]}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("Moved task  to <b>HR</b> workspace <b>via Workspace Organizer</b> with  group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>")
    end

    it 'should transform task update with migration tool content when task is moved via migration tool and with group is not present' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {workspace_name: %w[IT HR], description: %w(test testdsccds)}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq('Moved task  to <b>HR</b> workspace <b>via Workspace Organizer</b> ')
    end

    it 'should not transform task update with migration tool content when task is moved via migration tool and activity changes are not present' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0, triggered_from: 1}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to be_nil
    end

    it 'should transform task workspace update without migration tool content when task is not moved via migration tool' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {workspace_name: %w[IT HR], description: %w(test testdsccds)}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("updated a task  with set workspace as <b>HR</b>")
    end

    it 'should transform task description update without migration tool content when task is not moved via migration tool' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {description: %w(test testdsccds)}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("updated a task  ")
    end

    it 'should transform task group update without migration tool content when task is not moved via migration tool' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      content = {actor: {id: 230, name: "ajmal", type: 0}, timestamp: 1678785891965, object: {type: "task", id: 151}, account_id: "1", content: {actor_name: "ajmal", changes: {group_id: [ nil, 31 ], description: %w(test testdsccds), group_name: [ '*', 'Change Team' ]}, system_changes: []}, action: "task_update"}.with_indifferent_access
      result = @test_instance.task(@operation, content)
      expect(result[:content]).to eq("updated a task  with group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>")
    end
  end

  context 'system_task activities' do
    before_all do
      @test_instance = ActivitiesLog::Transformers::TicketTransformer.new
    end

    it 'should transform system task creation when multi workspace mode' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      task = {
        status: 'open',
        assigned_to: { id: @agent.id, name: @agent.name },
        workspace_id: Workspace.current.display_id
      }
      result = @test_instance.system_task(task)
      task_actions = []
      status_text = Task::Status.translate_status_name(:ticket, task[:status])
      task_actions << I18n.t('activities_log.task.status', status: status_text)
      agent_link = @test_instance.generate_link({type: :user, id: task[:assigned_to][:id], name: task[:assigned_to][:name]})
      task_actions << I18n.t('activities_log.task.owner_name', agent: agent_link)
      task_actions << I18n.t('common_activities.workspace_name',  content: Workspace.current.name )
      expected_content = I18n.t('activities_log.task_content', content: task_actions.to_sentence)
      expect(result[:content]).to(eq(expected_content))
    end

    it 'should transform system task creation when not multi workspace mode' do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(false))
      task = {
        status: 'open',
        assigned_to: { id: @agent.id, name: @agent.name },
        workspace_id: Workspace.current.display_id
      }
      result = @test_instance.system_task(task)
      task_actions = []
      status_text = Task::Status.translate_status_name(:ticket, task[:status])
      task_actions << I18n.t('activities_log.task.status', status: status_text)
      agent_link = @test_instance.generate_link({type: :user, id: task[:assigned_to][:id], name: task[:assigned_to][:name]})
      task_actions << I18n.t('activities_log.task.owner_name', agent: agent_link)
      expected_content = I18n.t('activities_log.task_content', content: task_actions.to_sentence)
      expect(result[:content]).to(eq(expected_content))
    end
  end

  context 'timesheets' do
    it 'should transform timesheet create for ticket timestamp' do
      response = construct_timesheet_activity_response(timesheet_create_changes, 'create')
      transformed?(response, "created timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>11:12</b>  for <a target='_blank' href='/users/9'>Support</a>", ['set Billable as <b>true</b>', 'Modified <b>Note</b>'])
    end

    it 'should transform timesheet update for ticket timestamp' do
      response = construct_timesheet_activity_response(timesheet_update_changes, 'update')
      transformed?(response, "updated timesheet  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>13:13</b>  for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform timesheet with custom_fields update for ticket module timestamp' do
      response = construct_timesheet_activity_response(timesheet_custom_field_changes, 'update')
      transformed?(response, "updated timesheet  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>13:13</b>  for <a target='_blank' href='/users/9'>Support</a>", ['set customfield1 as <b>123</b> and set customfield2 as <b>456.78</b>', 'Modified <b>customfield3</b>'])
    end

    it 'should transform timesheet delete for ticket timestamp' do
      response = construct_timesheet_activity_response({}, 'delete')
      transformed?(response, "deleted timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform timesheet start timer timestamp' do
      response = construct_timesheet_activity_response(timesheet_start_timer, 'update')
      transformed?(response, "stopped timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform timesheet stop timer timestamp' do
      response = construct_timesheet_activity_response(timesheet_stop_timer, 'update')
      transformed?(response, "started timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform timesheet create for ticket timestamp no hours' do
      response = construct_timesheet_activity_response(timesheet_create_changes_no_hours, 'create')
      transformed?(response, "created timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform timesheet create for ticket timestamp no exec' do
      response = construct_timesheet_activity_response_datetime(timesheet_create_changes_no_exec, 'create')
      transformed?(response, "created timesheet  with time spent as <b>11:12</b> ", ['set Billable as <b>true</b>', 'Modified <b>Note</b>'])
    end

    it 'should transform timesheet update for ticket timestamp no exec' do
      response = construct_timesheet_activity_response_datetime(timesheet_update_changes_no_exec, 'update')
      transformed?(response, "updated timesheet  with time spent as <b>13:13</b")
    end

    it 'should transform timesheet update for ticket timestamp no hours' do
      response = construct_timesheet_activity_response(timesheet_update_changes_no_hours, 'update')
      transformed?(response, "updated timesheet  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b>  for <a target='_blank' href='/users/9'>Support</a>")
    end

    it 'should transform time entry update with task details' do
      response = construct_timesheet_activity_response(timesheet_update_changes_with_task, 'update')
      content = "updated timesheet  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ["Associated task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Update the server config (#TSK-2)</a>", 'set Billable as <b>true</b> and set Work type as <b>Onsite</b>']
      transformed?(response, content, sub_content)
    end

    it 'should transform time entry create with task details' do
      response = construct_timesheet_activity_response(timesheet_create_changes_with_task, 'create')
      content = "created timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>11:12</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ["Associated task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Update the server config (#TSK-2)</a>", 'set Billable as <b>true</b>', 'Modified <b>Note</b>']
      transformed?(response, content, sub_content)
    end

    it 'should transform time entry create with task details when the details are of not array type' do
      response = construct_timesheet_activity_response(timesheet_create_changes_with_task_without_array, 'create')
      content = "created timesheet that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>11:12</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ["Associated task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Update the server config (#TSK-2)</a>", 'set Billable as <b>true</b>', 'Modified <b>Note</b>']
      transformed?(response, content, sub_content)
    end
  end

  context 'time entries when advanced_time_tracking is enabled (MSP)', account_mode: :msp do
    before do
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
    end

    it 'should transform timesheet create for ticket timestamp' do
      response = construct_timesheet_activity_response(timeentry_create_changes, 'create')
      value = "created a time entry that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>11:12</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ['set Billable as <b>true</b>, set Work type as <b>Remote Support</b> and set Status as <b>Draft</b>', 'Modified <b>Note</b>']
      transformed?(response, value, sub_content)
    end

    it 'should transform timesheet update for ticket timestamp' do
      response = construct_timesheet_activity_response(timeentry_update_changes, 'update')
      value = "updated time entry  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>13:13</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ['set Work type as <b>Onsite</b>, set Status as <b>Saved</b> and set End date as <b>Mon, 18 Mar, 2019 12:00 AM</b>']
      transformed?(response, value, sub_content)
    end

    it 'should transform timesheet with custom_fields update for ticket module timestamp' do
      response = construct_timesheet_activity_response(timesheet_custom_field_changes, 'update')
      value = "updated time entry  that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> with time spent as <b>13:13</b>  for <a target='_blank' href='/users/9'>Support</a>"
      sub_content = ['set customfield1 as <b>123</b> and set customfield2 as <b>456.78</b>', 'Modified <b>customfield3</b>']
      transformed?(response, value, sub_content)
    end

    it 'should transform timesheet delete for ticket timestamp' do
      response = construct_timesheet_activity_response({}, 'delete')
      value = "deleted time entry that started at <b>Mon, 18 Mar, 2019 12:00 AM</b> for <a target='_blank' href='/users/9'>Support</a>"
      transformed?(response, value)
    end
  end

  context 'activity for ticket properties update' do
    it 'should have workspace change before status change' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      operation = 'create'
      content = {"actor" => {"id" => 6, "name" => "multiesm", "type" => 0}, "timestamp" => 1676022248975, "object" => {"type" => "ticket", "id" => 2}, "account_id" => "80000000", "content" => {"actor_name" => "multiesm", "changes" => {"status_name" => ["*", "Open"], "status" => [1, 2], "workspace_name" => ["*", "IT"], "workspace_id" => [nil, 2]}, "system_changes" => []}, "action" => "ticket_create"}.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket(operation, content)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('workspace')
      status_idx = result[:content].index('Status')
      expect(ws_idx < status_idx).to be_present
      operation = 'update'
      result = test_instance.ticket(operation, content)
      ws_idx = result[:content].index('workspace')
      status_idx = result[:content].index('Status')
      expect(ws_idx < status_idx).to be_present
    end
  end

  context 'ticket activities' do
    it 'should transform ticket create with properties' do
      response = construct_ticket_activity_response(ticket_create_changes, 'create')
      if Workspace.multi_workspace_mode?
        transformed?(response, 'created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b>, set Status as <b>Open</b> and set workspace as <b>IT</b>')
      else
        transformed?(response, 'created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>')
      end
    end

    it 'should transform ticket update with properties' do
      response = construct_ticket_activity_response(ticket_planned_attr_changes, 'update')
      transformed?(response, ' set planned start date as <b>Fri, 1 Jul, 2022 12:00 AM</b>, set planned end date as <b>Tue, 5 Jul, 2022 12:00 AM</b> and set planned effort as <b>1h 2m</b>')
    end

    it 'should transform system performed update for ticket' do
      response = construct_system_change_response(ticket_create_changes, 'create', { status: { id: 2 , name: 'Open' }, priority: { id: 1 , name: 'Low'} , item_category_name: ''} )
      system_transformed?(response)
    end

    it 'should transform private note forward of the ticket' do
      response = construct_ticket_note_activity_response(private_note_forward_changes, 'create')
      transformed?(response, 'forwarded a private note  to  <b>privatenotefwdto@yopmail.com</b> cc to  <b>privatenotefwdcc@yopmail.com</b> bcc to  <b>privatenotefwdbcc@yopmail.com</b>')
    end

    it 'should transform private note reply of the ticket' do
      response = construct_ticket_note_activity_response(private_note_reply_changes, 'create')
      transformed?(response, 'replied to a private note  to  <b>privatenoterplyto@yopmail.com</b> cc to  <b>privatenoterplycc@yopmail.com</b> bcc to  <b>privatenoterplybcc@yopmail.com</b>')
    end

    it 'should transform forward of the ticket' do
      response = construct_ticket_note_activity_response(public_note_forward_changes, 'create')
      transformed?(response, 'forwarded  to  <b>publicnotefwdto@yopmail.com</b> cc to  <b>publicnotefwdcc@yopmail.com</b> bcc to  <b>publicnotefwdbcc@yopmail.com</b>')
    end

    it 'should transform ticket reply of the ticket' do
      response = construct_ticket_note_activity_response(ticket_reply_changes, 'create')
      transformed?(response, 'replied  to  <b>tktrplyto@yopmail.com</b> cc to  <b>tktrplycc@yopmail.com</b> bcc to  <b>tktrplybcc@yopmail.com</b>')
    end

    it 'should transform feedback of the ticket' do
      response = construct_ticket_note_activity_response(feedback_changes, 'create')
      transformed?(response, ' added a public note')
    end

    it 'should transform feedback of the ticket if csat flag is present' do
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
      response = construct_ticket_note_activity_response(feedback_changes, 'create')
      transformed?(response, ' Responded to the survey')
    end

    it 'should transform watcher removal activity of the ticket' do
      watcher_removal_changes = { watchers: { removed: [{ id: @agent.id, name: @agent.name }] } }
      response = construct_ticket_activity_response(watcher_removal_changes, 'update')
      transformed?(response, " removed watcher <a target='_blank' href='/users/#{@agent.id}'>#{@agent.name}</a>")
    end

    it 'should transform ticket responder added activity of the ticket' do
      ticket_responder_changes = { ticket_responders: { removed:[], added: [{id: ocs_group.id, name: ocs_group.name, workspace_id: Workspace.primary_workspace_display_id}] } }
      response = construct_ticket_activity_response(ticket_responder_changes, 'update')
      transformed?(response, " added responder <a target='_blank' href='/groups/#{ocs_group.id}'>#{ocs_group.name}</a>")
    end

    it 'should transform ticket responder removal activity of the ticket' do
      ticket_responder_changes = { ticket_responders: { added: [], removed: [{id: ocs_group.id, name: ocs_group.name, workspace_id: Workspace.primary_workspace_display_id}] } }
      response = construct_ticket_activity_response(ticket_responder_changes, 'update')
      transformed?(response, " removed responder <a target='_blank' href='/groups/#{ocs_group.id}'>#{ocs_group.name}</a>")
    end

    it 'should transform ticket creation with sla policy applied' do
      response = construct_ticket_activity_response(ticket_create_changes.merge({sla_policy: { id: 21, name: 'Default SLA for Ticket Creation'}}), 'create')
      if Workspace.multi_workspace_mode?
        transformed?(response, 'created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b>, set Status as <b>Open</b> and set workspace as <b>IT</b>')
      else
        transformed?(response, 'created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>')
      end
    end

    it 'should transform ticket create with attachments' do
      ticket_attachment_changes = {
        attachments: { added: { id: 12, name: 'test attachment' } }
      }
      response = construct_ticket_activity_response(ticket_attachment_changes, 'create')
      transformed = activity_transformer.new(response).transform
      expect(transformed[0][:content]).to eq(" added attachment <a target='_blank' href='/helpdesk/attachments/12'>test attachment</a>")
    end

    it 'should transform ticket update with attachments' do
      response = construct_ticket_activity_response(ticket_attachment_changes(:added), 'update')
      transformed?(response, " added attachment <a target='_blank' href='/helpdesk/attachments/12'>test attachment</a>")
    end

    it 'should transform ticket update with cloud attachments' do
      ticket_cloud_attachment_changes = {
        attachments: { added: { url: 'https://www.dropbox.com/s/ed91xuxsijdqzpw/test', name: 'test attachment' } }
      }
      response = construct_ticket_activity_response(ticket_cloud_attachment_changes, 'update')
      transformed?(response, " added attachment <a target='_blank' href='https://www.dropbox.com/s/ed91xuxsijdqzpw/test'>test attachment</a>")
    end

    it 'should transform ticket update with removed attachments' do
      response = construct_ticket_activity_response(ticket_attachment_changes(:removed), 'update')
      transformed?(response, " removed attachment <b>test attachment</b>")
    end

    it 'should transform ticket archival activity' do
      ticket_archival_changes = { is_archived: true }
      response = construct_ticket_activity_response(ticket_archival_changes, 'update')
      transformed?(response, "Archived this ticket")
    end

    it 'should transform ticket unarchival activity ' do
      ticket_unarchival_changes = { is_archived: false }
      response = construct_ticket_activity_response(ticket_unarchival_changes, 'update')
      transformed?(response, "Unarchived this ticket")
    end

    context 'when account is in MSP mode', account_mode: :msp do
      context 'when requested_for is updated' do
        let(:old_requester) { { id: Faker::Number.number.to_i, name: Faker::Name.name } }
        let(:new_requester) { { id: Faker::Number.number.to_i, name: Faker::Name.name } }

        it 'should transform' do
          requested_for_changes = { requested_for: { id: new_requester[:id], name: new_requester[:name], old_id: old_requester[:id], old_name: old_requester[:name] } }
          response = construct_ticket_activity_response(requested_for_changes, 'update')
          transformed?(response, " set Contact as <a target='_blank' href='/users/#{new_requester[:id]}'>#{new_requester[:name]}</a>")
        end
      end

      context 'when workspace is updated' do
        let(:old_workspace) { { id: Faker::Number.number.to_i, name: Faker::Name.name } }
        let(:new_workspace) { { id: Faker::Number.number.to_i, name: Faker::Name.name } }

        it 'should transform' do
          workspace_changes = { workspace_name: [old_workspace[:name], new_workspace[:name]], workspace_id: [old_workspace[:id], new_workspace[:id]] }
          response = construct_ticket_activity_response(workspace_changes, 'update')
          transformed?(response, "Set Client as <b>#{new_workspace[:name]}</b>")
        end
      end
    end
  end

  context 'requested_item activities' do
    it 'should transform requested item update with custom_fields' do
      response = construct_requested_item_activity_response(requested_item_custom_field_changes, 'update')
      transformed?(response, "updated item <b>test</b>", ["set data_src_multi as <b>Canada, US, Germany</b>, set datasrc3 as <b>India</b>, set text as <b>testt</b>, set drop as <b>rt</b>, set muktidrop as <b>First Choice, fou</b>, set date time as <b>Thu, 3 Nov, 2022 11:15 AM</b>, set date only as <b>Wed, 23 Nov, 2022</b> and Modified <b>para</b>"])
    end

    it 'should not transform requested item update with no changes' do
      response = construct_requested_item_activity_response({}, 'update')
      transformed = activity_transformer.new(response).transform
      expect(transformed).to be_empty
    end

    it 'should transform requested item update with custom_fields hypertrail' do
      response = construct_requested_item_activity_response(requested_item_custom_field_name_changes, 'update')
      transformed?(response, "updated item <b>Adobe Illustrator CC</b> with stage as <b>approved</b>")
    end

    it 'should transform requested item update with custom_fields no para' do
      response = construct_requested_item_activity_response(requested_item_custom_field_para_changes, 'update')
      transformed?(response, "updated item <b>Adobe Illustrator CC</b> with stage as <b>approved</b>", ["set datasrc3 as <b>India</b>"])
    end

    it 'should transform requested item update with attachments' do
      response = construct_requested_item_activity_response(ticket_attachment_changes(:added), 'update')
      transformed?(response, 'updated item <b>Adobe Illustrator CC</b>', ["added attachment <a target='_blank' href='/helpdesk/attachments/12'>test attachment</a>"])
    end
  end

  context 'multi_lingual requested_item activities' do

    let(:translations) { fetch_service_item_translations }
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    let(:stubbed_translated_field_data) do
      MultiLingual::TranslatedFieldData.new(
        id: 1,
        entity_id: 1,
        entity_type: 'Catalog::Item',
        language: 'fr',
        translated_values: translations,
        vc_string_01: translations[:translated_name]
      )
      # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber
    end

    it 'should fetch translations if translations present' do
      item_id = 1
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(stubbed_translated_field_data)
      translation = Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', I18n.locale).translated_values
      expect(translation).to include(translations)
    end

    it 'should call shared field translation if shared fields feature enabled' do
      item_id = 1
      @account.workspaces.first.make_current
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      stubbed_translated_field_data[:workspace_id] = Workspace.current.display_id
      stubbed_translated_field_data[:translated_values]['custom_fields'] = nil
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(stubbed_translated_field_data)
      translation = Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', I18n.locale).translated_values
      expect(translation).to_not be(nil)
    end

    it 'should not call shared field translation if shared fields feature enabled and translation context in nil' do
      item_id = 1
      @account.workspaces.first.make_current
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(nil)
      translation = Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', I18n.locale).translated_values
      expect(translation).to eq({})
    end

    it 'should call shared field translation if shared fields feature enabled and translation context workspace id is nil' do
      item_id = 1
      @account.workspaces.first.make_current
      Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true) if Workspace.current.service_catalog_reference_form.blank?
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(stubbed_translated_field_data)
      translation = Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', I18n.locale).translated_values
      expect(translation).to_not be(nil)
    end

    it 'should retrun nil if translations are not present' do
      item_id = 1
      translation = Catalog::Multilingual::EntityTranslation.new(item_id, 'Catalog::Item', I18n.locale).translated_values
      expect(translation).to eq({})
    end

    it 'should not translate if model changes are not present' do
      response = construct_requested_item_activity_response(nil, 'create')
      transformed?(response, 'added item <b>Adobe Illustrator CC</b>', [])
    end

    it 'should transform requested item update with custom_field translations if translations present' do
      I18n.locale = :fr
      response = construct_multi_lingual_requested_item_activity_response(multi_lingual_requested_item_custom_field_changes, 'update')
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(stubbed_translated_field_data)
      transformed?(response, "#{I18n.t('ticket_activities.requested_item.updated', item_name: translations[:translated_name])}", ['défini multi french en <b>First french, Second french</b>, défini text french en <b>testt</b> et défini drop french en <b>rt french</b>'])
    ensure
      I18n.locale = :en
    end

    it 'should not transform requested item create with custom_field translations if translations present but locale is same as account language' do
      response = construct_multi_lingual_requested_item_activity_response(multi_lingual_requested_item_custom_field_changes, 'create')
      transformed?(response, 'added item <b>Adobe Illustrator CC</b>', ['set multi as <b>First, Second</b>, set text as <b>testt</b> and set drop as <b>rt</b>'])
    end

    it 'should not transform requested item create with custom_field translations if translations are not present' do
      I18n.locale = :fr
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(nil)
      response = construct_multi_lingual_requested_item_activity_response({}, 'create')
      transformed?(response, "a ajouté l'élément <b>Adobe Illustrator CC</b>", [])
    ensure
      I18n.locale = :en
    end

    it 'should not transform requested item delete with translated item name if item name in activity is different than current item name' do
      response = construct_multi_lingual_requested_item_activity_response({}, 'delete')
      translations[:name] = 'Different Name'
      I18n.locale = :fr
      stubbed_translated_field_data = MultiLingual::TranslatedFieldData.new(id: 1, entity_id: 1, entity_type: 'Catalog::Item', language: 'fr', translated_values: translations)
      allow(MultiLingual::TranslatedFieldData).to receive_message_chain(:where, :first).and_return(stubbed_translated_field_data)
      transformed?(response, "a supprimé l'élément <b>Adobe Illustrator CC</b>", [])
    ensure
      I18n.locale = :en
    end
  end

  context 'alert activities in ticket' do
    it 'should transform alert attach update for ticket via freddy' do
      response = construct_alert_activity_response(alert_update_changes_attach, alert_actor_with_freddy, nil, 'update')
      transformed?(response, "on behalf of <b>Freddy</b> attached <a target='_blank' href='/a/alerts/2'>CPU is high on fs-dns-app01.(#Alert-2)</a> | fs-dns-app01 | error")
      actor_transformed?(response, 'System')
    end

    it 'should transform alert detach update for ticket' do
      response = construct_alert_activity_response(alert_update_changes_detach, alert_actor, alert_detach_event_info, 'update')
      transformed?(response, "detached <a target='_blank' href='/a/alerts/2'>CPU is high on fs-dns-app01.(#Alert-2)</a> | fs-dns-app01 | error")
      actor_transformed?(response, @agent.name)
    end

    it 'should transform alert attach update for ticket via alert rule' do
      response = construct_alert_activity_response(alert_update_changes_attach, alert_rule_actor, nil, 'update')
      transformed?(response, "executed <a target='_blank' href='/a/admin/itom/alert-rules/1'>Alert-Rule</a>", ["attached <a target='_blank' href='/a/alerts/2'>CPU is high on fs-dns-app01.(#Alert-2)</a> | fs-dns-app01 | error"])
      actor_transformed?(response, 'System')
    end

    it 'should transform alert attach update for ticket via alert automator for ESM Accounts' do

      response = construct_alert_activity_response(alert_update_changes_attach, alert_automator_actor, nil, 'update', alert_update_system_changes_attach)
      transformed?(response, "executed <a target='_blank' href='/ws/2/admin/alert_automators/1'>Alert Workflow</a> workflow from <b>Alert is raised</b> event", ["attached <a target='_blank' href='/a/alerts/2'>CPU is high on fs-dns-app01.(#Alert-2)</a> | fs-dns-app01 | error"])
      actor_transformed?(response, 'System')
    end

    it 'should transform alert attach update for ticket by user manually' do
      response = construct_alert_activity_response(alert_update_changes_attach, alert_actor, nil, 'update')
      transformed?(response, "attached <a target='_blank' href='/a/alerts/2'>CPU is high on fs-dns-app01.(#Alert-2)</a> | fs-dns-app01 | error")
      actor_transformed?(response, @agent.name)
    end
  end

  context 'SLA escalations activities in ticket' do

    it 'should transform resolution time escalations' do
      response = construct_ticket_activity_response(ticket_escalation_changes, 'update')
      response['data'][0]['content']['system_changes'] = { resolution_notification_triggered: true }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object: Account.current.tickets.first }).transform
      content = transformed[0][:content]
      value = "Resolution time SLA escalation notification triggered for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform first response time escalations' do
      response = construct_ticket_activity_response(ticket_escalation_changes(true), 'update')
      response['data'][0]['content']['system_changes'] = { fr_notification_triggered: true }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object: Account.current.tickets.first }).transform
      content = transformed[0][:content]
      value = "First response time SLA escalation notification triggered for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform resolution time escalation notification trigger' do
      response = construct_ticket_activity_response(ticket_escalation_changes, 'update')
      response['data'][0]['content']['system_changes'] = { resolution_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object: Account.current.tickets.first }).transform
      content = transformed[0][:content]
      value = "Resolution time breached for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform first response time escalation notification trigger' do
      response = construct_ticket_activity_response(ticket_escalation_changes(true), 'update')
      response['data'][0]['content']['system_changes'] = { fr_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object: Account.current.tickets.first }).transform
      content = transformed[0][:content]
      value = "First response time breached for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform resolution time escalations if ticket object is not present' do
      response = construct_ticket_activity_response(ticket_escalation_changes, 'update')
      response['data'][0]['content']['system_changes'] = { resolution_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object_id: Account.current.tickets.first.display_id }).transform
      content = transformed[0][:content]
      value = "Resolution time breached for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform first response time escalations if ticket object is not present' do
      response = construct_ticket_activity_response(ticket_escalation_changes(true), 'update')
      response['data'][0]['content']['system_changes'] = { fr_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object_id: Account.current.tickets.first.display_id }).transform
      content = transformed[0][:content]
      value = "First response time breached for <a target='_blank' href='/ws/2/admin/sla_policies/1/edit'>Default SLA Policy</a>"
      expect(content).to include(value)
    end

    it 'should transform first response time escalations with actual SLA policy' do
      ticket = create_ticket
      ticket.update_sla_values('fr_escalated', true)
      ticket.send(:collect_model_changes)
      expect(ticket.instance_variable_get(:@central_changes)[:fr_escalated]).to be_present
      expect(ticket.instance_variable_get(:@central_changes)[:sla_policy_id]).to be_present
      sla_policy = { id: Faker::Number.number(digits: 4), name: Faker::Lorem.characters(number: 10), workspace_id: nil}
      response = construct_ticket_activity_response(ticket_escalation_changes_with_sla(true, sla_policy), 'update')
      response['data'][0]['content']['system_changes'] = { fr_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object_id: Account.current.tickets.first.display_id }).transform
      content = transformed[0][:content]
      value = "First response time breached for <a target='_blank' href='/ws/2/admin/sla_policies/#{sla_policy[:id]}/edit'>#{sla_policy[:name]}</a>"
      expect(content).to include(value)
    end

    it 'should transform resolution time escalations with actual SLA policy' do
      ticket = create_ticket
      ticket.update_sla_values('isescalated', true)
      ticket.send(:collect_model_changes)
      expect(ticket.instance_variable_get(:@central_changes)[:isescalated]).to be_present
      expect(ticket.instance_variable_get(:@central_changes)[:sla_policy_id]).to be_present
      sla_policy = { id: Faker::Number.number(digits: 4), name: Faker::Lorem.characters(number: 10), workspace_id: nil}
      response = construct_ticket_activity_response(ticket_escalation_changes_with_sla(false, sla_policy), 'update')
      response['data'][0]['content']['system_changes'] = { resolution_notification_triggered: false }
      transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, { object_id: Account.current.tickets.first.display_id }).transform
      content = transformed[0][:content]
      value = "Resolution time breached for <a target='_blank' href='/ws/2/admin/sla_policies/#{sla_policy[:id]}/edit'>#{sla_policy[:name]}</a>"
      expect(content).to include(value)
    end

    it 'should transform Sla in activities' do
      ticket = create_ticket
      ticket.update_sla_values('isescalated', true)
      ticket.send(:collect_model_changes)
      expect(ticket.instance_variable_get(:@central_changes)[:isescalated]).to be_present
      expect(ticket.instance_variable_get(:@central_changes)[:sla_policy_id]).to be_present
      sla_policy = { id: Faker::Number.number(digits: 4), name: Faker::Lorem.characters(number: 10), workspace_id: nil}
      response = construct_ticket_activity_response(ticket_escalation_changes_with_sla(false, sla_policy), 'update')
      response['data'][0]['actor']['type'] = 1
      response['data'][0]['content']['system_changes'] = { changes: { sla_policy: { id: 21, name: 'Default SLA for Ticket Creation', bh_id: 2323} } }
      response['data'][0]['content']['changes'] = { changes: { sla_policy: { id: 21, name: 'Default SLA for Ticket Creation', bh_id: 2323 } } }
      ActivitiesLog::Transformers::TicketTransformer.new(response, { object_id: Account.current.tickets.first.display_id }).transform
    end
  end

  context 'ocs ticket activities' do
    context 'with notification log activities' do
      let(:mins_until_unblock) { rand(1..30) }
      let(:default_threshold) { rand(25..100) }

      context 'for normal notifiers' do
        it 'should transform OCS notification log create via SMS activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210')
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Phone activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], mobile: '9909909999', phone: '+919876543210')
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Email activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email])
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Email at xavi@xyz.com status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Push Notification activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification])
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Push Notification at xavi@xyz.com status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Whatsapp activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], mobile: '+919909909999', phone: '9876543210')
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp at **********999 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via msteams activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams])
          transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Ms Teams at xavi@xyz.com status:started")
          actor_transformed?(response, 'System')
        end

        context 'for blocked notifiers' do
          it 'should transform OCS notification log create via SMS activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)

            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS. Agent's SMS notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform OCS notification log create via Phone activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone. Agent's Phone notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform OCS notification log create via Whatsapp activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp. Agent's Whatsapp notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end
        end
      end

      context 'for stakeholder activities' do
        it 'should transform OCS stakeholder notification log create via SMS activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], stakeholder: true, mobile: '+919909909999', phone: '9876543210')
          transformed?(response, "notified stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS stakeholder notification log create via Push Notification activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification], stakeholder: true)
          transformed?(response, "notified stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Push Notification at xavi@xyz.com.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS stakeholder notification log create via Whatsapp activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], stakeholder: true, mobile: '+919909909999', phone: '9876543210')
          transformed?(response, "notified stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp at **********999.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS stakeholder notification log create via msteams activity' do
          response = construct_ocs_notification_log_create(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams], stakeholder: true)
          transformed?(response, "notified stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Ms Teams at xavi@xyz.com.")
          actor_transformed?(response, 'System')
        end

        context 'for blocked stakeholders' do
          it 'should transform OCS stakeholder notification log create via SMS activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: true, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)
            transformed?(response, "Failed : Notification to stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS. Agent's SMS notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform OCS stakeholder notification log create via Phone activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone. Agent's Phone notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform OCS stakeholder notification log create via Whatsapp activity' do
            response = construct_ocs_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], mobile: '+919909909999', phone: '9876543210',
              is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold)
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp. Agent's Whatsapp notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end
        end
      end

      # Test coverage for NotificationLogActivityTransformer#blocked_notification_message
      context 'blocked notification transformations with whatsapp_fup reason' do
        let(:mins_until_unblock) { 15 }
        let(:default_threshold) { 50 }

        context 'when reason_name exists in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME' do
          it 'should transform blocked SMS notification with whatsapp_fup reason for agent notification' do
            # Tests OCS_NOTIFICATION_BLOCK_REASON_BY_NAME.key?(reason_name) returning true
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 701,
              reason_name: 'whatsapp_fup',  # This exists in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME
              log_type: 'agent'
            )
            # When reason exists, should use specific whatsapp_fup translation key (AGENT FORMAT)
            transformed?(response, "Failed : Notification to agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999. Agent blocked from receiving WhatsApp messages due to low engagement pattern.")
            actor_transformed?(response, 'System')
          end

          it 'should transform blocked Whatsapp notification with whatsapp_fup reason for agent notification' do
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 701,
              reason_name: 'whatsapp_fup',  # This exists in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME
              log_type: 'agent'
            )
            # Should use agent-specific whatsapp_fup translation key (AGENT FORMAT)
            transformed?(response, "Failed : Notification to agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp at **********999. Agent blocked from receiving WhatsApp messages due to low engagement pattern.")
            actor_transformed?(response, 'System')
          end

          it 'should transform blocked notification with whatsapp_fup reason for group notification' do
            # Tests OCS_NOTIFICATION_BLOCK_REASON_BY_NAME.key?(reason_name) returning true
            # AND log_type == 'group' branch
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 701,
              reason_name: 'whatsapp_fup',
              log_type: 'group'
            )
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999. Agent blocked from receiving WhatsApp messages due to low engagement pattern.")
            actor_transformed?(response, 'System')
          end
        end

        context 'when reason_name does not exist in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME' do
          it 'should transform blocked SMS notification with unknown reason using default message for agent' do
            # Tests OCS_NOTIFICATION_BLOCK_REASON_BY_NAME.key?(reason_name) returning false
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 999,
              reason_name: 'unknown_block_reason',  # This does NOT exist in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME
              log_type: 'agent'
            )
            # Should use default blocked notification message since reason is not in constant (AGENT FORMAT)
            transformed?(response, "Failed : Notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS. Agent's SMS notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform blocked SMS notification with unknown reason using default message for group' do
            # Tests OCS_NOTIFICATION_BLOCK_REASON_BY_NAME.key?(reason_name) returning false
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 999,
              reason_name: 'unknown_block_reason',  # This does NOT exist in OCS_NOTIFICATION_BLOCK_REASON_BY_NAME
              log_type: 'group'
            )
            # Should use default blocked notification message since reason is not in constant (GROUP FORMAT)
            transformed?(response, "Failed : Notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS. Agent's SMS notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end

          it 'should transform blocked notification when reason_name is nil' do
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: false,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: nil,
              reason_name: nil,  # nil should also trigger the false branch
              log_type: 'agent'
            )
            # Should use default message since reason is nil (AGENT FORMAT)
            transformed?(response, "Failed : Notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone. Agent's Phone notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end
        end

        context 'stakeholder notifications with reason handling' do
          it 'should handle stakeholder blocked notifications with whatsapp_fup reason' do
            response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(
              channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp],
              mobile: '+919909909999',
              phone: '9876543210',
              is_stakeholder: true,
              mins_until_unblock: mins_until_unblock,
              default_threshold: default_threshold,
              reason_id: 701,
              reason_name: 'whatsapp_fup',
              log_type: 'group'
            )
            transformed?(response, "Failed : Notification to stakeholder:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp. Agent's Whatsapp notification limit exceeded. Notifications will resume after a time penalty.")
            actor_transformed?(response, 'System')
          end
        end
      end
    end

    context 'with individual responders' do
      context 'for notification via channels' do
        it 'should transform OCS notification log create via SMS activity' do
          response = construct_ocs_notification_log_agent_create_sms(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210')
          transformed?(response, "notified <a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via SMS activity for second time' do
          response = construct_ocs_notification_log_agent_create_sms(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210')
          response['data'][0]['content'][:properties][:level] = 2
          transformed?(response, "notified <a target='_blank' href='/users/99'>Xavi Alonso</a> again via SMS at **********999 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Phone activity' do
          response = construct_ocs_notification_log_agent_create_phone(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], mobile: '9909909999', phone: '+919876543210')
          transformed?(response, "notified <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210 status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Email activity' do
          response = construct_ocs_notification_log_agent_create_email(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email])
          transformed?(response, "notified <a target='_blank' href='/users/99'>Xavi Alonso</a> via Email at xavi@xyz.com status:started")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create via Push Notification activity' do
          response = construct_ocs_notification_log_agent_create_push_notification(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification])
          transformed?(response, "notified <a target='_blank' href='/users/99'>Xavi Alonso</a> via Push Notification at xavi@xyz.com status:started")
          actor_transformed?(response, 'System')
        end
      end

      context 'for failed Notifications via channels' do

        let(:mins_until_unblock) { rand(1..30) }
        let(:default_threshold) { rand(25..100) }

        it 'should transform OCS notification log create failed no contact info activity when phone number is nil' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create failed no contact info activity when phone number is with missing contact' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'missing_contact')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone: (Missing contact information)")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log create failed unanswered info activity when phone number is nil' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log update failed no contact info activity when email is blank' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email], error_message: 'invalid_contact', phone: '9876543210')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Email.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log update failed invalid phone number activity' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact', phone: '9876543210')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******210: Invalid contact information.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log update failed unsupported sms region activity' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], error_message: 'unsupported_region_for_sms', phone: '+919876543210')
          transformed?(response, "notified to <a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********210 status:Failed (Agent's phone number belongs to an unsupported region).")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification cycle update failed notification limit exceeded in trial activity' do
          response = construct_ocs_notification_log_agent_failed_update_error(system_actor, channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'notification_limit_exceeded', phone: '+919876543210')
          transformed?(response, "Failed : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210: Notification limit exceeded in trial.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS blocked responder notification log create failed via SMS activity' do
          response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], mobile: '+919909909999', phone: '9876543210',
                                                                                            is_stakeholder: false, mins_until_unblock: mins_until_unblock, default_threshold: default_threshold, reason_id: nil, reason_name: nil)
          transformed?(response, "Failed : Notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS. Agent's SMS notification limit exceeded. Notifications will resume after a time penalty.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification log update failed whatsapp fup limit exceeded' do
          response = construct_ocs_agent_notification_log_create_activity_for_blocked_users(channel: Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], mobile: '+919909909999', phone: '9876543210',
                                                                                            is_stakeholder: false, mins_until_unblock: nil, default_threshold: nil, reason_id: 701, reason_name: 'whatsapp_fup')
          transformed?(response, "Failed : Notification to agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp at **********999. Agent blocked from receiving WhatsApp messages due to low engagement pattern.")
          actor_transformed?(response, 'System')
        end

        it 'should transform OCS notification cycle update failed unanswered call' do
          response = construct_ocs_notification_log_agent_update('failed', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], event_info: { "ip_address": '127.0.0.1', "ocs_account_id": 1, "status_info": 'unanswered_call' })
          transformed?(response, "Unresponded : notification to <a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******237.")
        end

        it 'should transform Ocs for reaching end of responder escalation path' do
          response = construct_ocs_notification_cycle_update_agent('completed', agent_actor, event_info: cycle_update_event_info)
          transformed?(response, "Reached end of escalation path for individual responder : <a target='_blank' href='/users/99'>Xavi Alonso</a>")
        end

        it 'should transform Ocs for reaching end of responder escalation path with uppercase Completed status' do
          response = construct_ocs_notification_cycle_update_agent('Completed', agent_actor, event_info: cycle_update_event_info)
          transformed?(response, "Reached end of escalation path for individual responder : <a target='_blank' href='/users/99'>Xavi Alonso</a>")
        end
      end

      context 'Notification actions' do
        it 'should transform OCS notification log acknowledge first response via SMS activity' do
          response = construct_ocs_notification_log_agent_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], first_response: true)
          transformed?(response, 'Acknowledged via SMS. Escalation stopped for individual responder : <a target=\'_blank\' href=\'/users/99\'>Xavi Alonso</a>')
          actor_transformed?(response, @agent.name)
        end

        it 'should transform OCS notification log update resolve activity' do
          response = construct_ocs_notification_log_agent_update('Stopped', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email])
          transformed?(response, 'resolved via Email by individual responder: <a target=\'_blank\' href=\'/users/99\'>Xavi Alonso</a>')
          actor_transformed?(response, @agent.name)
        end
      end

      context 'Avoid Transformation' do
        it 'should skip transform OCS notification cycle create agent activity' do
          response = construct_ocs_notification_cycle_agent_create_for_esm_accounts
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end

        it 'should skip transform OCS notification cycle update agent acknowledged activity' do
          response = construct_ocs_notification_cycle_update_agent('Acknowledge', agent_actor, event_info: cycle_update_event_info)
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end

        it 'should skip transform OCS notification cycle update agent escalate activity' do
          response = construct_ocs_notification_cycle_update_agent('Escalate', agent_actor, event_info: cycle_update_event_info)
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end

        it 'should skip transform OCS notification cycle update agent Stopped activity' do
          response = construct_ocs_notification_cycle_update_agent('Stopped', agent_actor, event_info: cycle_update_event_info)
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end

        it 'should skip transform OCS notification cycle update agent Failed activity' do
          response = construct_ocs_notification_cycle_update_agent('Failed', agent_actor, event_info: cycle_update_event_info)
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end

        it 'should skip transform OCS notification cycle update agent start activity' do
          response = construct_ocs_notification_cycle_update_agent('started', agent_actor, event_info: cycle_update_event_info)
          transformed = activity_transformer.new(response).transform
          expect(transformed.blank?).to be(true)
        end
      end
    end

    it 'should transform OCS notification log update acknowledge activity' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms])
      transformed?(response, 'acknowledged via SMS')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update acknowledge activity' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp])
      transformed?(response, 'acknowledged via Whatsapp')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update acknowledge activity for msteams' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams])
      transformed?(response, 'acknowledged via Ms Teams')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log escalate first response via SMS activity' do
      response = construct_ocs_notification_log_update('Escalate', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], first_response: true)
      transformed?(response, 'escalated to <b>level 3</b> agents via SMS. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log acknowledge first response via Push Notification activity' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification], first_response: true)
      transformed?(response, 'acknowledged via Push Notification. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update acknowledge activity via Push Notification' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification])
      transformed?(response, 'acknowledged via Push Notification')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log escalate first response via Push Notification activity' do
      response = construct_ocs_notification_log_update('Escalate', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:push_notification], first_response: true)
      transformed?(response, 'escalated to <b>level 3</b> agents via Push Notification. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log acknowledge first response via Whatsapp activity' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], first_response: true)
      transformed?(response, 'acknowledged via Whatsapp. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update acknowledge activity via Whatsapp' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp])
      transformed?(response, 'acknowledged via Whatsapp')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log escalate first response via Whatsapp activity' do
      response = construct_ocs_notification_log_update('Escalate', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp], first_response: true)
      transformed?(response, 'escalated to <b>level 3</b> agents via Whatsapp. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log acknowledge first response via msteams activity' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams], first_response: true)
      transformed?(response, 'acknowledged via Ms Teams. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update acknowledge activity via msteams' do
      response = construct_ocs_notification_log_update('Acknowledge', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams])
      transformed?(response, 'acknowledged via Ms Teams')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log escalate first response via msteams activity' do
      response = construct_ocs_notification_log_update('Escalate', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:teams], first_response: true)
      transformed?(response, 'escalated to <b>level 3</b> agents via Ms Teams. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update escalate activity' do
      response = construct_ocs_notification_log_update('Escalate', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone])
      transformed?(response, 'escalated to <b>level 3</b> agents via Phone.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update resolve activity' do
      response = construct_ocs_notification_log_update('Stopped', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email])
      transformed?(response, 'resolved via Email')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification log update fail activity' do
      response = construct_ocs_notification_log_update('Failed', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], first_response: false, actor: system_actor)
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******237.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification log update fail activity with error message' do
      response = construct_ocs_notification_log_update('Failed', Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], first_response: false, actor: system_actor, event_info: cycle_update_event_info_fail)
      transformed?(response, "Unresponded : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******237.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle create activity' do
      response = construct_ocs_notification_cycle_create_for_esm_accounts
      transformed?(response, "Triggered <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/shift/129/edit'>NagiOS</a>")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle create activity For EP enabled accounts' do
      begin
        response = construct_ocs_notification_cycle_create_for_esm_accounts
        transformed?(response, "Triggered <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/shift/129/edit'>NagiOS</a>")
        actor_transformed?(response, 'System')
      end
    end

    it 'should transform OCS notification cycle create activity For EP And ESM enabled accounts' do
      begin
        response = construct_ocs_notification_cycle_create_for_esm_accounts
        transformed?(response, "Triggered <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/1/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/1/shift/129/edit'>NagiOS</a>")
        actor_transformed?(response, 'System')
      end
    end

    it 'should transform OCS notification cycle create activity for ESM accounts' do
      begin
        response = construct_ocs_notification_cycle_create_for_esm_accounts
        transformed?(response, "Triggered <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/1/shift/129/edit'>NagiOS</a>")
        actor_transformed?(response, 'System')
      end
    end

    it 'should transform OCS notification cycle update acknowledged activity' do
      response = construct_ocs_notification_cycle_update('Acknowledge', agent_actor, event_info: cycle_update_event_info)
      transformed?(response, 'acknowledged via Web. Escalation stopped.')
      actor_transformed?(response, @agent.name)
    end

    it 'should transform OCS notification cycle update subsequent shift trigger activity' do
      response = construct_ocs_notification_cycle_update(nil, system_actor, changes: shift_changes_cycle_start)
      transformed?(response, "Triggered <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/119/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/119/shift/129/edit'>Test Shift</a>")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update escalate to next level activity' do
      response = construct_ocs_notification_cycle_update('Acknowledge', system_actor, changes: shift_changes_next_level, event_info: cycle_update_event_info, level: 2)
      transformed?(response, "Unacknowledged or unresolved by <b>level 1</b> agents within the timeout period, <b>level 2</b> agents will be notified as per the escalation path outlined in <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/119/escalation-policies/1'>Urgent EP</a> for <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/119/shift/129/edit'>Test Shift</a>")
    end

    it 'should transform OCS notification cycle update completed activity' do
      response = construct_ocs_notification_cycle_update('Completed', system_actor, event_info: cycle_update_event_info)
      transformed?(response, "looped through the escalation path as per <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/a/admin/itom/oncall-schedules/119'>Test Schedule / Test Shift</a> maximum number of times.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update stopped activity' do
      response = construct_ocs_notification_cycle_update('Stopped', system_actor, event_info: cycle_update_event_info)
      transformed?(response, 'stopped escalation.')
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed no contact info activity when phone number is nil' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone (Missing contact information).")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed no contact info activity when phone number blank' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact', phone: '')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone (Missing contact information).")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed no contact info activity when email is blank' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email], error_message: 'invalid_contact', phone: '9876543210')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Email (Missing contact information).")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed invalid phone number activity' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'invalid_contact', phone: '9876543210')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******210: Invalid contact information.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed legacy invalid phone number activity' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'Contact information is empty.', phone: '9876543210')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at *******210: Invalid contact information.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed unsupported sms region activity' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms], error_message: 'unsupported_region_for_sms', phone: '+919876543210')
      transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********210 status:Failed (Agent's phone number belongs to an unsupported region).")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update failed notification limit exceeded in trial activity' do
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'notification_limit_exceeded', phone: '+919876543210')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210: Notification limit exceeded in trial.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update activity when there is invalid data' do
      { "notification_status": [{ "id":  1, "name": 'Started' }, { "id":  13, "name": 'InvalidData' }]}
      response = construct_ocs_notification_cycle_update_fail('Failed', system_actor, Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone], error_message: 'notification_limit_exceeded', phone: '+919876543210')
      transformed?(response, "Failed : notification to <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210: Notification limit exceeded in trial.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update activity when there is invalid data' do
      model_changes = { "notification_status": [{ "id":  1, "name": "Started" }, { "id":  13, "name": "InvalidData" }]}
      response = construct_ocs_notification_cycle_update(
        'InvalidData', system_actor, changes: model_changes, event_info: cycle_update_event_info)
      transformed?(response, "On call notifications have been disabled for <b>Medium</b> priority incidents as per <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/119'>Test Schedule</a>.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle update activity when there is invalid data without associated workspace id' do
      model_changes = { "notification_status": [{ "id":  1, "name": "Started" }, { "id":  13, "name": "InvalidData" }]}
      response = construct_ocs_notification_cycle_update(
        'InvalidData', system_actor, changes: model_changes, event_info: cycle_update_event_info)
      response["data"][0]["content"][:associations][:schedule].delete(:product_workspace_id)
      transformed?(response, "On call notifications have been disabled for <b>Medium</b> priority incidents as per <a target='_blank' href='/a/admin/itom/oncall-schedules/119'>Test Schedule</a>")
      actor_transformed?(response, 'System')
    end

    it 'should transfrom OCS notification cycle update activity when esclation is ended' do
      response = construct_ocs_notification_cycle_update_when_esc_stopped
      transformed?(response, "Ended escalation <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/119/escalation-policies/147'>Urgent-High Priority Escalation Policy</a> for <a target='_blank' href='/ws/2/a/admin/itom/oncall-schedules/119/shift/129/edit'>Test Shift</a>.")
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle destroy activity when someone resolves incident' do
      response = construct_ocs_notification_cycle_destroy
      transformed?(response, 'ended escalation.')
      actor_transformed?(response, 'System')
    end

    it 'should skip transform OCS notification cycle destroy activity when triggerred from agent' do
      response = construct_ocs_notification_cycle_agent_destroy
      transformed = activity_transformer.new(response).transform
      expect(transformed.blank?).to be(true)
    end

    it 'should transform OCS notification cycle destroy activity when previous status is started' do
      response = const_ocs_nc_dest_wh_stopped({ id: 1, name: 'Started' })
      transformed?(response, 'ended escalation.')
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle destroy activity when previous status is escalated' do
      response = const_ocs_nc_dest_wh_stopped({ id: 6, name: 'Escalate' })
      transformed?(response, 'ended escalation.')
      actor_transformed?(response, 'System')
    end

    it 'should transform OCS notification cycle destroy activity when previous status is in_progress' do
      response = const_ocs_nc_dest_wh_stopped({ id: 16, name: 'InProgress' })
      transformed?(response, 'ended escalation.')
      actor_transformed?(response, 'System')
    end

    context 'agent number cases' do
      before do
        stub_const('TelephoneNumber', Class.new do
          def self.valid?(number)
            return false if number.blank?
            /^\+\d{7,15}$/.match?(number.to_s)
          end
        end)
      end

      it 'should call masked_contact when contact_type exists for SMS' do
        # Test SMS channel with preferences - covers line 21 where masked_contact is called
        response = construct_ocs_notification_log_create(
          Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
          mobile: '+919909909999',
          phone: '9876543210'
        )

        # Verify the transformation works and includes masked number from preferences
        transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999 status:started")
        actor_transformed?(response, 'System')
      end

      it 'should call masked_contact for WhatsApp channel' do
        # Test WhatsApp channel with preferences - covers line 21 where masked_contact is called
        response = construct_ocs_notification_log_create(
          Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:whatsapp],
          mobile: '+919909909999',
          phone: '9876543210'
        )

        # Verify the transformation works and includes masked number from preferences
        transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Whatsapp at **********999 status:started")
        actor_transformed?(response, 'System')
      end

      it 'should fallback to get_agent_number when masked_contact returns nil' do
        # Test with phone channel that doesn't have specific contact type in preferences
        # This will trigger line 22 where get_agent_number is called as fallback
        response = construct_ocs_notification_log_create(
          Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:phone],
          mobile: '9909909999', # Invalid format to test fallback
          phone: '+919876543210'
        )

        # Verify the transformation falls back to phone number masking
        transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Phone at **********210 status:started")
        actor_transformed?(response, 'System')
      end

      it 'should mask valid numbers in masked_contact method' do
        # Test that line 61 is covered - where mask_number is called for valid numbers
        response = construct_ocs_notification_log_create(
          Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:sms],
          mobile: '+919909909999' # Valid format triggers masking on line 61
        )

        # Verify that the valid number gets properly masked
        transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via SMS at **********999 status:started")
        actor_transformed?(response, 'System')
      end

      it 'should handle invalid numbers in masked_contact method' do
        # Test that line 61 returns nil for invalid numbers
        response = construct_ocs_notification_log_create(
          Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email] # Email channel to test email fallback
        )

        # Verify email is used when phone numbers are not valid
        transformed?(response, "notified <b>level 1</b> on-call agent:<a target='_blank' href='/users/99'>Xavi Alonso</a> via Email at xavi@xyz.com status:started")
        actor_transformed?(response, 'System')
      end
    end
  end

  context 'statuspage ticket activities' do
    shared_examples_for 'transformed status page ticket activity' do |actor_type = :agent|
      let(:actor_name) do
        case actor_type
        when :agent, :agent_with_system_actor, :agent_with_system_name
          @agent.name
        when :system
          @account.system_user_from_cache.name
        end
      end

      let(:actor_id) do
        case actor_type
        when :agent, :agent_with_system_actor, :agent_with_system_name
          @agent.id
        when :system
          @account.system_user_from_cache.id
        end
      end

      it 'should transform status page incident create activity' do
        response = construct_sp_incident_create(status_page_id: sp_config[:id], actor_type: actor_type)
        sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, "published an incident to the status page (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)", sub_contents)
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident create activity when services are not added' do
        response = construct_sp_incident_create_without_services(status_page_id: sp_config[:id], actor_type: actor_type)
        sub_contents = ['Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, "published an incident to the status page (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)", sub_contents)
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident update activity' do
        response = construct_sp_incident_update(status_page_id: sp_config[:id], actor_type: actor_type)
        sub_contents = ['Set title as status page incident title updated', 'Set description as status page incident description updated', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>', 'Set end time to <b>Wed, 21 Jun, 2023  3:11 PM</b>']
        transformed?(response, "updated the status page incident (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title updated</a>)", sub_contents)
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident update activity when services are updated' do
        response = construct_sp_incident_update_with_services(status_page_id: sp_config[:id], actor_type: actor_type)
        sub_contents = ['Updated status of service(s) <b>Status page service 1, Status page service 2</b> to <b>Degraded performance</b>', 'Removed service(s) <b>Status page service 3</b>', 'Set status to <b>Resolved</b>']
        transformed?(response, "updated the status page incident (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)", sub_contents)
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident destroy activity' do
        response = construct_sp_incident_destroy(status_page_id: sp_config[:id], actor_type: actor_type)
        transformed?(response, 'deleted the status page incident')
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident destroy activity when system destroys it' do
        response = construct_sp_incident_system_destroy(status_page_id: sp_config[:id], actor_type: actor_type)
        transformed?(response, 'deleted the status page incident')
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident note create activity' do
        response = construct_sp_incident_update_create(status_page_id: sp_config[:id], actor_type: actor_type)
        transformed?(response, "added a note to the status page incident (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)")
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident note update activity' do
        response = construct_sp_incident_update_update(status_page_id: sp_config[:id], actor_type: actor_type)
        transformed?(response, "updated a note in the status page incident (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)")
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end

      it 'should transform status page incident note destroy activity' do
        response = construct_sp_incident_update_destroy(status_page_id: sp_config[:id], actor_type: actor_type)
        transformed?(response, "deleted a note from the status page incident (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)")
        actor_transformed?(response, actor_name)
        actor_id_transformed?(response, actor_id)
      end
    end

    context 'when account has status page config' do
      let!(:sp_config) { save_single_status_page_config.config[:status_pages].first }

      after do
        ::Config.unscoped_config(:status_page).destroy_all
      end

      context 'when actor type is system' do
        context 'when actor is agent' do
          it_behaves_like 'transformed status page ticket activity', :agent_with_system_actor
        end

        context 'when actor is system' do
          it_behaves_like 'transformed status page ticket activity', :system
        end
      end

      context 'when actor type is agent' do
        context 'when actor is agent' do
          context 'when name is System' do
            it_behaves_like 'transformed status page ticket activity'
          end

          context 'when name is not System' do
            it_behaves_like 'transformed status page ticket activity'
          end
        end
      end

      context 'when transformed content in blank' do
        before do
          allow_any_instance_of(StatusPage::ActivityTransformer).to receive(:status_page_activity_transformer).and_return({ content: '' })
        end

        it 'should not transform status page incident create activity' do
          response = construct_sp_incident_create(status_page_id: sp_config[:id])
          expect(ActivitiesLog::Transformers::TicketTransformer.new(response).transform).to be_empty
        end
      end
    end

    context 'when status page config does not exist' do
      it 'should transform status page incident create activity' do
        response = construct_sp_incident_create(status_page_id: 1)
        sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, 'published an incident to the status page (status page incident title)', sub_contents)
        actor_transformed?(response, @agent.name)
      end
    end

    context 'when status page config does not have the config for given status page id' do
      let!(:sp_config) { save_single_status_page_config.config[:status_pages].first }

      after do
        ::Config.unscoped_config(:status_page).destroy_all
      end

      it 'should transform status page incident create activity without hyperlink' do
        response = construct_sp_incident_create(status_page_id: Faker::Number.number(digits: 4))
        sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, 'published an incident to the status page (status page incident title)', sub_contents)
        actor_transformed?(response, @agent.name)
      end
    end

    context 'when status page config has custom domain' do
      let(:custom_domain) { "#{Faker::Internet.domain_word}.#{Faker::Internet.domain_name}" }
      let!(:sp_config) { save_single_status_page_config(custom_domain: custom_domain).config[:status_pages].first }

      after do
        ::Config.unscoped_config(:status_page).destroy_all
      end

      it 'should transform status page incident create activity with custom domain link' do
        response = construct_sp_incident_create(status_page_id: sp_config[:id])
        sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, "published an incident to the status page (<a target='_blank' href='https://#{sp_config[:custom_domain]}/incidents/123'>status page incident title</a>)", sub_contents)
        actor_transformed?(response, @agent.name)
      end
    end

    context 'when ESM is enabled' do
      let(:sp_config) { save_single_status_page_config.config[:status_pages].first }
      let(:sp_domain) { sp_config.config[:status_pages].first[:domain] }
      let(:primary_ws) { Workspace.primary_workspace }
      before do

        primary_ws.make_current
        sp_config
      end

      after do
        ::Config.unscoped_config(:status_page).destroy_all

      end

      it 'should transform status page incident create activity' do
        response = construct_sp_incident_create(status_page_id: sp_config[:id])
        sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
        transformed?(response, "published an incident to the status page (<a target='_blank' href='https://#{sp_config[:domain]}/incidents/123'>status page incident title</a>)", sub_contents)
        actor_transformed?(response, @agent.name)
      end

      context 'when workspace ID is invalid' do
        it 'should transform status page incident create activity without hyperlink' do
          response = construct_sp_incident_create(status_page_id: sp_config[:id])
          response['data'][0]['content']['associations']['status_page']['workspace_id'] = Faker::Number.number(digits: 4)
          sub_contents = ['Set status of service(s) <b>Status page service 1</b> to <b>Partial outage</b>', 'Set status of service(s) <b>Status page service 2</b> to <b>Major outage</b>', 'Set start time to <b>Wed, 21 Jun, 2023  2:05 PM</b>']
          transformed?(response, 'published an incident to the status page (status page incident title)', sub_contents)
          actor_transformed?(response, @agent.name)
        end
      end
    end
  end

  context 'workflow' do
    it 'should transform webrequest details for ticket' do
      response = construct_webrequest_response('ticket', 14, 'Ticket is raised ')
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/851'>Test</a> workflow from <b>Ticket is raised </b> event")
    end

    it 'should transform Expression details for ticket' do
      response = construct_expression_response('ticket', 14, 'Ticket is raised ')
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/851'>Expression</a> workflow from <b>Ticket is raised </b> event")
    end

    context 'ticket responder activities' do
      context 'with addition of responders along with some failures' do
        it 'should tranform the responder addition' do
          response = ticket_responders_workflow_response
          transformed?(response, activity_response_for_responder_group_workflow[:value], activity_response_for_responder_group_workflow[:sub_content])
        end
      end
    end

    context 'send_approval_mail' do
      it 'parallel_approvals enabled - should transform send_approval_mail action' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14}, 'timestamp' => 1744262696684, 'object' => {'type' => 'ticket', 'id' => 1}, 'account_id' => '1620000186', 'content' => {'actor_name' => 'Ticket Workflow', 'system_changes' => {'name' => 'FS-263508', 'changes' => {'send_approval_mail_to_group' => [{'approval_group_name' => 'Desgin goup'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Service request is raised ', 'waiting_event_names' => ['Approval']}, 'workspace_id' => 2}}, 'action' => 'ticket_update'}]}
        response = JSON.parse(response.to_json)
        result = activity_transformer.new(response).transform
        expect(result.first[:sub_contents]).to eq(['Initiated approval requests to <b>Desgin goup</b>', 'Workflow is waiting for another event <b>Approval</b>'])
      end

      it 'parallel approval enabled - No Approvers available' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14}, 'timestamp' => 1744277075987, 'object' => {'type' => 'ticket', 'id' => 99}, 'account_id' => '1620000186', 'content' => {'actor_name' => 'Ticket Workflow', 'system_changes' => {'name' => 'Onboarding workflow', 'changes' => {'workflow_approval_group_failed' => [{'approval_group_name' => 'Onboarding approvers'}, {'approval_group_name' => 'Finance group'}, {'approval_group_name' => 'Sales group'}]}, 'id' => 8474, 'properties' => {'current_event_name' => 'Service request is raised ', 'waiting_event_names' => ['Approval']}, 'workspace_id' => 2}}, 'action' => 'ticket_update'}]}
        response = JSON.parse(response.to_json)
        result = activity_transformer.new(response).transform
        expect(result.first[:sub_contents]).to eq(['Failed to create approval group(s) <b>Onboarding approvers, Finance group and Sales group</b> since no approvers are present', 'Workflow is waiting for another event <b>Approval</b>'])
      end

      it 'parallel_approvals disabled - should transform send_approval_mail action' do
        response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14}, 'timestamp' => 1744264022300, 'object' => {'type' => 'ticket', 'id' => 1}, 'account_id' => '1', 'content' => {'actor_name' => 'Ticket Workflow', 'system_changes' => {'name' => 'WF1', 'changes' => {'send_approval_mail' => [{'id' => 6304, 'name' => 'local'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Service request is raised ', 'waiting_event_names' => ['Approval']}, 'workspace_id' => 2}}, 'action' => 'ticket_update'}]}
        response = JSON.parse(response.to_json)
        result = activity_transformer.new(response).transform
        expect(result.first[:sub_contents]).to eq(["Sent approval mail to <a target='_blank' href='/users/6304'>local</a>", 'Workflow is waiting for another event <b>Approval</b>'])
      end

      it 'parallel approval disabled - No Approvers available' do
        response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 14}, 'timestamp' => 1744277298395, 'object' => {'type' => 'ticket', 'id' => 1}, 'account_id' => '1', 'content' => {'actor_name' => 'Ticket Workflow', 'system_changes' => {'name' => 'WF1', 'changes' => {'workflow_approval_failed' => [{'req_email' => 'dev@localhost.com'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Service request is raised ', 'waiting_event_names' => ['Approval']}, 'workspace_id' => 2}}, 'action' => 'ticket_update'}]}
        response = JSON.parse(response.to_json)
        result = activity_transformer.new(response).transform
        expect(result.first[:sub_contents]).to eq(['Approver not present', 'Workflow is waiting for another event <b>Approval</b>'])
      end
    end
  end

  context 'tasks' do
    it 'should transform task create for ticket' do
      response = construct_task_activity_response(task_create_changes, 'create')
      transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> ")
    end

    it 'should transform task create for ticket when esm is enabled with multi workspace mode' do
      allow_any_instance_of(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_task_activity_response(task_create_changes, 'create')
      transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> ")
    end

    it 'should transform task update for ticket' do
      response = construct_task_activity_response(task_update_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> with group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>, title as <b><a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a></b>")
    end

    it 'should transform task update for ticket' do
      response = construct_task_activity_response(task_planned_attr_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with planned start date as <b>Fri, 1 Jul, 2022 12:00 AM</b>, planned end date as <b>Tue, 5 Jul, 2022 12:00 AM</b>, planned effort as <b>1h 2m</b>")
    end

    it 'should transform task delete for ticket' do
      response = construct_task_activity_response(destroy_changes, 'delete')
      transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>')
    end

    it "should transform task create for tickets with task ola policy executed" do
      response = construct_task_activity_response(task_create_changes.merge(task_ola_execution_changes("Default OLA for Ticket Tasks", "Default")), 'create')
      transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> ", ["System executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ola_policies/21/edit'>Default OLA for Ticket Tasks</a> (OLA)", "System applied Business Hours <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/business_calendars/6/edit'>Default</a>"])
    end

    it 'should transform task creation with ola policy applied' do
      response = construct_task_activity_response(task_create_changes.merge(task_ola_execution_changes('Default OLA for Ticket Tasks')), 'create')
      transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> ", ["System executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ola_policies/21/edit'>Default OLA for Ticket Tasks</a> (OLA)"])
    end

    it 'should transform task update for ticket with custom fields' do
      response = construct_task_activity_response(task_custom_field_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a> with group as <b><a target='_blank' href='/groups/31'>Change Team</a></b>, title as <b><a target='_blank' href='/a/tickets/1?current_tab=tasks'>test (#TSK-49)</a></b>", ['set customfield1 as <b>sales</b>, set customfield2 as <b>finance</b>, set customfield3 as <b>marketing</b> and Modified <b>customfield4</b>'])
    end
    # rubocop:enable Style/StringLiterals

    it 'should transform system task create for ticket with custom fields' do
      response = construct_system_ticket_response({}, 'update', { add_task: [task_custom_field_changes] } )
      system_transformed?(response)
    end

    it 'should transform task timer node' do
      response = construct_system_ticket_response({}, 'update', { add_task: [task_timer_node_changes] } )
      system_transformed?(response)
    end

    it 'should transform system task update for ticket with custom fields' do
      response = construct_system_ticket_response({}, 'update', { update_task: task_custom_field_changes.merge!({'properties': { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response)
    end

    it 'should transform system task create for ticket without custom fields' do
      response = construct_system_ticket_response({}, 'update', { add_task: [task_create_changes] } )
      system_transformed?(response)
    end

    it 'should transform system task update for change with ola policy executed' do
      response = construct_system_ticket_response( {}, 'update', { update_task: task_ola_execution_changes('Default OLA for Ticket Tasks', 'Default').tap { |h| h['properties'] = { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } } )
      system_transformed?(response)
    end

    it 'should transform system task update' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { group: { id: 1, name: 'test' } }.tap { |h| h['properties'] = { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } } )
      system_transformed?(response)
    end

    it 'should transform system task planned dates update' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { planned_start_date: '2022-04-13T00:00:00+05:30', planned_end_date: '2022-04-15T00:00:00+05:30' }.tap { |h| h['properties'] = { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } } )
      system_transformed?(response)
    end

    it 'should transform system task planned effort update' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { planned_effort: '3h' }.tap { |h| h['properties'] = { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } } )
      system_transformed?(response)
    end
  end

  context 'send email to' do
    it 'should transform send email to data' do
      response = construct_send_email_to('ticket')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ["Sent mail to <a target='_blank' href='/users/26'>User1</a>", '', 'Sent mail to Users copied to the ticket - <b>user1 <user1@gmail.com></b> and <b>user2 <user2@yopmail.com></b>', '<b>Workflow Ends</b>'])
    end

    it 'should transform send email to data group by action' do
      response = construct_send_email_to('ticket')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ["Sent mail to <a target='_blank' href='/users/26'>User1</a>", '', 'Sent mail to Users copied to the ticket - <b>user1 <user1@gmail.com></b> and <b>user2 <user2@yopmail.com></b>', '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform send emails to external emails' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}, agent_groups: [{id: '1', name: 'test', workspace_id: '1' }]]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event", ['Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>', '', "Sent mail to Agent Group(s) <a target='_blank' href='/ws/1/admin/agent_groups/1'>test</a>", '<b>Workflow Ends</b>'])
    end

    it 'should transform send emails to external emails group by action' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ['Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>', '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform send emails cc with rg to data' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{
        email_cc: { requester_groups: [
          {id: 86, name: 'HR Team', email: ['requester2@yopmail.com'], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID},
          {id: 87, name: 'Finance Team', email: ['requester1@yopmail.com'], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
          ]
        }
      }]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ["Sent mail cc Requester Group(s) <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/86/edit'>HR Team</a>, <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/87/edit'>Finance Team</a>", '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform send email_to with ticket_cc to data group by Action' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{
        cc_emails: ['agent1@yopmail.com', 'agent2@yopmail.com']
      }]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ['Sent mail to Users copied to the ticket - <b>agent1@yopmail.com</b> and <b>agent2@yopmail.com</b>', '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform send email_to and email_cc with multiple actions' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [
        {
          "users": [
            {
              "id": 6,
              "name": 'Requester1',
              "email": 'requester1@yopmail.com'
            }
          ],
          "cc_emails": {},
          "requester_groups": [],
          "cabs": [],
          "external_emails": [],
          "email_bcc": {
            "users": [
              {
                "id": 1,
                "name": 'Support',
                "email": 'sample@freshservice.com'
              }
            ],
            "cc_emails": {},
            "requester_groups": [],
            "cabs": [],
            "external_emails": []
          },
          "email_cc": {
            "users": [],
            "cc_emails": {},
            "requester_groups": [],
            "cabs": [],
            "external_emails": %w[test1@gmail.com test2@gmail.com]
          }
        },
        {
          "users": [
            {
              "id": 6,
              "name": 'Requester1',
              "email": 'requester1@yopmail.com'
            }
          ],
          "cc_emails": {},
          "requester_groups": [],
          "cabs": [],
          "external_emails": [],
          "email_bcc": {
            "users": [
              {
                "id": 1,
                "name": 'Support',
                "email": 'sample@freshservice.com'
              }
            ],
            "cc_emails": {},
            "requester_groups": [],
            "cabs": [],
            "external_emails": []
          },
          "email_cc": {
            "users": [],
            "cc_emails": {},
            "requester_groups": [],
            "cabs": [],
            "external_emails": [
              'test4@gmail.com'
            ]
          }
        }
      ]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
                   ["Sent mail to <a target='_blank' href='/users/6'>Requester1</a>", 'Sent mail cc <b>test1@gmail.com</b> and <b>test2@gmail.com</b>', "Sent mail bcc <a target='_blank' href='/users/1'>Support</a>", '', "Sent mail to <a target='_blank' href='/users/6'>Requester1</a>", 'Sent mail cc <b>test4@gmail.com</b>', "Sent mail bcc <a target='_blank' href='/users/1'>Support</a>", '<b>Workflow Ends</b>'])
    ensure
    end

    it 'should transform send email_to and email_cc for copied users with multiple actions' do
      response = construct_send_email_to('ticket')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [
        {
          "users": [],
          "cc_emails": {
            "tkt_cc": [
            'raghu@yopmail.com',
            'raghu2@yopmail.com'
            ]
          },
          "requester_groups": [],
          "cabs": [],
          "external_emails": [],
          "email_bcc": {
            "users": [],
            "cc_emails": {
              "cc_emails": [
                'raghu@yopmail.com',
                'raghu2@yopmail.com',
                'raghucopied@yopmail.com'
              ]
            },
            "requester_groups": [],
            "cabs": [],
            "external_emails": []
          },
          "email_cc": {
            "users": [],
            "cc_emails": {
               "reply_cc": [
                'raghu@yopmail.com',
                'raghu2@yopmail.com',
                'raghucopied@yopmail.com'
              ]
            },
            "requester_groups": [],
            "cabs": [],
            "external_emails": %w[test1@gmail.com test2@gmail.com]
          }
        }
      ]
      transformed?(response, " executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/ticket_automators/49'>activities</a> workflow from <b>Ticket is updated </b> event",
            ['Sent mail to Users copied to the ticket - <b>raghu@yopmail.com</b> and <b>raghu2@yopmail.com</b>', 'Sent mail cc Users copied in the latest reply - <b>raghu@yopmail.com</b>, <b>raghu2@yopmail.com</b> and <b>raghucopied@yopmail.com</b>', 'Sent mail cc <b>test1@gmail.com</b> and <b>test2@gmail.com</b>', 'Sent mail bcc All copied users - <b>raghu@yopmail.com</b>, <b>raghu2@yopmail.com</b> and <b>raghucopied@yopmail.com</b>', '<b>Workflow Ends</b>'])
    ensure
    end
  end

  context 'Task status Activities' do

    before(:each) do
      create_task_custom_statuses(:ticket)
    end

    it 'should transform task update for ticket with default status' do
      response = construct_task_activity_response( { status_name: ['*', 'inprogress'], human_display_id: 'TSK-46' }, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with status as <b>In Progress</b>")
    end

    it 'should transform task update for ticket with default status based on status value when both status_name and status keys present' do
      response = construct_task_activity_response( { status_name: ['*', 'inprogress'], human_display_id: 'TSK-46', status: ['*', 2] }, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with status as <b>In Progress</b>")
    end

    it 'should transform system task update for ticket with default task status as hash' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: { id: 2, name: 'inprogress' } }.merge({'properties': { 'title': 'Task with default status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with default status (##TSK-49)</a> with status as <b>In Progress</b>", 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform system task update for ticket with default task status as key' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: 'inprogress' }.merge({'properties': { 'title': 'Task with default status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with default status (##TSK-49)</a> with status as <b>In Progress</b>", 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform task update for ticket with custom status' do
      response = construct_task_activity_response( { status_name: ['*', 'Ola enabled status'], human_display_id: 'TSK-46' }, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with status as <b>Ola enabled status</b>")
    end

    it 'should transform system task update for ticket with custom task status as key' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: 'Ola enabled status' }.merge({'properties': { 'title': 'Task with custom status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with custom status (##TSK-49)</a> with status as <b>Ola enabled status</b>", 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform system task update for ticket with custom task status as hash' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: { id: 11, name: 'Ola enabled status' } }.merge({'properties': { 'title': 'Task with custom status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with custom status (##TSK-49)</a> with status as <b>Ola enabled status</b>", 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform system task status update for ticket with (Deleted) word for soft deleted custom statuses' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: 'Ola enabled deleted status' }.merge({'properties': { 'title': 'Task with soft deleted custom status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with soft deleted custom status (##TSK-49)</a> with status as <b>Ola enabled deleted status (Deleted)</b>", 'Workflow is waiting for another event <b>1</b>'])
    end

    it 'should transform system task status update for ticket with (Deleted) word for soft deleted custom statuses when activity data is given as hash' do
      response = construct_system_ticket_response( {}, 'update', { update_task: { status: { id: 13, name: 'Ola enabled deleted status' } }.merge({'properties': { 'title': 'Task with soft deleted custom status', 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response, nil, ["updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Task with soft deleted custom status (##TSK-49)</a> with status as <b>Ola enabled deleted status (Deleted)</b>", 'Workflow is waiting for another event <b>1</b>'])
    end
  end

  context 'Auto Agent assignment using round robin' do
    it 'should transform as system activity when agent assigned through round robin' do
      response = construct_ticket_activity_response(ticket_create_changes.merge({ agent_id: [nil, @agent.id], agent_name: ['*', @agent.name] } ), 'create')
      response['data'].first['content']['system_changes'] << { changes: { assigned_to_agent: { id: @agent.id, name: @agent.name } } }
      transformed = activity_transformer.new(response).transform
      transformed[0][:sub_contents].include?("System set Agent as <a target='_blank' href='/users/#{@agent.id}'>#{@agent.name}</a> via Auto Ticket Assignment")
    end

    it 'should transform agent assigned activity' do
      response = construct_ticket_activity_response(ticket_create_changes.merge({ agent_id: [nil, @agent.id], agent_name: ['*', @agent.name] } ), 'create')
      transformed?(response, "created ticket,  set Priority as <b>Low</b>, set Source as <b>Phone</b>, set Status as <b>Open</b> and set Agent as <a target='_blank' href='/users/#{@agent.id}'>#{@agent.name}</a>")
    end

    it 'should transform system performed agent assignment through round robin' do
      response = construct_system_change_response(ticket_create_changes, 'create', { assigned_to_agent: { id: @agent.id, name: @agent.name, auto_assign: true} } )
      transformed = activity_transformer.new(response).transform
      transformed[0][:sub_contents].include?("set Agent as <a target='_blank' href='/users/#{@agent.id}'>#{@agent.name}</a> via Auto Ticket Assignment")
    end

    it 'should transform system performed agent assignment without round robin assignment' do
      response = construct_system_change_response(ticket_create_changes, 'create', { assigned_to_agent: { id: @agent.id, name: @agent.name} } )
      transformed = activity_transformer.new(response).transform
      transformed[0][:sub_contents].include?("set Agent as <a target='_blank' href='/users/#{@agent.id}'>#{@agent.name}</a>")
    end
  end

  context 'Agent assignment via assignment policy' do
    it 'should transform as system activity when agent assigned through IRP' do
      response = construct_ticket_activity_response({ agent_id: [nil, @agent.id], agent_name: ['*', @agent.name] }, 'update')
      response['data'].first['content']['system_changes'] << { changes: { assigned_to_agent: { id: @agent.id, name: @agent.name, suggested_via_route_service: true, policy_id: 1, policy_name: 'Test Policy', workspace_id: 1 } } }
      transformed = activity_transformer.new(response).transform
      transformed[0][:content].include?('Initiated agent assignment using Ticket Assignment Policies')
      transformed[0][:sub_contents].first.include?("System executed <a target='_blank' href='/ws/2/a/admin/policies-rules/ticket-assignment-policy/1/edit'>Test Policy</a> policy")
      transformed[0][:sub_contents].last.include?("set Agent as <a target='_blank' href='/users/1'>Support</a>")
    end

    it 'should transform as system activity when no agent assigned through IRP' do
      response = construct_ticket_activity_response({ agent_id: %w(none none), agent_name: %w[*c none] }, 'update')
      response['data'].first['content']['system_changes'] << { changes: { assigned_to_agent: { id: nil, name: nil, suggested_via_route_service: true, policy_id: 1, policy_name: 'Test Policy', workspace_id: 1 } } }
      transformed = activity_transformer.new(response).transform
      transformed[0][:content].include?('Initiated agent assignment using Ticket Assignment Policies')
      transformed[0][:sub_contents].first.include?("System executed <a target='_blank' href='/ws/2/a/admin/policies-rules/ticket-assignment-policy/1/edit'>Test Policy</a> policy")
      transformed[0][:sub_contents].last.include?('set Agent as <b>none</b> (No agents were available)')
    end
  end

  context 'should transform esm link' do
    it 'should transform supervisor link with workspace namespace' do

      supervisor_rule = create_supervisor_rule
      primary_ws = Workspace.primary_workspace.make_current
      supervisor_rule.workspace_id = primary_ws.display_id
      supervisor_rule.save
      response = ActivitiesLog::Transformers::TicketTransformer.new().generate_link({
        type: :rule,
        rule_type: Va::Config::SUPERVISOR_RULE,
        id: supervisor_rule.id,
        name: supervisor_rule.name,
        workspace_id: supervisor_rule.workspace_id
        })
      expect(response.include?("ws/#{primary_ws.display_id}")).to eq(true)
      supervisor_rule.destroy!

    end

    it 'should transform date and date time field data' do

      system_change = {
        'custom_fields' => [
          {
            'name' => 'Date',
            'value' => '2022-04-08T00:00:00+05:30',
            'field_type' => 'custom_date'
          },
          {
            'name' => 'Date Time',
            'value' => '13 Apr, 2022',
            'field_type' => 'custom_date_time'
          }
        ],
        'due_by' => ['2022-04-13T00:00:00+05:30', '2022-04-13T00:00:00+05:30']
      }
      response = construct_system_ticket_response({}, 'update', system_change)
      system_transformed?(response)

    end
  end

  context 'activity for assign workspace' do
    it 'should transform workspace name' do
      system_change = {'workspace' => {'id' => 3, 'name' => 'HR'}, 'group' => {'id' => 138, 'name' => 'HR - Benefits and Compensation Team'}}
      response = construct_system_ticket_response({}, 'create', system_change)
      system_transformed?(response)
    end
  end

  context 'activity for date and date time fields' do

    it 'should transform date and date time field data' do
      system_change = {
        'custom_fields' => [
          {
            'name' => 'Date',
            'value' => '2022-04-08T00:00:00+05:30',
            'field_type' => 'custom_date'
          },
          {
            'name' => 'Date Time',
            'value' => '13 Apr, 2022',
            'field_type' => 'custom_date_time'
          }
        ],
        'due_by' => ['2022-04-13T00:00:00+05:30', '2022-04-13T00:00:00+05:30']
      }
      response = construct_system_ticket_response({}, 'update', system_change)
      system_transformed?(response)
    end

    it 'should transform date and date time field data' do
      system_change = {
        'custom_fields' => [
          {
            'name' => 'Date',
            'value' => '2022-04-08T00:00:00+05:30',
            'field_type' => 'custom_date'
          },
          {
            'name' => 'Date Time',
            'value' => '13 Apr, 2022',
            'field_type' => 'custom_date_time'
          }
        ],
        'due_by' => ['2022-04-13T00:00:00+05:30', '2022-04-13T00:00:00+05:30']
      }
      response = construct_system_ticket_response({}, 'update', system_change)
      system_transformed?(response)
    end

    context 'activity for planned attributes fields' do
      it 'should transform planned dates field data' do
        system_change = {
          'planned_start_date' => '2022-04-13T00:00:00+05:30',
          'planned_end_date' => '2022-04-15T00:00:00+05:30'
        }
        response = construct_system_ticket_response({}, 'update', system_change)
        system_transformed?(response)
      end

      it 'should transform planned effort field data' do
        system_change = {
          'planned_effort' => '3h'
        }
        response = construct_system_ticket_response({}, 'update', system_change)
        system_transformed?(response)
      end
    end
  end

  context 'Impacted Service' do

    context 'with SA' do
      before_all do
        @account.features.service_awareness.create
      end

      it 'should transform when an Impacted Service is added to a ticket' do
        response = construct_ticket_activity_response(impct_service_added_to_ticket, 'update')
        transformed?(response, "associated Impacted Service <a target='_blank' href='/a/services/1'>Business service</a>")
      end

      it 'should transform when an Impacted Service is removed from a ticket' do
        response = construct_ticket_activity_response(impct_service_removed_from_ticket, 'update')
        transformed?(response, "dissociated Impacted Service <a target='_blank' href='/a/services/1'>Business service</a>")
      end
    end

    context 'without SA' do
      before_all do
        @account.features.service_awareness.destroy
      end

      it 'should transform when an Impacted Service is added to a ticket' do
        response = construct_ticket_activity_response(impct_service_added_to_ticket, 'update')
        transformed?(response, "associated Impacted Service <a target='_blank' href='/cmdb/items/1'>Business service</a>")
      end

      it 'should transform when an Impacted Service is removed from a ticket' do
        response = construct_ticket_activity_response(impct_service_removed_from_ticket, 'update')
        transformed?(response, "dissociated Impacted Service <a target='_blank' href='/cmdb/items/1'>Business service</a>")
      end
    end
  end

  context 'Non-Impacted Service' do

    it 'should transform when a Non-Impacted Service is added to a ticket' do
      response = construct_ticket_activity_response(non_impct_service_added_to_ticket, 'update')
      transformed?(response, "associated Asset <a target='_blank' href='/cmdb/items/1'>Business service</a>")
    end

  end

  context 'ITAM associations' do
    include_examples 'ITAM associations', :ticket
  end

  context 'Webhook activities' do
    it 'should return system changes' do
      system_activity = {}
      activity = { actor: { type: 14 }, content: { system_changes: { id: 12, name: :test, workspace_id: 2, webhook_v2_properties: { action_node_label: :test_webhook, webhook_result: 'success', webhook_retry_interval: -1, attempt_no: 0 }}}}
      result = ActivitiesLog::Transformers::TicketTransformer.new.generate_webhook_v2_activity(activity, system_activity)
      expect(result[:content]).to eq("executed webhook in <a target='_blank' href='/ws/2/admin/ticket_automators/12'>test</a> workflow. Node name - test_webhook. Result - Success")
      result = ActivitiesLog::Transformers::TicketTransformer.new.generate_webhook_v2_activity(activity, system_activity, '/ws/3/admin/ticket_automators/12')
      expect(result[:content]).to eq('executed webhook in /ws/3/admin/ticket_automators/12 workflow. Node name - test_webhook. Result - Success')
    end
  end

  context 'requested item addition' do
    it 'should show SLA changed activity for requested item addition' do
      activity = {
        'actor' => {'id' => Faker::Number.number(digits: 4), 'name' => Faker::Lorem.characters(number: 10), 'type' => 0},
        'timestamp' => 1681134741108,
        'object' => {
          'type' => 'ticket', 'id' => Faker::Number.number(digits: 4)},
        'account_id' => Faker::Number.number(digits: 4),
        'content' => {
          'actor_name' => Faker::Lorem.characters(number: 10),
          'changes' => {
            'due_by' => ['*', DateTime.now.to_s],
            'sla_policy' => {
              'id' => Faker::Number.number(digits: 4), 'name' => Faker::Lorem.characters(number: 10), 'workspace_id' => nil}},
          'system_changes' => []},
        'action' => 'ticket_update'}.with_indifferent_access
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new

      res = test_instance.ticket('update', activity)

      expect(res).to be_present
      expect(res[:content]).to be_present
    end
  end

  context 'ESM ticket activity' do
    it 'should transform group update' do

      system_change = {group: { id: 138, name: 'HR - Benefits and Compensation Team', workspace_id: 2}}
      response = construct_system_ticket_response({}, 'update', system_change)
      response['data'][0]['content']['system_changes'] = response['data'][0]['content']['system_changes'].merge({workspace_id: 2})
      system_transformed?(response)
    end

    it 'should transform group update with invalid record' do

      system_change = {group: { id: 0, name: 'HR - Benefits and Compensation Team', workspace_id: 2}}
      response = construct_system_ticket_response({}, 'update', system_change)
      response['data'][0]['content']['system_changes'] = response['data'][0]['content']['system_changes'].merge({workspace_id: 2})
      system_transformed?(response)
    end

    it 'should transform department update' do

      system_change = {department: { id: 1, name: 'IT department', workspace_id: 2}}
      response = construct_system_ticket_response({}, 'update', system_change)
      response['data'][0]['content']['system_changes'] = response['data'][0]['content']['system_changes'].merge({workspace_id: 2})
      system_transformed?(response)
    end

    context 'department changes with workspace_id' do
      let(:department_id) { 123 }
      let(:department_name) { 'IT Department' }
      let(:itsm_workspace_id) { 2 }
      let(:msp_workspace_id) { 456 }

      context 'in ITSM mode' do
        it 'should transform department update with workspace_id' do
          changes = {
            department_name: ['Customer Support', department_name],
            department_id: [10, department_id],
            workspace_id: [itsm_workspace_id, itsm_workspace_id]
          }
          response = construct_ticket_activity_response(changes, 'update')
          transformed = activity_transformer.new(response).transform
          expect(transformed[0][:content]).to include("/itil/departments/#{department_id}")
          expect(transformed[0][:content]).to include(department_name)
        end
      end

      context 'in MSP mode', account_mode: :msp do
        it 'should transform department update with MSP client URL' do
          changes = {
            department_name: ['Customer Support', department_name],
            department_id: [10, department_id],
            workspace_id: [msp_workspace_id, msp_workspace_id]
          }
          response = construct_ticket_activity_response(changes, 'update')
          transformed = activity_transformer.new(response).transform
          expect(transformed[0][:content]).to include("/a/clients/#{msp_workspace_id}?current_tab=departments&selected_item=#{department_id}")
          expect(transformed[0][:content]).to include(department_name)
        end

        it 'should fallback to ITSM URL when workspace_id is not present' do
          changes = {
            department_name: ['Customer Support', department_name],
            department_id: [10, department_id]
          }
          response = construct_ticket_activity_response(changes, 'update')
          transformed = activity_transformer.new(response).transform
          expect(transformed[0][:content]).to include("/itil/departments/#{department_id}")
          expect(transformed[0][:content]).to include(department_name)
        end
      end
    end

    context 'agent group changes with workspace_id' do
      let(:group_id) { 123 }
      let(:group_name) { 'IT Team' }
      let(:itsm_workspace_id) { 2 }
      let(:msp_workspace_id) { 456 }

      context 'in ITSM mode' do
        it 'should transform agent group update with workspace_id' do
          system_change = {group: { id: group_id, name: group_name, workspace_id: itsm_workspace_id}}
          response = construct_system_ticket_response({}, 'update', system_change)
          transformed = activity_transformer.new(response).transform
          expect(transformed[0][:sub_contents].to_s).to include("/ws/#{itsm_workspace_id}/admin/agent_groups/#{group_id}")
          expect(transformed[0][:sub_contents].to_s).to include(group_name)
        end
      end

      context 'in MSP mode', account_mode: :msp do
        it 'should transform agent group update with global workspace' do
          system_change = {group: { id: group_id, name: group_name, workspace_id: msp_workspace_id}}
          response = construct_system_ticket_response({}, 'update', system_change)
          transformed = activity_transformer.new(response).transform
          expect(transformed[0][:sub_contents].to_s).to include("/ws/#{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}/admin/agent_groups/#{group_id}")
          expect(transformed[0][:sub_contents].to_s).to include(group_name)
        end
      end
    end

    it 'should transform generated document reply of the ticket' do
      response = construct_ticket_note_activity_response(document_generation_changes, 'create')
      transformed?(response, 'Generated the document and sent  to  <b>docgenerateto@yopmail.com</b> cc to  <b>docgeneratecc@yopmail.com</b> bcc to  <b>docgeneratebcc@yopmail.com</b>')
    end

    it 'should transform ticket update with generate_document properties' do
      content = {content: {changes: generate_document_changes}}
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      result = test_instance.ticket('update', content)
      expect(result[:content]).to eq('Failed to generate the document <b>test</b> because 1 or more mandatory fields were not filled')
    end
  end

  context 'watcher' do
    it 'should verify add watcher flow for system activity' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      current_event_name = Faker::Name.name
      content = {
        actor: { id: 0, name: Faker::Name.name, type: Va::Config::PROBLEM_WORKFLOW }, timestamp: Time.now.to_i,
        object: { type: 'problem', id: 47 },
        account_id: '1234457957500',
        content: {
          changes: {},
          actor_name: Faker::Name.name,
          system_changes: {
            name: Faker::Name.name,
            changes: { add_watcher: [ { id: watcher_id, name: watcher_name }] },
            id: 19,
            properties: { current_event_name: current_event_name },
            workspace_id: 2
          }
        },
        action: 'problem_update'
      }
      test_instance = ActivitiesLog::Transformers::TicketTransformer.new
      response = test_instance.parse_system_activity(content)
      expect(response[:sub_contents][0]).to be_eql("added watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end
  end

  describe 'email communication activities' do
    let(:agent) { add_test_agent }
    let(:requester) { add_new_user(@account) }
    let(:notifiers) do
      notifiers = []
      notifiers << {
        id: agent.id,
        type: {
          id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent'],
          name: 'agent'
        }
      }
      notifiers << {
        id: requester.id,
        type: {
          id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester'],
          name: 'requester'
        }
      }
      notifiers
		end

    let(:communication) { FactoryBot.create(:communication, account: @account, object_id: @account.tickets.first.display_id) }

		context 'when MI feature is present' do
			before do
				unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(EmailDelivery, anything)
            allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
            @account.features.major_incident.create
          end
				end
			end

			after { @account.features.major_incident.destroy }

			context 'when email communication exists' do
        context 'when 2 or less notifiers are present' do
          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to #{agent.name}, #{requester.name}")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when email subject has more than 50 characters' do
          it 'should transform email communication create activity with truncated email subject' do
            subject = Faker::Lorem.characters(number: 255)
            response = construct_email_communication_create(notifiers: notifiers, subject: subject, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>#{subject.truncate(50, separator: ' ')}</a> to #{agent.name}, #{requester.name}")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when more than 2 notifiers are present' do
          it 'should transform email communication create activity' do
            third_agent = add_test_agent
            notifiers << {
              id: third_agent.id,
              type: {
                id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent'],
                name: 'agent'
              }
            }
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to #{agent.name}, #{requester.name} & 1 more")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when free text email notifier is present' do
          it 'should transform email communication create activity' do
            email = Faker::Internet.email
            notifiers = [{
                           address: email,
                           type: {
                             id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'],
                             name: 'email'
                           }
                         }]
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to #{email}")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when user is forgotten' do
          let(:notifiers) do
            requester.make_customer(via_forgot: true)
            requester.forget(agent: true)
            [{
               id: requester.id,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester'],
                 name: 'requester'
               }
             }]
          end

          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to Forgotten User")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when user does not exist' do
          let(:notifiers) do
            [{
               id: Faker::Number.number(digits: 8).to_i,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester'],
                 name: 'requester'
               }
             }]
          end

          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to Forgotten User")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when agent group notifier is present' do
          let(:agent_group) { create_group(@account) }
          let(:notifiers) do
            [{
               id: agent_group.id,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group'],
                 name: 'agent_group'
               }
             }]
          end

          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to #{agent_group.name}")
            actor_transformed?(response, @agent.name)
          end
				end

				context 'when deleted agent group is present as notifier' do
          let(:notifiers) do
            [{
               id: Faker::Number.number(digits: 3).to_i,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['agent_group'],
                 name: 'agent_group'
               }
             }]
          end

					it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to Forgotten Group")
            actor_transformed?(response, @agent.name)
          end
				end

        context 'when deleted agent group is present as notifier' do
          let(:notifiers) do
            [{
               id: Faker::Number.number(digits: 3).to_i,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'],
                 name: 'requester_group'
               }
             }]
          end

          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to Forgotten Group")
            actor_transformed?(response, @agent.name)
          end
        end

        context 'when requester group notifier is present' do
          let(:requester_group) { create_requester_group(@account) }
          let(:notifiers) do
            [{
               id: requester_group.id,
               type: {
                 id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'],
                 name: 'requester_group'
               }
             }]
          end

          it 'should transform email communication create activity' do
            response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
            transformed?(response, "sent an email communication <a data-activity-transition-type='email_communications' data-activity-transition-id='#{communication.id}'>Major incident in payment service.</a> to #{requester_group.name}")
            actor_transformed?(response, @agent.name)
          end
        end
			end

			context 'when email communication does not exist' do
        let(:requester_group) { create_requester_group(@account) }
        let(:notifiers) do
          [{
             id: requester_group.id,
             type: {
               id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'],
               name: 'requester_group'
             }
           }]
				end

        it 'should transform email communication create activity as plain text' do
          response = construct_email_communication_create(notifiers: notifiers)
          transformed?(response, "sent an email communication Major incident in payment service. to #{requester_group.name}")
          actor_transformed?(response, @agent.name)
        end
      end
		end

		context 'when MI feature is absent' do
			it 'should transform email communication create activity as plain text' do
        @account.features.major_incident.destroy
        response = construct_email_communication_create(notifiers: notifiers, communication_id: communication.id)
        transformed?(response, "sent an email communication Major incident in payment service. to #{agent.name}, #{requester.name}")
        actor_transformed?(response, @agent.name)
      end
		end

    context 'when transformed content in blank' do
      let(:requester_group) { create_requester_group(@account) }
      let(:notifiers) do
        [{
           id: requester_group.id,
           type: {
             id: Communication::Constants::NOTIFIER_TYPES_BY_NAME['requester_group'],
             name: 'requester_group'
           }
         }]
      end

      before do
        allow_any_instance_of(Communication::ActivityTransformer).to receive(:communications_activity_transformer).and_return({ content: '' })
      end

      it 'should not transform email communication create activity' do
        response = construct_email_communication_create(notifiers: notifiers)
        expect(ActivitiesLog::Transformers::TicketTransformer.new(response).transform).to be_empty
      end
    end
  end

  describe 'zoom activities' do
    it 'should transform zoom create activity' do
      response = construct_zoom_create
      meeting_id = response['data'][0]['content'][:properties][:channel_communications][0][:meta_info][:meeting_id]
      transformed?(response, "created a zoom meeting (meeting ID: #{meeting_id})")
      actor_transformed?(response, @agent.name)
    end

    it 'should transform zoom meeting started activity' do
      response = construct_zoom_update('started')
      meeting_id = response['data'][0]['content'][:properties][:channel_communications][0][:meta_info][:meeting_id]
      transformed?(response, "Zoom meeting (meeting ID: #{meeting_id}) has started")
      actor_transformed?(response, @agent.name)
    end

    it 'should transform zoom meeting ended activity' do
      response = construct_zoom_update('ended')
      meeting_id = response['data'][0]['content'][:properties][:channel_communications][0][:meta_info][:meeting_id]
      transformed?(response, "Zoom meeting (meeting ID: #{meeting_id}) has ended")
      actor_transformed?(response, @agent.name)
    end
  end

  describe 'post incident report' do
    context 'when MI feature is present' do
      before do
        unless @account.features.major_incident?
          Sidekiq::Testing.inline! do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(EmailDelivery, anything)
            allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
            @account.features.major_incident.create
          end
        end
      end

      after { @account.features.major_incident.destroy }

      context 'when pir is present' do
        it 'should transform create activity' do
          allow(CloudAdapter::Storage).to receive(:store)
          allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
          pir = FactoryBot.create(:post_incident_report, ticket_id: create_ticket.id, updated_by: @agent.id, workspace_id: create_ticket.workspace_id)
          response = construct_pir_create(display_id: pir.display_id)
          ticket_display_id = response['data'][0]['content'][:event_info][:ticket_display_id]
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Created <a target='_blank' href='/a/tickets/#{ticket_display_id}/post-incident-report'>#{subject}(#PIR-#{display_id})</a>")
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when pir is not present' do
        it 'should transform create activity as plain text' do
          response = construct_pir_create
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Created #{subject}(#PIR-#{display_id})")
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when pir subject is more than 50 characters' do
        it 'should transform create activity with subject truncated to 50 characters' do
          subject = Faker::Lorem.characters(number: 255)
          response = construct_pir_create(subject: subject)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Created #{subject.truncate(50, separator: ' ')}(#PIR-#{display_id})")
          actor_transformed?(response, @agent.name)
        end
      end

      it 'should transform destroy activity' do
        response = construct_pir_destroy
        display_id = response['data'][0]['content'][:properties][:display_id]
        subject = response['data'][0]['content'][:properties][:subject]
        transformed?(response, "Deleted #{subject}(#PIR-#{display_id})", nil)
        actor_transformed?(response, @agent.name)
      end

      context 'when pir subject is more than 50 characters' do
        it 'should transform destroy activity with subject truncated to 50 characters' do
          subject = Faker::Lorem.characters(number: 255)
          response = construct_pir_destroy(subject: subject)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Deleted #{subject.truncate(50, separator: ' ')}(#PIR-#{display_id})")
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when pir is present' do
        it 'should transform any update other than status change activity' do
          allow(CloudAdapter::Storage).to receive(:store)
          allow(CloudAdapter::Storage).to receive(:read).and_return({ 'msg': '<p>Hello World</p>' }.to_json)
          pir = FactoryBot.create(:post_incident_report, ticket_id: create_ticket.id, updated_by: @agent.id, workspace_id: create_ticket.workspace_id)
          response = construct_pir_update(display_id: pir.display_id)
          ticket_display_id = response['data'][0]['content'][:event_info][:ticket_display_id]
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Updated <a target='_blank' href='/a/tickets/#{ticket_display_id}/post-incident-report'>#{subject}(#PIR-#{display_id})</a>")
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when pir is not present' do
        it 'should transform status update activity' do
          response = construct_pir_update(state_change: true)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['Set status to In review', 'PIR subject updated']
          transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end

        it 'should transform subject update activity' do
          response = construct_pir_update(state_change: false, subject_change: true)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['PIR subject updated']
          transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end

        it 'should transform approval status update activity' do
          response = construct_pir_update(state_change: false, subject_change: false, approval_status_change: true)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['Set approval_status to Approved']
          transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end

        it 'should transform combined status and approval status update activity' do
          response = construct_pir_update(state_change: true, subject_change: false, approval_status_change: true)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['Set status to In review', 'Set approval_status to Approved']
          transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end

        it 'should transform any update other than status change activity as plain text' do
          response = construct_pir_update
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['PIR subject updated']
          transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when pir subject is more than 50 characters' do
        it 'should transform any update other than status change activity with subject truncated to 50 characters' do
          subject = Faker::Lorem.characters(number: 255)
          response = construct_pir_update(subject: subject)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          sub_contents = ['PIR subject updated']
          transformed?(response, "Updated #{subject.truncate(50, separator: ' ')}(#PIR-#{display_id})", sub_contents)
          actor_transformed?(response, @agent.name)
        end
      end

      context 'when transformed content in blank' do
        before do
          allow_any_instance_of(Ticket::PostIncidentReport::ActivityTransformer).to receive(:post_incident_report_activity_transformer).and_return({ content: '' })
        end

        it 'should not transform create activity' do
          response = construct_pir_create
          expect(ActivitiesLog::Transformers::TicketTransformer.new(response).transform).to be_empty
        end
      end

      context 'when activity is performed by system user' do
        it 'should transform destroy activity' do
          response = construct_pir_destroy(actor: system_actor)
          display_id = response['data'][0]['content'][:properties][:display_id]
          subject = response['data'][0]['content'][:properties][:subject]
          transformed?(response, "Deleted #{subject}(#PIR-#{display_id})", nil)
          actor_transformed?(response, 'System')
        end
      end
    end

    context 'when MI feature is absent' do
      before_all { @account.features.major_incident.destroy }

      it 'should transform create activity' do
        response = construct_pir_create
        display_id = response['data'][0]['content'][:properties][:display_id]
        subject = response['data'][0]['content'][:properties][:subject]
        transformed?(response, "Created #{subject}(#PIR-#{display_id})")
        actor_transformed?(response, @agent.name)
      end

      it 'should transform any update other than status change activity as plain text' do
        response = construct_pir_update
        display_id = response['data'][0]['content'][:properties][:display_id]
        subject = response['data'][0]['content'][:properties][:subject]
        sub_contents = ['PIR subject updated']
        transformed?(response, "Updated #{subject}(#PIR-#{display_id})", sub_contents)
        actor_transformed?(response, @agent.name)
      end
    end

    context 'Request for field in activities' do
      it 'should transform any update on request for field in SR' do
        request_for_field_changes = {
          "requested_for_name": %w[Jack Test],
          "requested_for_id": [10, 12]
        }
        response = construct_ticket_activity_response(request_for_field_changes, 'update')
        transformed?(response, " Requested for <a target='_blank' href='/users/12'>Test</a>")
      end

      it 'should transform when create new service request' do
        request_for_field_changes = {
          "requested_for_name": %w[Jack Test],
          "requested_for_id": [10, 12]
        }
        response = construct_ticket_activity_response(request_for_field_changes, 'create')
        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, {api_v2: true, private_api: true}).transform
        content = transformed[0][:content]
        expect(content).to include("created ticket<br>Requested for <a target='_blank' href='/users/12'>Test</a><br><br>")
      end

      it 'should transform for public api' do
        request_for_field_changes = {
          "requested_for_name": %w[Jack Test],
          "requested_for_id": [10, 12]
        }
        response = construct_ticket_activity_response(request_for_field_changes, 'create')
        transformed = ActivitiesLog::Transformers::TicketTransformer.new(response, {api_v2: false, private_api: false}).transform
        content = transformed[0][:content]
        expect(content).to include("created ticket, Requested for <a target='_blank' href='/users/12'>Test</a>,")
      end

      it 'should transform when create new incident' do
        content = {actor: {id: 6, name: 'iphone', type: 0}, timestamp: 1701496278812, object: {type: 'ticket', id: 84}, account_id: '8888888888888888', content: {actor_name: 'iphone', changes: {status_name: [nil, 'Open'], priority: [nil, 1], source: [0, 3], department_name: ['none', 'Customer Support'], status: [1, 2], type_name: [nil, 'Incident'], department_id: [nil, 10]}, system_changes: []}, action: 'ticket_create'}.deep_symbolize_keys
        test_instance = ActivitiesLog::Transformers::TicketTransformer.new
        result = test_instance.ticket('create', content)
        expect(result[:content]).to eq("created ticket,  set Status as <b>Open</b>, set Department as <a target='_blank' href='/itil/departments/10'>Customer Support</a> and set Type as <b>Incident</b>")
      end

      it 'should transform when create new incident with no content' do # It is for code coverage.
        content = {content: {changes: {}}}
        test_instance = ActivitiesLog::Transformers::TicketTransformer.new
        result = test_instance.ticket('create', content)
        expect(result[:content]).to eq('created ticket')
      end
    end
  end

  describe 'Task Sequencing Cases' do
    context 'Enable/Disable Dependency Cases' do
      it 'Enable tasks dependency with completed tasks mode' do
        response = construct_ticket_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 2})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_completed_mode')])
      end

      it 'Enable tasks dependency with default mode' do
        response = construct_ticket_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 1})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_default_mode')])
      end

      it 'Disable tasks dependency' do
        response = construct_ticket_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 0, 'tasks_dependency_mode' => 0})
        transformed?(response, I18n.t('activities_log.task.no_dependency'))
      end
    end

    context '#Activities for dependent/non-dependent tasks' do
      it 'Create a task between 2 tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update status of a task - with dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task between 2 tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update stack_rank of a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Update a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({notify_before: [900, 0]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>task title (#TSK-49)</a> with notify before as <b>Never</b>")
      end

      it 'Delete a task between 2 tasks - Dependency Disabled' do
        response = construct_task_activity_response({deleted: [false, true]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>', ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Delete a task between 2 tasks - Dependency Enabled' do
        response = construct_task_activity_response({deleted: [false, true]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>', ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Activity should be skipped for dependent task' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: true, has_dependent_tasks: false})
        result = ActivitiesLog::Transformers::TicketTransformer.new(response).transform
        expect(result).to be_empty
      end

      it 'Update task with system changes - Task Sequencing Flag enabled' do
        response = construct_system_ticket_response({}, 'update', {update_task: {properties: {title: 'Test task 1', display_id: 'TSK-72'}, is_dependent_task: false, has_dependent_tasks: true}})
        system_transformed?(response, '', ['Statuses of subsequent task(s) have been updated', 'Workflow is waiting for another event <b>1</b>'])
      end

      it 'Create task with system changes - Task Sequencing Flag enabled' do
        response = construct_system_ticket_response({}, 'update', {add_task: [{title: 'Test task 1', display_id: 'TSK-72', stack_rank: 1}]})
        system_transformed?(response, '', ["added a task <a target='_blank' href='/a/tickets/1?current_tab=tasks'>Test task 1 (#TSK-72)</a> with stack rank as <b>1</b>", 'Workflow is waiting for another event <b>1</b>'])
      end
    end
  end

  context 'approvals' do
    it 'should transform approval create for ticket' do
      response = construct_approval_activity_response(approval_changes, 'create')
      transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/2'>John</a>")
    end

    it 'should transform approval update for ticket - approved status' do
      response = construct_approval_activity_response(approval_changes, 'update')
      transformed?(response, "has approved the request sent to <a target='_blank' href='/users/2'>John</a>")

      response = construct_approval_activity_response(approval_changes(state: 'Rejected'), 'update')
      transformed?(response, "has rejected the approval request sent to <a target='_blank' href='/users/2'>John</a>")

      response = construct_approval_activity_response(approval_changes(state: 'Requested'), 'update')
      transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/2'>John</a>")

      response = construct_approval_activity_response(approval_changes(state: 'Cancelled'), 'update')
      transformed?(response, "has cancelled the request sent to <a target='_blank' href='/users/2'>John</a>")

      response = construct_approval_activity_response(approval_changes(state: 'Cancelled'), 'update')
      transformed?(response, "has cancelled the request sent to <a target='_blank' href='/users/2'>John</a>")

      response = construct_approval_activity_response(approval_changes(state: 'Peer Responded'), 'update')
      result = activity_transformer.new(response).transform
      expect(result).to be_blank
    end

    it 'should transform approval update for ticket - approved status by delegatee' do
      changes = approval_changes
      changes[:delegatee] = { id: 1, name: 'Andrea' }
      response = construct_approval_activity_response(changes, 'update')
      transformed?(response, "has approved the request sent to <a target='_blank' href='/users/2'>John</a> as delegatee")
    end

    context 'delegatee content based on actor vs member_id comparison' do
      it 'should show delegatee content when actor id differs from member_id' do
        changes = approval_changes(state: 'Approved')
        changes[:delegatee] = { id: 1, name: 'Delegatee User' }
        response = construct_approval_activity_response(changes, 'update')
        response['data'][0]['actor']['id'] = 999 # Different from member_id[1] which is 2
        transformed?(response, "has approved the request sent to <a target='_blank' href='/users/2'>John</a> as delegatee")
      end

      it 'should not show delegatee content when actor id matches member_id' do
        changes = approval_changes(state: 'Approved')
        changes[:delegatee] = { id: 1, name: 'Delegatee User' }
        response = construct_approval_activity_response(changes, 'update')
        response['data'][0]['actor']['id'] = 2 # Same as member_id[1]
        transformed?(response, "has approved the request sent to <a target='_blank' href='/users/2'>John</a>")
      end

      it 'should show delegatee content for rejected status when actor id differs from member_id' do
        changes = approval_changes(state: 'Rejected')
        changes[:delegatee] = { id: 1, name: 'Delegatee User' }
        response = construct_approval_activity_response(changes, 'update')
        response['data'][0]['actor']['id'] = 999 # Different from member_id[1] which is 2
        transformed?(response, "has rejected the approval request sent to <a target='_blank' href='/users/2'>John</a> as delegatee")
      end

      it 'should not show delegatee content for rejected status when actor id matches member_id' do
        changes = approval_changes(state: 'Rejected')
        changes[:delegatee] = { id: 1, name: 'Delegatee User' }
        response = construct_approval_activity_response(changes, 'update')
        response['data'][0]['actor']['id'] = 2 # Same as member_id[1]
        transformed?(response, "has rejected the approval request sent to <a target='_blank' href='/users/2'>John</a>")
      end
    end

    context 'parallel approvals flag enabled' do
      before do
        @account.enable_er_wf_approval_group_ui_migration!
        @account.enable_parallel_approvals!
      end

      context 'approval_create' do
        it 'should discard approval create for ticket' do
          response = construct_approval_activity_response(approval_changes, 'create', approvals_version: 1)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should transform approval create for ticket when approvals_version is 0 in misc_changes' do
          response = construct_approval_activity_response(approval_changes(state: 'Requested'), 'create', approvals_version: 0)
          transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/2'>John</a>")
        end
      end

      context 'approval_update' do
        it 'should transform approval update for ticket on remainder', testID: '61721564' do
          response = construct_approval_activity_response({ remainder: true, member_id: [1, 2], member_name: %w[Andrea John] }, 'update', approvals_version: 1)
          transformed?(response, "sent reminder for approval to <b><a target='_blank' href='/users/2'>John</a></b>, as part of the approval group <b>test approval set</b>")
        end

        it 'should transform approval update for ticket on approval', testID: '61721572' do
          response = construct_approval_activity_response(approval_changes(state: 'Approved'), 'update', approvals_version: 1)
          transformed?(response, 'approved the request as part of the approval group <b>test approval set</b>')
        end

        it 'should transform approval update for ticket on approval with delegatee', testID: '61721572' do
          changes = approval_changes(state: 'Approved')
          changes[:delegatee] = { id: 1, name: 'John' }
          response = construct_approval_activity_response(changes, 'update', approvals_version: 1)
          transformed?(response, "approved the request on behalf of <a target='_blank' href='/users/2'>John</a> as part of the approval group <b>test approval set</b>")
        end

        it 'should transform approval update for ticket on rejection', testID: '61721573' do
          response = construct_approval_activity_response(approval_changes(state: 'Rejected'), 'update', approvals_version: 1)
          transformed?(response, 'rejected the request as part of the approval group <b>test approval set</b>')
        end

        it 'should discard approval update for ticket on re-request' do
          response = construct_approval_activity_response(approval_changes(state: 'Requested'), 'update', approvals_version: 1)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end

      context 'approval_set_create' do
        it 'should transform approval set create for ticket' do
          response = construct_approval_set_activity_response(approval_set_changes, 'create', approvals_version: 1)
          transformed?(response, 'Added the approval group "test approval set" with the rule as Everyone', ["Added approvers <b><a target='_blank' href='/users/1'>John</a></b>"])
        end

        it 'should discard approval set create for ticket when approvals_version is 0 in misc_changes' do
          response = construct_approval_set_activity_response(approval_set_changes, 'create', approvals_version: 0)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end

      context 'approval_set_update' do
        it 'should transform approval set update for ticket on adding approvers and editing name and type', testID: %w(61721567 61721568 61721569) do
          response = construct_approval_set_activity_response(approval_set_changes, 'update', approvals_version: 1)
          transformed?(response, 'Updated the approval group "test approval set"',
            ['Set rule as <b>Everyone</b>', 'Modified name from <b>test approval set 1</b> to <b>test approval set</b>', "Added approvers <b><a target='_blank' href='/users/1'>John</a></b>"])
        end

        it 'should transform approval set update for ticket on cancelling approval group', testID: '61721574' do
          response = construct_approval_set_activity_response(approval_set_changes(status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]), 'update', approvals_version: 1)
          transformed?(response, 'Canceled the approval group "<b>test approval set</b>"', ["Canceled the approval for <b><a target='_blank' href='/users/1'>John</a></b> in the group"])
        end

        it 'should discard approval set update for ticket when approvals_version is 0 in misc_changes' do
          response = construct_approval_set_activity_response(approval_set_changes, 'update', approvals_version: 0)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end

      context 'approval_chain_update' do
        it 'should transform approval chain update for ticket on changing config_type' do
          response = construct_approval_chain_activity_response
          transformed?(response, 'Updated the approval chain rule as All groups approve')
        end

        it 'should discard approval chain update for ticket when approvals_version is 0 in misc_changes' do
          response = construct_approval_chain_activity_response(config_type: 1, approvals_version: 0)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end
    end
  end

  it 'should show activities for set_requester and set_request_for workflow actions' do
    activity =
      {actor: {id: 0, name: Faker::Lorem.characters(number: 10), type: 14},
       timestamp: 1747325401792,
       object: {type: 'ticket', id: Faker::Number.number(digits: 5)},
       account_id: @account.id.to_s,
       content:
        {changes: {requested_for: {id: Faker::Number.number(digits: 5),
          name: Faker::Lorem.characters(number: 10), old_id: 1, old_name: Faker::Lorem.characters(number: 10)}},
         actor_name: 'Ticket Workflow',
         system_changes:
          {name: Faker::Lorem.characters(number: 10),
           changes:
            {
              set_requester:
                [{id: Faker::Number.number(digits: 5), name: Faker::Lorem.characters(number: 10), status: true},
                 {status: false, reason: 'user_not_found'}],
              set_request_for:
                [{id: Faker::Number.number(digits: 5), name: Faker::Lorem.characters(number: 10), status: true},
                 {status: false, reason: 'user_not_found'}]
            },
           id: Faker::Number.number(digits: 5),
           properties: {current_event_name: Faker::Lorem.characters(number: 10)},
           workspace_id: 2}},
       action: 'ticket_update'}
    test_instance = ActivitiesLog::Transformers::TicketTransformer.new
    result = test_instance.safe_send(:parse_system_activity, activity)
    expect((result[:sub_contents] || []).size >= 4).to be_truthy

    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    result = test_instance.safe_send(:parse_system_activity, activity)
    expect((result[:sub_contents] || []).size >= 4).to be_truthy
  end

  context 'invalid status' do
    it 'notification log update with invalid status should not transform' do
      response = construct_ocs_notification_log_update_invalid_status(Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_NAME')[:email])
      result = activity_transformer.new(response).transform
      expect(result).to be_blank
    end
  end

  describe 'MSP strategy cases' do
    before do
      allow(Workspace).to(receive(:multi_workspace_mode?).and_return(true))
      allow_any_instance_of(Account).to receive(:global_workspace_from_cache).and_return(@account)
    end
    context 'when account is in MSP mode', account_mode: :msp do
      context 'when ticket is created' do
        it 'returns workspace as client in activity' do
          response = construct_ticket_activity_response(ticket_create_changes, 'create')
          transformed?(response, 'created ticket,  set Client as <b>IT</b>, set Priority as <b>Low</b>, set Source as <b>Phone</b> and set Status as <b>Open</b>')
        end
      end
    end
  end

  context 'update_approval_chain rule' do
    it 'updated successfully' do
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Ticket Workflow', 'type' => 16}, 'timestamp' => 1744288310087, 'object' => {'type' => 'ticket', 'id' => 4}, 'account_id' => '1620000186', 'content' => {'changes' => {}, 'actor_name' => 'Ticket Workflow', 'system_changes' => {'name' => 'ticket-created', 'changes' => {'update_approval_chain_config' => [{'modified' => true, 'config_type' => 2}]}, 'id' => 8612, 'properties' => {'current_event_name' => 'Ticket is created '}, 'workspace_id' => 2}}, 'action' => 'ticket_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(['Set rule for approval chain as <b>Any group approves</b>'])
    end
  end

  context 'JourneyRequest association activities' do
    let(:test_instance) { ActivitiesLog::Transformers::TicketTransformer.new }
    let(:journey_request_id) { 123 }
    let(:journey_request_name) { 'Test Journey Request' }

    before do
      allow(test_instance).to receive(:generate_link).and_call_original
    end

    context 'when JourneyRequest is attached' do
      it 'should delegate to JourneyRequestActivityService for attached activity' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: journey_request_id, name: journey_request_name, type: 'JourneyRequest' },
          :attached,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('associated the Journey Request')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              attached: {
                id: journey_request_id,
                name: journey_request_name,
                type: 'JourneyRequest'
              }
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('associated the Journey Request')
      end

      it 'should delegate to JourneyRequestActivityService for attached activity with ID -1' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: -1, name: journey_request_name, type: 'JourneyRequest' },
          :attached,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('associated the Journey Request')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              attached: {
                id: -1,
                name: journey_request_name,
                type: 'JourneyRequest'
              }
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('associated the Journey Request')
      end
    end

    context 'when JourneyRequest is detached' do
      it 'should delegate to JourneyRequestActivityService for detached activity' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: journey_request_id, name: journey_request_name, type: 'JourneyRequest' },
          :detached,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('detached ticket from journey')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              detached: {
                id: journey_request_id,
                name: journey_request_name,
                type: 'JourneyRequest'
              }
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('detached ticket from journey')
      end

      it 'should delegate to JourneyRequestActivityService for detached activity with ID -1' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: -1, name: journey_request_name, type: 'JourneyRequest' },
          :detached,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('detached ticket from journey')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              detached: {
                id: -1,
                name: journey_request_name,
                type: 'JourneyRequest'
              }
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('detached ticket from journey')
      end
    end

    context 'when JourneyRequest is attached via attached_association' do
      it 'should delegate to JourneyRequestActivityService for attached_association activity' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: journey_request_id, name: journey_request_name, type: 'JourneyRequest' },
          :attached_association,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('associated the Journey Request')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              attached_association: [{
                id: journey_request_id,
                name: journey_request_name,
                type: 'JourneyRequest'
              }]
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('associated the Journey Request')
      end

      it 'should delegate to JourneyRequestActivityService for attached_association activity with ID -1' do
        service_double = double('JourneyRequestActivityService')
        expect(ActivitiesLog::Services::JourneyRequestActivityService).to receive(:new).with(
          { id: -1, name: journey_request_name, type: 'JourneyRequest' },
          :attached_association,
          transformer: test_instance
        ).and_return(service_double)
        expect(service_double).to receive(:construct_journey_request_activity).and_return('associated the Journey Request')

        content = {
          actor: { id: 1, name: 'Test Agent', type: 0 },
          timestamp: Time.current.to_i * 1000,
          object: { type: 'ticket', id: 1 },
          account_id: '1',
          content: {
            actor_name: 'Test Agent',
            changes: {
              attached_association: [{
                id: -1,
                name: journey_request_name,
                type: 'JourneyRequest'
              }]
            },
            system_changes: []
          },
          action: 'ticket_update'
        }.deep_symbolize_keys

        result = test_instance.ticket('update', content)

        expect(result[:content]).to include('associated the Journey Request')
      end
    end
  end
end
