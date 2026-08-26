# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActivitiesLog::Transformers::ProblemTransformer do
  require 'lib/activities_log/transformers/problem_activities_helper.rb'
  require 'lib/activities_log/transformers/transformers_shared_examples.rb'
  include ActivitiesLog::Transformers::ProblemActivitiesHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context 'problem activities' do
    it 'should transform problem update with default properties and move to workspace' do
      response = construct_problem_activity_response(problem_update_changes.merge("workspace_name" => [nil , "IT"]), 'update')
      transformed?(response, "set status as <b>Open</b>, set requester as <b><a target='_blank' href='/users/9'>activities</a></b>, set priority as <b>High</b>, set impact as <b>Low</b>, updated known issue to false, set category as <b>Hardware</b>, updated <b>Subject</b>" )
    end
    it 'should transform problem update with default properties' do
      response = construct_problem_activity_response(problem_update_changes.merge("workspace_name" => [nil , "IT"]), 'update')
      transformed?(response, "set status as <b>Open</b>, set requester as <b><a target='_blank' href='/users/9'>activities</a></b>, set priority as <b>High</b>, set impact as <b>Low</b>, updated known issue to false, set category as <b>Hardware</b>, updated <b>Subject</b>" )
    end
  end

  context 'core problem activities' do
    it 'should transform problem create with properties' do
      response = construct_problem_activity_response(problem_create_changes, 'create')
      transformed?(response, "created a new problem  <b>PRB-1</b>, on behalf of <b><a target='_blank' href='/users/9'>activities</a></b>, set status as <b>Open</b>, set impact as <b>Low</b>")
    end

    it 'should transform problem update with default properties' do
      response = construct_problem_activity_response(problem_update_changes, 'update')
      transformed?(response, "set status as <b>Open</b>, set requester as <b><a target='_blank' href='/users/9'>activities</a></b>, set priority as <b>High</b>, set impact as <b>Low</b>, updated known issue to false, set category as <b>Hardware</b>, updated <b>Subject</b>")
    end

    it 'should transform problem destroy' do
      response = construct_problem_activity_response(destroy_problems, 'update')
      transformed?(response, 'deleted the problem')
    end

    it 'should transform problem restore' do
      response = construct_problem_activity_response(problem_restore_changes, 'update')
      transformed?(response, 'restored the problem')
    end

    it 'should transform problem update with custom_fields' do
      response = construct_problem_activity_response(problem_custom_field_changes, 'update')
      transformed?(response, 'set the custom checkbox value as <b>true</b> and set the custom dropdown value as <b>category 1</b>, updated <b>custom text</b> and updated <b>custom paragraph</b>')
    end

    it 'should call transform on create problem with properties' do
      response = construct_problem_activity_response(problem_create_changes, 'create')
      transformed?(response, "created a new problem  <b>PRB-1</b>, on behalf of <b><a target='_blank' href='/users/9'>activities</a></b>, set status as <b>Open</b>, set impact as <b>Low</b>")
    end

    it 'should call problem for item_category_name with properties' do
      response = construct_system_problem_response(problem_create_changes, 'create', {item_category_name: 'Hardware'})
      system_transformed?(response)
    end

    it 'should call problem for custom_fields with properties' do
      response = construct_system_problem_response(problem_create_changes, 'create', { custom_fields: [{name: Faker::Name.name, value: 'modified field'}, {name: Faker::Name.name, value: Faker::Name.name}]})
      system_transformed?(response)
    end

    it 'should call problem for change_type  with properties' do
      response = construct_system_problem_response(problem_create_changes, 'create', { change_type: {name: Faker::Name.name}})
      system_transformed?(response)
    end

    it 'should transform problem update with timer node' do
      response = construct_system_problem_response(problem_create_changes, 'create', timer_node_changes)
      system_transformed?(response)
    end

    it 'should transform problem update with watcher node' do
      response = construct_system_problem_response(problem_create_changes, 'update', { add_watcher: [ { id: Time.now.to_i, name: Faker::Name.name } ] })
      system_transformed?(response)
    end

    it 'should add set_description' do
      content = { actor: { id: 0, name: 'Problem Workflow', type: 15 }, timestamp: 1733224239515, object: { type: 'problem', id: 81 }, account_id: '1731573512', content: { changes: { description: ['*', 'modified field'] }, actor_name: 'Problem Workflow', system_changes: { name: 'test_description_problem', changes: { set_description: [{}] }, id: 6, properties: { current_event_name: 'Problem is raised ' }, workspace_id: 2 } }, action: 'problem_update' }
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.system_changes(content)
      expect(response[:sub_contents]).not_to be_empty
      content = { actor: { id: 0, name: 'Problem Workflow', type: 15 }, timestamp: 1733224239515, object: { type: 'problem', id: 81 }, account_id: '1731573512', content: { changes: { description: ['*', 'modified field'] }, actor_name: 'Problem Workflow', system_changes: { name: 'test_description_problem', changes: { description: [{}] }, id: 6, properties: { current_event_name: 'Problem is raised ' }, workspace_id: 2 } }, action: 'problem_update' }
      response = test_instance.system_changes(content)
      expect(response[:sub_contents]).not_to be_empty
    end

    [:group, :assigned_to_agent, :department].each do |changes_type|
      it 'should call for change #{i} with properties' do
        response = construct_system_problem_response(problem_create_changes, 'create', { changes_type => {id: 1, name: Faker::Name.name}})
        system_transformed?(response)
      end
    end
  end

  context 'associated entities' do
    it 'should transform associate change' do
      response = construct_problem_activity_response(change_associated_changes, 'update')
      transformed?(response, 'has attached a change <b>change subject</b>, has detached a change <b>detached change</b>')
    end

    it 'should transform associate ticket' do
      response = construct_problem_activity_response(tickets_initiated_problem, 'update')
      transformed?(response, 'has attached a incident <b>test</b>, has detached a incident <b>test</b>')
    end
  end

  context 'assets associated' do

    it 'should transform changes for assets associated to problem' do
      response = construct_problem_activity_response(assets_associated_to_problem, 'update')
      transformed?(response, "associated an asset <a target='_blank' href='/cmdb/items/1'>Andrea's Laptop</a> and <a target='_blank' href='/cmdb/items/2'>Mac</a>")
    end

    it 'should transform changes for assets removed from problem' do
      response = construct_problem_activity_response(assets_removed_from_problem, 'update')
      transformed?(response, "deleted an asset <a target='_blank' href='/cmdb/items/1'>ipad</a>")
    end

  end

  context 'ITAM associations' do
    include_examples 'ITAM associations', :problem
  end

  context 'notes' do
    it 'should transform note create for problem' do
      response = construct_note_activity_response(note_create_changes, 'create')
      transformed?(response, 'added a note')
    end

    it 'should transform note update for problem' do
      response = construct_note_activity_response({}, 'update')
      transformed?(response, 'updated a note')
    end

    it 'should transform note delete for problem' do
      response = construct_note_activity_response(destroy_problems, 'delete')
      transformed?(response, 'deleted a note')
    end
  end

  context 'tasks' do
    it 'should transform task create for problem' do
      response = construct_task_activity_response(task_create_changes, 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>")
    end

    it 'should transform task update for problem' do
      response = construct_task_activity_response(task_update_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>, group as <b><a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/agent_groups/31'>Change Team</a></b>")
    end

    it 'should transform task update for problem - single workspace group name edit' do
      from_group_id = Faker::Number.number(digits: 8).to_i
      from_owner_id = Faker::Number.number(digits: 8).to_i
      changes = {
        group_id: [from_group_id, nil],
        description: ['*', 'modified field'],
        owner_id: [from_owner_id, nil],
        owner_name: ['*', 'Change Team'],
        group_name: ['*', nil],
        updated_at: ['2025-09-02T05:34:31-04:00', '2025-09-02T05:43:55-04:00']
      }
      response = construct_task_activity_response(changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with modified <b>Description</b>, agent as <b>none</b>, group as <b>none</b>")
    end

    it 'should transform task update for problem - multiple workspaces group name edit' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      old_group_id = Faker::Number.number(digits: 8).to_i
      new_group_id = Faker::Number.number(digits: 8).to_i
      from_owner_id = Faker::Number.number(digits: 8).to_i
      changes = {
        description: ['*', 'modified field'],
        workspace_name: ['*', 'IT3'],
        group_id: [old_group_id, new_group_id],
        group_name: ['*', 'IT3 3 - Capacity Management Team'],
        workspace_id: [2, 3],
        owner_id: [from_owner_id, nil],
        owner_name: ['*', 'none']
      }
      response = construct_task_activity_response(changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with modified <b>Description</b>, set workspace as <b>IT3</b>, group as <b><a target='_blank' href='/ws/3/admin/agent_groups/#{new_group_id}'>IT3 3 - Capacity Management Team</a></b>, agent as <b>none</b>")
    end

    it 'should transform task update for problem - covers workspace_id nil' do
      changes = {
        group_name: ['Old Group', 'New Group Name'],
        group_id: [123, 456],
        workspace_id: nil
      }
      response = construct_task_activity_response(changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with group as <b><a target='_blank' href='/groups/456'>New Group Name</a></b>")
    end

    it 'should transform task delete for problem' do
      response = construct_task_activity_response(destroy_changes, 'delete')
      transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>')
    end

    it "should transform task create for problem with task ola executed" do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_task_activity_response(task_create_changes.merge(task_ola_execution_changes("Default OLA for Problem Tasks", "Default")), 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, set workspace as <b>IT</b>", ["System executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/ola_policies/21/edit'>Default OLA for Problem Tasks</a> (OLA)", "System applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/6/edit'>Default</a>"])
    end

    it 'should transform task update for problem with custom fields' do
      response = construct_task_activity_response(task_custom_field_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>, group as <b><a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/agent_groups/31'>Change Team</a></b>", ['set customfield1 as <b>sales</b>, set customfield2 as <b>finance</b>, set customfield3 as <b>marketing</b> and Modified <b>customfield4</b>'])
    end
    # rubocop:enable Style/StringLiterals

    it 'should transform system task create for problem with custom fields' do
      response = construct_system_problem_response({}, 'update', { add_task: [task_custom_field_changes] } )
      system_transformed?(response)
    end

    it 'should transform system task create for problem with timer node' do
      response = construct_system_problem_response({}, 'update', { add_task: [timer_node_changes] } )
      system_transformed?(response)
    end

    it 'should transform task update with deleted key' do
      response = construct_task_activity_response(task_update_changes.merge(deleted: [false, true]), 'update')
      transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>')
    end

    it 'should transform system task update for change with ola policy executed' do
      response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge(task_ola_execution_changes("Default OLA for Problem Tasks", "Default")) } )
      system_transformed?(response)
    end

    it 'should transform task create for problem - ESM case' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_task_activity_response(task_create_changes, 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>")
    end

    context ' - with statuses' do
      before_all do
        form.destroy if form
        @account.send('build_problem_task_form', name: "Problem Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields).save!
      end

      it "should transform task create for problem" do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        response = construct_task_activity_response(task_create_changes.merge({ status_name: 'In Progress', status: [ nil, 1] }), 'create')
        transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, set workspace as <b>IT</b>, status as <b>Open</b>")
      end

      it "should transform task status update for problem" do
        response = construct_task_activity_response(task_update_changes.merge({ status_name: 'In Progress', status: ['*', 2] }), 'update')
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>, group as <b><a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/agent_groups/31'>Change Team</a></b>, status as <b>In Progress</b>")
      end

      it 'should transform system task status update for problem' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: { id: '3', name: 'completed' } }) })
        system_transformed?(response)
      end

      it 'should transform system task add with status for problem' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: 'completed' }) })
        system_transformed?(response)
      end

      it 'should transform system task status update for problem and skip status update if parent is not present' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: { id: '3', name: 'completed' } }) })
        response['data'][0]['object'] = { 'id' => response['data'][0]['object']['id'] } # removing the parent type
        system_transformed?(response)
      end

      def form
        @account.problem_task_form
      end
    end
  end

  context 'timesheets' do
    it 'should transform timesheet create for change - API V2 created_at time verification' do
      response = construct_timesheet_activity_response(timesheet_create_changes, 'create')
      transformed = activity_transformer.new(response, { api_v2: true }).transform
      expect(transformed[0][:created_at].zone).to be_eql('UTC')
    end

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
  end

  context 'activity for date and date time fields' do
    it 'should transform date and date time field data' do
      system_change = {
        'due_by' => {
          'value' => {
            'date_time' => '2022-04-08T00:00:00+05:30'
          }
        },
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
          },
          {
            'name' => 'Text',
            'value' => 'test'
          }
        ]
      }
      response = construct_system_problem_response({}, 'update', system_change)
      system_transformed?(response)
    end
  end

  context 'activity for planned attribute fields' do
    it "should transform change update with planned dates for system" do
      response = construct_system_problem_response({}, 'update', { planned_start_date: '2022-04-13T00:00:00+05:30', planned_end_date: '2022-04-15T00:00:00+05:30' })
      system_transformed?(response)
    end

    it "should transform change update with planned effort for system" do
      response = construct_system_problem_response({}, 'update', { planned_effort: '3h' })
      system_transformed?(response)
    end
  end

  context 'workflow' do
    it 'should transform Expression details for ticket' do
      response = construct_expression_response('Problem', 15, 'Problem is raised ')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/851'>Expression</a> workflow from <b>Problem is raised </b> event")
    end
  end

  context 'activity for assign workspace' do
    it 'should transform workspace name' do
      system_change = {'workspace' => {'id' => 3, 'name' => 'HR'}, 'group' => {'id' => 138, 'name' => 'HR - Benefits and Compensation Team'}}
      response = construct_system_ticket_response({}, 'create', system_change)
      system_transformed?(response)
    end
  end

  context 'activity for ticket properties update' do
    it 'should have workspace change before status change' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      content = {actor: {id: 6, name: "multiesm", type: 0}, timestamp: 1676530803605, object: {type: "problem", id: 2}, account_id: "80000000", content: {actor_name: "multiesm", changes: {status_name: ["*", "Open"], workspace_name: ["*", "IT"], requester_id: [nil, 6], requester_name: ["*", "multiesm"], status: [nil, 1], workspace_id: [nil, 2], impact_name: ["*", "Low"]}, system_changes: []}, action: "problem_create"}.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      result = test_instance.problem(content)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('workspace')
      status_idx = result[:content].index('status')
      expect(ws_idx < status_idx).to be_present
    end
  end

  context 'activity for watchers' do
    it 'should verify add watcher flow' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'problem', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { added: [{ id: watcher_id, name: watcher_name }]}},
        system_changes: [] },
        action: 'problem_update'
      }
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.problem(content)
      expect(response[:content]).to be_eql("added watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end

    it 'should verify add watcher flow for system user' do
      watcher_name = Faker::Name.name
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'problem', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { added: [{ id: -1, name: watcher_name }]}},
        system_changes: [] },
        action: 'problem_update'
      }
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.problem(content)
      expect(response[:content]).to be_eql("added watcher <b>#{watcher_name}</b>")
    end

    it 'should verify remove watcher flow' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'problem', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { removed: [{ id: watcher_id, name: watcher_name }]}},
        system_changes: [] },
        action: 'problem_update'
      }
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.problem(content)
      expect(response[:content]).to be_eql("removed watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end

    it 'should verify remove watcher flow for system user' do
      watcher_name = Faker::Name.name
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'problem', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { removed: [{ id: -1, name: watcher_name }]}},
        system_changes: [] },
        action: 'problem_update'
      }
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.problem(content)
      expect(response[:content]).to be_eql("removed watcher <b>#{watcher_name}</b>")
    end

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
      test_instance = ActivitiesLog::Transformers::ProblemTransformer.new
      response = test_instance.system_changes(content)
      expect(response[:sub_contents][0]).to be_eql("added watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end
  end

  describe 'Task Sequencing Cases' do
    context 'Enable/Disable Dependency Cases' do
      it 'Enable tasks dependency with completed tasks mode' do
        response = construct_problem_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 2})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_completed_mode')])
      end

      it 'Enable tasks dependency with default mode' do
        response = construct_problem_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 1})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_default_mode')])
      end

      it 'Disable tasks dependency' do
        response = construct_problem_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 0, 'tasks_dependency_mode' => 0})
        transformed?(response, I18n.t('activities_log.task.no_dependency'))
      end
    end

    context '#Activities for dependent/non-dependent tasks' do
      it 'Create a task between 2 tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update status of a task - with dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task between 2 tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update stack_rank of a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Update a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({notify_before: [900, 0]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/problems/1#tasks'>task title (#TSK-49)</a> with notify before as <b>Never</b>")
      end

      it 'Delete a task between 2 tasks - Dependency Disabled' do
        response = construct_task_activity_response({deleted: [false, true]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "deleted a task <b>task title (#TSK-49)</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Delete a task between 2 tasks - Dependency Enabled' do
        response = construct_task_activity_response({deleted: [false, true]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "deleted a task <b>task title (#TSK-49)</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Activity should be skipped for dependent task' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: true, has_dependent_tasks: false})
        result = ActivitiesLog::Transformers::ProblemTransformer.new(response).transform
        expect(result).to be_empty
      end
    end
  end

  context 'SLA Activities' do
    before(:each) do
      @id = Faker::Number.number(digits: 2)
      @name = Faker::Lorem.word
    end
    it 'should transform if sla is updated' do
      response = construct_problem_activity_response({ sla_policy: { id: @id, name: @name } }, 'update')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)")
    end

    it 'should transform if sla is created' do
      response = construct_problem_activity_response({ sla_policy: { id: @id, name: @name }, requester_id: [nil, Faker::Number.number(digits: 4).to_i] }, 'create')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)")
    end

    it 'should transform if business_hour is updated' do
      response = construct_problem_activity_response({ business_calendar: { id: @id, name: @name } }, 'update')
      transformed?(response, "applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/#{@id}/edit'>#{@name}</a>")
    end

    it 'should transform if sla is updated through workflow' do
      response = construct_system_problem_response({}, 'update', { sla_policy: { id: @id, name: @name } })
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'>", ["executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)", "Workflow is waiting for another event <b>1</b>"])
    end

    it 'should transform if due_by is updated through workflow' do
      response = construct_system_problem_response({}, 'update', { due_by: Time.zone.now })
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'>", ["set due date as <b><b></b></b>", "Workflow is waiting for another event <b>1</b>"])
    end

    it 'should transform if bh_id is present through workflow' do
      response = construct_system_problem_response({}, 'update', { business_calendar: { id: @id, name: @name } })
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'>", ["applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/#{@id}/edit'>#{@name}</a>", "Workflow is waiting for another event <b>1</b>"])
    end

    context 'problem attachment activity' do
      it 'should transform changes for attachment associated' do
        response = construct_problem_activity_response(attachment_operation_in_problem(:added), 'update')
        transformed?(response, "added attachment <a target='_blank' href='/helpdesk/attachments/14'>testabc1230.png</a>")
      end

      it 'should transform changes for attachment disassociated' do
        response = construct_problem_activity_response(attachment_operation_in_problem(:removed), 'update')
        transformed?(response, 'removed attachment <b>testabc1230.png</b>')
      end
    end
  end
end
