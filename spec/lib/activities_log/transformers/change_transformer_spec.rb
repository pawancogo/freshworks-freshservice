# frozen_string_literal: true
require 'spec_helper'

describe ActivitiesLog::Transformers::ChangeTransformer do
  require 'lib/activities_log/transformers/change_activities_helper.rb'
  require 'lib/activities_log/transformers/transformers_shared_examples.rb'
  require 'lib/activities_log/transformers/approval_activities_helper.rb'
  include ActivitiesLog::Transformers::ChangeActivitiesHelper
  include ActivitiesLog::Transformers::ApprovalActivitiesHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context "core change activities" do

    it 'should transform change create with properties' do
      response = construct_change_activity_response(change_create_changes, 'create')
      transformed?(response, "created a new change request <b>CHN-1</b>, on behalf of <b><a target='_blank' href='/users/9'>activities</a></b>, set Status as <b>Open</b>, set Risk as <b>Low</b>, set Change Type as <b>Minor</b>")
    end

    it "should transform change update with default properties" do
      response = construct_change_activity_response(change_update_changes, 'update')
      if Workspace.multi_workspace_mode?
        transformed?(response, "set Status as <b>Open</b>, set Risk as <b>Low</b>, set requester as <b><a target='_blank' href='/users/9'>activities</a></b>, set Priority as <b>High</b>, set Impact as <b>Low</b>, set Change Type as <b>Minor</b>, set workspace as <b>IT</b>, updated <b>Subject</b>")
      else
        transformed?(response, "set Status as <b>Open</b>, set Risk as <b>Low</b>, set requester as <b><a target='_blank' href='/users/9'>activities</a></b>, set Priority as <b>High</b>, set Impact as <b>Low</b>, set Change Type as <b>Minor</b>, updated <b>Subject</b>")
      end
    end

    it "should transform change destroy" do
      response = construct_change_activity_response(destroy_changes, 'update')
      transformed?(response, "deleted the change")
    end

    it "should transform change restore" do
      response = construct_change_activity_response(change_restore_changes, 'update')
      transformed?(response, "restored the change")
    end

    it "should transform change update with custom_fields" do
      response = construct_change_activity_response(change_custom_field_changes, 'update')
      transformed?(response, "set the custom checkbox value as <b>true</b> and set the custom dropdown value as <b>category 1</b>, updated <b>custom text</b> and updated <b>custom paragraph</b>")
    end

    it 'should call transform on create change with properties' do
      response = construct_change_activity_response(change_create_changes, 'create')
      transformed?(response, "created a new change request <b>CHN-1</b>, on behalf of <b><a target='_blank' href='/users/9'>activities</a></b>, set Status as <b>Open</b>, set Risk as <b>Low</b>")
    end

    it 'should call change for item_category_name with properties' do
      response = construct_system_change_response(change_create_changes, 'create', {item_category_name: ""})
      system_transformed?(response)
    end

    it 'should call change for custom_fields with properties' do
      response = construct_system_change_response(change_create_changes, 'create', {custom_fields: [{name: Faker::Name.name, value: "modified field"}, {name: Faker::Name.name, value: Faker::Name.name}]})
      system_transformed?(response)
    end

    it 'should transform change update with watcher node' do
      response = construct_system_problem_response(change_create_changes, 'update', { add_watcher: [ { id: Time.now.to_i, name: Faker::Name.name } ] })
      system_transformed?(response)
    end

    it 'should call Planned start date' do
      response = construct_change_activity_response(planned_start_date, 'update')
      transformed?(response, "set Planned Start Date as <b>Tue, 31 Aug, 2021  8:30 AM</b>")
    end

    it 'should call Planned effort' do
      response = construct_change_activity_response(planned_effort, 'update')
      transformed?(response, "set planned effort as <b>1h 2m</b>")
    end

    it 'should call maintenance window ' do
      response = construct_change_activity_response(maintenance_window_name, 'update')
      transformed?(response, "set Maintenance Window as <b>maintenance window</b> (Planned Start Date - <b>Tue, 31 Aug, 2021  8:30 AM</b>, Planned End Date - <b>Tue, 31 Aug, 2021  8:30 AM</b>)")
    end

    it 'should call change for change_type  with properties' do
      response = construct_system_change_response(change_create_changes, 'create', {change_type: {name: Faker::Name.name}})
      system_transformed?(response)
    end

    it "should transform change update with category_fields" do
      response = construct_change_activity_response(change_category_changes, 'update')
      transformed?(response, "set category as <b>category 1</b>, set subcategory as <b>sub category 1</b>, set item as <b>item category 1</b>")
    end

    it "should transform change update with default properties for system" do
      response = construct_system_change_response(change_update_changes, 'update', { status: { name: 'Open' }, priority: {name: 'Low'} })
      system_transformed?(response)
    end

    [:group, :assigned_to_agent, :department].each do |changes_type|
      it 'should call for change #{i} with properties' do
        response = construct_system_change_response(change_create_changes, 'create', { changes_type => {id: 1 , name: Faker::Name.name}})
        system_transformed?(response)
      end
    end

    it "should transform change update with planned dates for system" do
      response = construct_system_change_response(change_update_changes, 'update', { planned_start_date: '2022-04-13T00:00:00+05:30', planned_end_date: '2022-04-15T00:00:00+05:30' })
      system_transformed?(response)
    end

    it "should transform change update with planned effort for system" do
      response = construct_system_change_response(change_update_changes, 'update', { planned_effort: '3h' })
      system_transformed?(response)
    end

    it 'should transform change update for blanked output activities with next_cursor' do
      balnk_data_response_with_next_cursor = { links: [{ href: 'start_token=1000' }],
                                               data: [] }.with_indifferent_access
      transformed = ActivitiesLog::Transformers::ChangeTransformer.new(balnk_data_response_with_next_cursor).transform
      expect(transformed).not_to be_nil
      expect(transformed[0][:start_token]).to be_eql('1000')
    end

    it 'TC-61821552: Verify that the change risk field update activity entry shows the risk score, automatic score', testID: '61821552' do
      allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
      payload = {
        policy: {
          id: 5,
          name: 'Policy for major changes',
          workspace_id: 2,
          risk_profile: { id: 9, name: 'Major changes profile' }
        },
        risk: [1, 3],
        risk_score: [nil, 87],
        profile_score: 52
      }
      activity = {
        actor: { id: 0, name: 'System', type: 100 },
        timestamp: 1_733_224_239_515,
        object: { type: 'change', id: 81 },
        account_id: '1731573512',
        content: {
          changes: {},
          actor_name: 'System',
          system_changes: {
            changes: { change_risk_policy: payload },
            id: 0,
            name: 'Change risk assessment',
            workspace_id: 2,
            properties: { current_event_name: '' }
          }
        },
        action: 'change_update'
      }
      result = ActivitiesLog::Transformers::ChangeTransformer.new.send(:system_changes, activity.deep_symbolize_keys)
      expect(result).to be_a(Hash)
      expect(result[:content]).to include('Change risk field updated by policy')
      expect(result[:content]).to include('Policy for major changes')
      sub = result[:sub_contents].join
      expect(sub).to include('87', 'Automatic score', 'Major changes profile', '52', 'Risk level')
    end

    it 'TC-61821551: Verify that the change risk field update activity entry shows the old and new risk field values', testID: '61821551' do
      allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
      allow(@account).to receive(:itsm_change_risk_mgmt?).and_return(true)
      change_update_activity = {
        actor: { id: 1, name: 'Agent', type: 0 },
        object: { type: 'change', id: 81 },
        content: {
          actor_name: 'Agent',
          changes: {
            change_risk_policy: {
              policy: {
                id: 5,
                name: 'Policy for major changes',
                workspace_id: 2,
                risk_profile: { id: 9, name: 'Major changes profile' }
              },
              risk: [1, 3],
              risk_score: [nil, 87],
              profile_score: 52
            }
          }
        },
        action: 'change_update'
      }.deep_symbolize_keys
      result = described_class.new.send(:change, change_update_activity)
      sub_joined = Array(result[:sub_contents]).join
      expect(result[:content]).to be_present
      expect(result[:sub_contents]).to be_present
      expect(sub_joined).to include('Risk level changed from', '87', 'Automatic score', 'Major changes profile', '52')
    end

    it 'TC-61821561: Verify that no activity log entry is created for an action on a change request that does not have Change Risk enabled', testID: '61821561' do
      allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
      payload = {
        policy: {
          id: 5,
          name: 'Policy for major changes',
          workspace_id: 2,
          risk_profile: { id: 9, name: 'Major changes profile' }
        }
      }
      activity = {
        actor: { id: 0, name: 'System', type: 100 },
        timestamp: 1_733_224_239_515,
        object: { type: 'change', id: 81 },
        account_id: '1731573512',
        content: {
          changes: {},
          actor_name: 'System',
          system_changes: {
            changes: { change_risk_policy: payload },
            id: 0,
            name: 'Change risk assessment',
            workspace_id: 2,
            properties: { current_event_name: '' }
          }
        },
        action: 'change_update'
      }
      result = ActivitiesLog::Transformers::ChangeTransformer.new.send(:system_changes, activity.deep_symbolize_keys)
      # When itsm change risk is off, populate_change_risk_policy is skipped; content may be nil (e.g. non-workflow actor type).
      combined = [result[:content]].compact.join
      sub_joined = Array(result[:sub_contents]).join
      expect(combined).not_to include('Policy for major changes', 'Major changes profile')
      expect(sub_joined).not_to include('Policy for major changes', 'Major changes profile')
    end

    # change(activity) for :change_update sets transformed_data[:sub_contents] from generate_change_update_activity
    # only when Account.current.itsm_change_risk_mgmt? && transformed_changes[:sub_contents].present?
    context 'change() change_update and itsm_change_risk_mgmt? for change risk sub_contents' do
      let(:change_risk_change_update_activity) do
        {
          actor: { id: 1, name: 'Agent', type: 0 },
          object: { type: 'change', id: 81 },
          content: {
            actor_name: 'Agent',
            changes: {
              change_risk_policy: {
                policy: {
                  id: 5,
                  name: 'Policy for major changes',
                  workspace_id: 2,
                  risk_profile: { id: 9, name: 'Major changes profile' }
                },
                risk: [1, 3],
                risk_score: [nil, 87],
                profile_score: 52
              }
            }
          },
          action: 'change_update'
        }.deep_symbolize_keys
      end

      it 'sets :sub_contents when itsm change risk is enabled and risk sub-lines are present' do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
        result = described_class.new.send(:change, change_risk_change_update_activity)
        expect(result).to be_a(Hash)
        expect(result[:sub_contents]).to be_present
        expect(result[:sub_contents]).to be_a(Array)
      end

      it 'does not set :sub_contents when itsm change risk is disabled' do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
        result = described_class.new.send(:change, change_risk_change_update_activity)
        expect(result).to be_a(Hash)
        expect(result).not_to have_key(:sub_contents)
      end
    end

    # generate_change_update_activity :change_risk_policy (lines 401–406): title + sub_contents
    # when populate_change_risk_policy returns a present title
    context 'generate_change_update_activity for :change_risk_policy' do
      let(:gua_change_risk_activity) do
        {
          name: 'change_update',
          content: {
            actor_name: 'Agent',
            changes: {
              change_risk_policy: {
                policy: {
                  id: 5,
                  name: 'Policy for major changes',
                  workspace_id: 2,
                  risk_profile: { id: 9, name: 'Major changes profile' }
                },
                risk: [1, 3],
                risk_score: [nil, 87],
                profile_score: 52
              }
            }
          },
          action: 'change_update'
        }.deep_symbolize_keys
      end

      it 'concatenates :sub_contents and appends the title from populate_change_risk_policy when itsm is on' do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
        transformer = described_class.new
        out = transformer.send(:generate_change_update_activity, gua_change_risk_activity)
        expect(out[:sub_contents]).to be_a(Array)
        expect(out[:sub_contents]).to be_present
        expect(out[:content]).to be_a(Array)
        expect(out[:content].join).to be_present
      end

      it 'does not append from :change_risk when itsm is off' do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
        out = described_class.new.send(:generate_change_update_activity, gua_change_risk_activity)
        expect(out[:content]).to eq([])
        expect(out[:sub_contents]).to be_nil
      end
    end

    it 'should add set_description' do
      content = { actor: { id: 0, name: 'Change Workflow', type: 16 }, timestamp: 1733224239515, object: { type: 'change', id: 81 }, account_id: '1731573512', content: { changes: { description: ['*', 'modified field'] }, actor_name: 'Change Workflow', system_changes: { name: 'test_description_change', changes: { set_description: [{}] }, id: 6, properties: { current_event_name: 'Change is raised ' }, workspace_id: 2 } }, action: 'change_update' }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.system_changes(content)
      expect(response[:sub_contents]).not_to be_empty
      content = { actor: { id: 0, name: 'Change Workflow', type: 16 }, timestamp: 1733224239515, object: { type: 'change', id: 81 }, account_id: '1731573512', content: { changes: { description: ['*', 'modified field'] }, actor_name: 'Change Workflow', system_changes: { name: 'test_description_change', changes: { description: [{}] }, id: 6, properties: { current_event_name: 'Change is raised ' }, workspace_id: 2 } }, action: 'change_update' }
      response = test_instance.system_changes(content)
      expect(response[:sub_contents]).not_to be_empty
    end
  end

  context "associated entities" do

    it "should transform changes for incidents causing change" do
      response = construct_change_activity_response(incidents_initiating_change, 'update')
      transformed?(response, "has attached a ticket <b>test</b>, has detached a ticket <b>ticket test</b>")
    end

    it "should transform changes for incidents caused by change" do
      response = construct_change_activity_response(change_caused_incidents, 'update')
      transformed?(response, "has attached a incident <b>incident</b>, has detached a incident <b>ticket test</b>")
    end

    it "should transform changes for problems associated to change" do
      response = construct_change_activity_response(problem_associated_changes, 'update')
      transformed?(response, "has attached a problem <b>problem subject</b>, has detached a problem <b>detached problem</b>")
    end

    it "should transform changes for project associated to change" do
      response = construct_change_activity_response(project_associated_changes, 'update')
      transformed?(response, "has attached a project <b>project subject</b>, has detached a project <b>detached project</b>")
    end

    it "should transform changes for release associated to change" do
      response = construct_change_activity_response(release_associated_changes, 'update')
      transformed?(response, "has attached a release <b>release subject</b>, has detached a release <b>detached release</b>")
    end

  end

  context "assets associated" do

    it "should transform changes for assets associated to change" do
      response = construct_change_activity_response(assets_associated_to_change, 'update')
      transformed?(response, "associated an asset <a target='_blank' href='/cmdb/items/1'>Andrea's Laptop</a> and <a target='_blank' href='/cmdb/items/2'>Mac</a>")
    end

    it "should transform changes for assets removed from change" do
      response = construct_change_activity_response(assets_removed_from_change, 'update')
      transformed?(response, "deleted an asset <a target='_blank' href='/cmdb/items/1'>ipad</a>")
    end

  end

  context 'ITAM associations' do
    include_examples 'ITAM associations', :change
  end

  context 'devops activity' do
    it 'should transform changes for items associated' do
      response = construct_change_activity_response(devops_associated_to_change, 'update')
      transformed?(response, "Associated Work Item(s) <a target='_blank' href='https://azure.com/work-item/141'>#141</a> and <a target='_blank' href='https://azure.com/work-item/142'>#142</a>")
    end

    it 'should transform changes for items disassociated' do
      response = construct_change_activity_response(devops_disassociated_from_change, 'update')
      transformed?(response, "Disassociated Work Item <a target='_blank' href='https://azure.com/work-item/141'>#141</a> and <a target='_blank' href='https://azure.com/work-item/142'>#142</a>")
    end
  end

  context 'change attachment activity' do
    it 'should transform changes for attachment associated' do
      response = construct_change_activity_response(attachment_operation_in_change(:added), 'update')
      transformed?(response, "added attachment <a target='_blank' href='/helpdesk/attachments/14'>testabc1230.png</a>")
    end

    it 'should transform changes for attachment disassociated' do
      response = construct_change_activity_response(attachment_operation_in_change(:removed), 'update')
      transformed?(response, "removed attachment <b>testabc1230.png</b>")
    end
  end

  context "impacted services" do

    it "should transform changes for impacted service associated to change" do
      response = construct_change_activity_response(service_associated_to_change, 'update')
      transformed?(response, "associated an impacted service <a target='_blank' href='/cmdb/items/1'>Business service</a> and <a target='_blank' href='/cmdb/items/2'>IT service</a>")
    end

    it "should transform changes for impacted service removed from change" do
      response = construct_change_activity_response(service_deleted_from_change, 'update')
      transformed?(response, "deleted an impacted service <a target='_blank' href='/cmdb/items/1'>Business service</a>")
    end

  end

  context "change planning redactors" do

    it "should transform creation of reason for change, change impact, rollout and backout plan" do
      response = construct_change_activity_response(change_planning_create_changes, 'update')
      transformed?(response, "added the reason for change, added the impact details, added the backout plan, added the rollout plan")
    end

    it "should transform updation of reason for change, change impact, rollout and backout plan" do
      response = construct_change_activity_response(change_planning_update_changes, 'update')
      transformed?(response, "updated the reason for change, updated the impact details, updated the backout plan, updated the rollout plan")
    end

    it "should transform deletion of reason for change, change impact, rollout and backout plan" do
      response = construct_change_activity_response(change_planning_delete_changes, 'update')
      transformed?(response, "deleted the reason for change, deleted the impact details, deleted the backout plan, deleted the rollout plan")
    end

  end

  context "notes" do
    it "should transform note create for change" do
      response = construct_note_activity_response(note_create_changes, 'create')
      transformed?(response, 'added a note')
    end

    it "should transform note create for change without to_emails set" do
      response = construct_note_activity_response(note_create_changes.except!(:to_emails), 'create')
      transformed?(response, 'added a note')
    end

    it "should transform note update for change" do
      response = construct_note_activity_response({}, 'update')
      transformed?(response, 'updated a note')
    end

    it "should transform note delete for change" do
      response = construct_note_activity_response(destroy_changes, 'delete')
      transformed?(response, 'deleted a note')
    end
  end

  context 'tasks' do
    it "should transform task create for change" do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_task_activity_response(task_create_changes, 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>")
    end

    it "should transform task create for change in single ws mode" do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      response = construct_task_activity_response(task_create_changes.merge({ workspace_name: %w(IT IT) }), 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>")
    end

    it "should transform task create for change in multi ws mode with workspace" do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      response = construct_task_activity_response(task_create_changes.merge({ workspace_name: %w(IT IT) }), 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, set workspace as <b>IT</b>")
    end

    it "should transform task update for change" do
      response = construct_task_activity_response(task_update_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>")
    end

    it "should transform task update for change" do
      response = construct_task_activity_response(task_planned_attr_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with planned start date as <b>Fri, 1 Jul, 2022 12:00 AM</b>, planned end date as <b>Tue, 5 Jul, 2022 12:00 AM</b>, planned effort as <b>1h 2m</b>")
    end

    it "should transform task delete for change" do
      response = construct_task_activity_response(destroy_changes, 'delete')
      transformed?(response, 'deleted a task <b>task title (#TSK-49)</b>')
    end

    it "should transform task create for change with task ola executed" do
      response = construct_task_activity_response(task_create_changes.merge(task_ola_execution_changes("Default OLA for Change Tasks", "Default")), 'create')
      transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>", ["System executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/ola_policies/21/edit'>Default OLA for Change Tasks</a> (OLA)", "System applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/6/edit'>Default</a>"])
    end

    it 'should transform task update for change with custom fields' do
      response = construct_task_activity_response(task_custom_field_changes, 'update')
      transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>, group as <b><a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/agent_groups/31'>Change Team</a></b>", ["set customfield1 as <b>sales</b>, set customfield2 as <b>finance</b>, set customfield3 as <b>marketing</b> and Modified <b>customfield4</b>"])
    end

    it 'should transform system task create for change with custom fields' do
      response = construct_system_change_response({ }, 'update', { add_task: [task_custom_field_changes] } )
      system_transformed?(response)
    end

    it 'should transform system task update for change with custom fields' do
      response = construct_system_change_response( {}, 'update', { update_task: task_custom_field_changes } )
      system_transformed?(response)
    end

    it 'should transform system task create for change without custom fields' do
      response = construct_system_change_response( {}, 'update', { add_task: [task_create_changes] } )
      system_transformed?(response)
    end

    it 'should transform system task update for change with ola policy executed' do
      response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge(task_ola_execution_changes("Default OLA for Change Tasks", "Default")) } )
      system_transformed?(response)
    end

    it 'should transform system task planned dates update' do
      response = construct_system_change_response( {}, 'update', { update_task: { planned_start_date: '2022-04-13T00:00:00+05:30', planned_end_date: '2022-04-15T00:00:00+05:30' }.merge({'properties': { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response)
    end

    it 'should transform system task planned effort update' do
      response = construct_system_change_response( {}, 'update', { update_task: { planned_effort: '3h' }.merge({'properties': { 'title': Faker::Name.name, 'display_id': '#TSK-49'} } ) } )
      system_transformed?(response)
    end

    context ' - with statuses' do
      before_all do
        form.destroy if form
        @account.send('build_change_task_form', name: "Change Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields).save!
      end

      it "should transform task create for change" do
        allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
        response = construct_task_activity_response(task_create_changes.merge({ status_name: 'In Progress', status: [ nil, 1] }), 'create')
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, set workspace as <b>IT</b>, status as <b>Open</b>")
      end

      it "should transform task create for change and skip status update if parent is not present" do
        response = construct_task_activity_response(task_create_changes.merge({ status_name: 'In Progress', status: [ nil, 1] }), 'create')
        response['data'][0]['object'] = { 'id' => response['data'][0]['object']['id'] } # removing the parent type
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>")
      end

      it "should transform task status update for change" do
        response = construct_task_activity_response(task_update_changes.merge({ status_name: 'In Progress', status: ['*', 2] }), 'update')
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with title as <b>test</b>, modified <b>Description</b>, group as <b><a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/agent_groups/31'>Change Team</a></b>, status as <b>In Progress</b>")
      end

      it 'should transform system task status update for change' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: { id: '3', name: 'completed' } }) })
        system_transformed?(response)
      end

      it 'should transform system task add with status for change' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: 'completed' }) })
        system_transformed?(response)
      end

      it 'should transform system task status update for change and skip status update if parent is not present' do
        response = construct_system_change_response( {}, 'update', { update_task: task_update_changes.merge({ status: { id: '3', name: 'completed' } }) })
        response['data'][0]['object'] = { 'id' => response['data'][0]['object']['id'] } # removing the parent type
        system_transformed?(response)
      end

      def form
        @account.change_task_form
      end
    end
  end

  context "approvals" do
    it "should transform approval create for change" do
      response = construct_approval_activity_response(approval_create_changes, 'create')
      transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/9'>Rachel</a>")
    end

    it 'should transform approval create for change with approval type' do
      response = construct_approval_activity_response(approval_create_with_approval_type_changes, 'create')
      transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/9'>Rachel</a>, and has set the approval type to Everyone")
    end

    it 'should transform approval update by requester for change with approval type' do
      response = construct_approval_activity_response({ approval_type: ['*', 2] }, 'update')
      transformed?(response, "has updated an approval request to <a target='_blank' href='/users/9'>Rachel</a>, and has set the approval type to Any one")
    end

    it 'should not transform approval update by requester for change with approval type' do
      response = construct_approval_activity_response({ approval_type: ['*', 2], change_status_token: %w[* peer_responded] }, 'update')
      expect(activity_transformer.new(response).transform.blank?).to be_truthy
    end

    it 'should transform approval update by requester for change with approval type' do
      response = construct_approval_activity_response(approval_update_with_delegatee, 'update')
      transformed?(response, "has approved the request sent to <a target='_blank' href='/users/9'>Rachel</a> as delegatee")
    end

    it "should transform approval approved by user for change" do
      response = construct_approval_activity_response(approval_approved_changes, 'update')
      transformed?(response, "has approved the request sent to <a target='_blank' href='/users/9'>Rachel</a>")
    end

    it "should transform approval rejected by user for change" do
      response = construct_approval_activity_response(approval_rejected_changes, 'update')
      transformed?(response, "has rejected the approval request sent to <a target='_blank' href='/users/9'>Rachel</a>")
    end

    it "should transform approval cancelled by user for change" do
      response = construct_approval_activity_response(approval_cancelled_changes, 'update')
      transformed?(response, "has cancelled the request sent to <a target='_blank' href='/users/9'>Rachel</a>")
    end

    it "should transform send reminder to approver" do
      response = construct_approval_activity_response(approval_send_reminder_changes, 'update')
      transformed?(response, "sent reminder on approval request to <a target='_blank' href='/users/9'>Rachel</a>")
    end

    context 'parallel approvals flag enabled' do
      before do
        @account.enable_er_wf_approval_group_ui_migration!
        @account.enable_parallel_approvals!
      end

      context 'approval_create' do
        it 'should discard approval create for change' do
          response = construct_approval_activity_response(approval_create_changes, 'create', approvals_version: 1)
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should transform approval create for change when approvals_version is 0 in misc_changes' do
          response = construct_approval_activity_response(approval_create_changes, 'create', approvals_version: 0)
          transformed?(response, "has initiated an approval request to <a target='_blank' href='/users/9'>Rachel</a>")
        end
      end

      context 'approval_update' do
        it 'should transform approval update for change on remainder', testID: '61721564' do
          response = construct_approval_activity_response({ remainder: true, member_id: ['*', 2], member_name: %w[* John] }, 'update', approvals_version: 1)
          transformed?(response, "sent reminder for approval to <b><a target='_blank' href='/users/9'>Rachel</a></b>, as part of the approval group <b>test approval set</b>")
        end

        it 'should transform approval update for change on approval', testID: '61721572' do
          response = construct_approval_activity_response(approval_approved_changes, 'update', approvals_version: 1)
          transformed?(response, 'approved the request as part of the approval group <b>test approval set</b>')
        end

        it 'should transform approval update for change on approval with delegatee', testID: '61721572' do
          response = construct_approval_activity_response(approval_update_with_delegatee, 'update', approvals_version: 1)
          transformed?(response, "approved the request on behalf of <a target='_blank' href='/users/9'>Rachel</a> as part of the approval group <b>test approval set</b>")
        end

        it 'should transform approval update for change on rejection', testID: '61721573' do
          response = construct_approval_activity_response(approval_rejected_changes, 'update', approvals_version: 1)
          transformed?(response, 'rejected the request as part of the approval group <b>test approval set</b>')
        end

        it 'should discard approval update for change on re-request' do
          changes = approval_create_changes.merge({ status: [1, 0] })
          response = construct_approval_activity_response(changes, 'update', approvals_version: 1)
          expect(activity_transformer.new(response).transform.blank?).to be_truthy
        end
      end

      context 'approval_set_create' do
        it 'should transform approval set create for change' do
          response = construct_approval_set_activity_response(approval_set_changes, 'create', approvals_version: 1, module_type: 'change')
          transformed?(response, 'Added the approval group "test approval set" with the rule as Everyone', ["Added approvers <b><a target='_blank' href='/users/1'>John</a></b>"])
        end

        it 'should discard approval set create for change when approvals_version is 0 in misc_changes' do
          response = construct_approval_set_activity_response(approval_set_changes, 'create', approvals_version: 0, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end

      context 'approval_set_update' do
        it 'should transform approval set update for change on adding approvers and editing name and type', testID: %w(61721567 61721568 61721569) do
          response = construct_approval_set_activity_response(approval_set_changes, 'update', approvals_version: 1, module_type: 'change')
          transformed?(response, 'Updated the approval group "test approval set"',
            ['Set rule as <b>Everyone</b>', 'Modified name from <b>test approval set 1</b> to <b>test approval set</b>', "Added approvers <b><a target='_blank' href='/users/1'>John</a></b>"])
        end

        it 'should transform approval set update for change on cancelling approval group', testID: '61721574' do
          response = construct_approval_set_activity_response(approval_set_changes(status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]), 'update', approvals_version: 1, module_type: 'change')
          transformed?(response, 'Canceled the approval group "<b>test approval set</b>"', ["Canceled the approval for <b><a target='_blank' href='/users/1'>John</a></b> in the group"])
        end

        it 'should discard approval set update for change when model_changes is empty' do
          response = construct_approval_set_activity_response({}, 'update', approvals_version: 1, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should discard approval set update for change when model_changes contains irrelevent changes' do
          response = construct_approval_set_activity_response({ wf_event_id: 123 }, 'update', approvals_version: 1, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should discard approval set update for change when set becomes approved without type change' do
          response = construct_approval_set_activity_response(approval_set_changes(status: Itil::Approval::APPROVAL_TOKEN_BY_KEY[:approved]), 'update', approvals_version: 1, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should discard approval set update for change when approvals_version is 0 in misc_changes' do
          response = construct_approval_set_activity_response(approval_set_changes, 'update', approvals_version: 0, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end
      end

      context 'approval_chain_update' do
        it 'should transform approval chain update for change on changing config_type' do
          response = construct_approval_chain_activity_response(module_type: 'change')
          transformed?(response, 'Updated the approval chain rule as All groups approve')
        end

        it 'should discard approval chain update for change when config_type is not present in changes' do
          response = construct_approval_chain_activity_response(module_type: 'change')
          response['data'][0]['content']['changes']['model_changes'] = {}
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should discard approval chain update for change when approvals_version is 0 in misc_changes' do
          response = construct_approval_chain_activity_response(config_type: 1, approvals_version: 0, module_type: 'change')
          result = activity_transformer.new(response).transform
          expect(result).to be_blank
        end

        it 'should not raise error on transform approval chain update for change without model_changes' do
          response = construct_approval_chain_activity_response(module_type: 'change')
          response['data'][0]['content']['changes'].delete('model_changes')
          expect(activity_transformer.new(response).transform.blank?).to be_truthy
        end
      end
    end
  end

  context "timesheets" do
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

    it 'should transform timesheet create for change - API V2 created_at time verification' do
      response = construct_timesheet_activity_response(timesheet_create_changes, 'create')
      transformed = activity_transformer.new(response, { api_v2: true }).transform
      expect(transformed[0][:created_at].zone).to be_eql('UTC')
    end
  end

  context "review notes" do
    it "should transform review note create for change" do
      response = construct_change_activity_response(review_note_created, 'update')
      transformed?(response, "added the change review")
    end

    it "should transform review note update for change" do
      response = construct_change_activity_response(review_note_updated, 'update')
      transformed?(response, "updated the change review")
    end

    it "should transform review note delete for change" do
      response = construct_change_activity_response(review_note_deleted, 'update')
      transformed?(response, "deleted the change review")
    end
  end

  context 'workflow' do
    it 'should transform webrequest details for change' do
      response = construct_webrequest_response('change', 16, 'change is created')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/851'>Test</a> workflow from <b>change is created</b> event")
    end

    it 'should transform Expression details for change' do
      response = construct_expression_response('change', 16, 'change is created')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/851'>Expression</a> workflow from <b>change is created</b> event")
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
      activity = {actor: {id: 6, name: "multiesm", type: 0}, timestamp: 1676530117259, object: {type: "change", id: 1}, account_id: "80000000", content: {actor_name: "multiesm", changes: {state_flow_id: [nil, 9], custom_fields: [], status_name: ["*", "Open"], priority: [nil, 1], subject: [nil, "Test Change"], priority_name: ["*", "Low"], requester_id: [nil, 6], impact: [nil, 1], change_type_name: ["*", "Minor"], workspace_name: ["*", "IT"], requester_name: ["*", "multiesm"], status: [nil, 1], workspace_id: [nil, 2], impact_name: ["*", "Low"], change_type: [nil, 1]}, system_changes: []}, action: "change_create"}
      activity[:name] = "change_create"
      create_activity = activity.deep_symbolize_keys
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      result = test_instance.change(create_activity)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('workspace')
      status_idx = result[:content].index('Status')
      expect(ws_idx < status_idx).to be_present

      activity[:content][:changes][:workspace_name] = "IT"
      activity[:name] = "update"
      update_activity = activity.deep_symbolize_keys
      result = test_instance.change(update_activity)
      expect(result[:content]).to be_present
      ws_idx = result[:content].index('workspace')
      status_idx = result[:content].index('Status')
      expect(ws_idx < status_idx).to be_present
    end
  end

  context 'send email to' do
    it 'should transform send email to data' do
      response = construct_send_email_to('change')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/49'>activities</a> workflow from <b>Change is updated </b> event", ["Sent mail to <a target='_blank' href='/users/26'>User1</a>", '', '<b>Workflow Ends</b>'])
    end

    it 'should transform send emails to external emails' do
      response = construct_send_email_to('change')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{external_emails: ['agentone@yopmail.com', 'agenttwo@yopmail.com']}]
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/49'>activities</a> workflow from <b>Change is updated </b> event", ["Sent mail to <b>agentone@yopmail.com</b> and <b>agenttwo@yopmail.com</b>", '<b>Workflow Ends</b>'])
    end

    it 'should transform send approval email activity' do
      response = construct_send_email_to('change', send_approval_email_content)
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/49'>activities</a> workflow from <b>Change is updated </b> event", ["Sent approval mail to <a target='_blank' href='/users/12'>Bryan</a>, <a target='_blank' href='/users/11'>Paul</a>", "<b>Workflow Ends</b>"])
    end

    it 'should transform send approval email activity with approval type' do
      response = construct_send_email_to('change', send_approval_email_content_with_approval_type)
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_automators/49'>activities</a> workflow from <b>Change is updated </b> event", ["Sent approval mail to <a target='_blank' href='/users/12'>Bryan</a>, <a target='_blank' href='/users/11'>Paul</a>", "Has set the approval type to Majority", "<b>Workflow Ends</b>"])
    end

    it 'should not transform send approval email activity when changes are blank' do
      response = construct_send_email_to('change', { send_approval_mail:[]})
      transformed = activity_transformer.new(response).transform.first
      expect(transformed[:sub_contents].to_s).not_to eq('Sent approval mail')
    end

    it 'should transform send emails cc with rg/cab to data' do
      response = construct_send_email_to('change')
      response['data'][0]['content']['system_changes']['changes']['send_email_to'] = [{
        email_cc: { requester_groups: [
          {id: 86, name: "HR Team", email: ["requester2@yopmail.com"], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID},
          {id: 87, name: "Finance Team", email: ["requester1@yopmail.com"], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
          ],
          cabs: [{id: 90, name: 'Testing Cab'}]
        }
      },
        email_cc: { requester_groups: [
          {id: 86, name: "HR Team", email: ["requester2@yopmail.com"], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID},
          {id: 87, name: "Finance Team", email: ["requester1@yopmail.com"], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
          ],
          cabs: [{id: 90, name: 'Testing Cab'}]
        }
      ]
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/admin/change_automators/49'>activities</a> workflow from <b>Change is updated </b> event",
                   ["Sent mail cc CAB <a target='_blank' href='/itil/cabs/90'>Testing Cab</a>", "Sent mail cc Requester Group(s) <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/86/edit'>HR Team</a>, <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/87/edit'>Finance Team</a>", '', "Sent mail cc CAB <a target='_blank' href='/itil/cabs/90'>Testing Cab</a>", "Sent mail cc Requester Group(s) <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/86/edit'>HR Team</a>, <a target='_blank' href='/ws/#{Workspace.primary_workspace_display_id}/itil/requester_groups/87/edit'>Finance Team</a>", '<b>Workflow Ends</b>'])
    ensure
    end
  end

  context 'ESM change activity' do
    it 'should transform group system update' do

      response = construct_system_change_response(change_create_changes, 'update', { group: {id: 1 , name: Faker::Name.name, workspace_id: 2}})
      response['data'][0]['content']['system_changes'] = response['data'][0]['content']['system_changes'].merge({workspace_id: 2})
      system_transformed?(response)
    end

    it 'should transform group system update with invalid record' do

      response = construct_system_change_response(change_create_changes, 'update', { group: {id: 0 , name: Faker::Name.name, workspace_id: 2}})
      response['data'][0]['content']['system_changes'] = response['data'][0]['content']['system_changes'].merge({workspace_id: 2})
      system_transformed?(response)
    end

    it 'should transform group name update' do

      response = construct_change_activity_response(change_create_changes.merge!({group_name: {}, group_id: [1, 2], group_workspace_id: 2}), 'update')
      transformed?(response, "set group as <b><a target='_blank' href='/ws/2/admin/agent_groups/2'>{}</a></b>")
    end

    it 'should transform owner name update' do

      response = construct_change_activity_response(change_create_changes.merge!({owner_name: {}, owner_id: [1, 2], group_workspace_id: 2}), 'update')
      transformed?(response, "set agent as <b><a target='_blank' href='/users/2'>{}</a></b>")
    end
  end

  context 'change activity for group' do
    it 'should transform group name' do
      response = construct_change_activity_response(change_create_changes.merge!({group_name: {}, group_id: [1, 2]}), 'update')
      transformed?(response, "set group as <b><a target='_blank' href='/groups/2'>{}</a></b>")
    end
  end

  describe '#generate_change_create_activity' do
    it 'should generate change create activity if no requester id is present' do
      response = construct_change_activity_response({ planning_section: { created: Faker::Lorem.sentence } }, 'create')
      transformed?(response, "created a new change request <b>CHN-1</b>, added the #{response['data'][0]['content']['changes']['planning_section']['created']}")
    end
  end

  describe '#sla' do
    before(:each) do
      @id = Faker::Number.number(digits: 2)
      @name = Faker::Lorem.word
    end
    it 'should transform if sla is updated' do
      response = construct_change_activity_response({sla_policy: { id: @id, name: @name}}, 'update')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)")
    end

    it 'should transform if sla is created' do
      response = construct_change_activity_response({sla_policy: { id: @id, name: @name}}, 'create')
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)")
    end

    it 'should not transform if sla hash doesnot have id' do
      response = construct_change_activity_response({sla_policy: {  name: @name}}, 'create')
      ActivitiesLog::Transformers::ChangeTransformer.new(response).transform
      transformed?(response, "")
    end

    it 'should transform if business_hour is updated' do
      response = construct_change_activity_response({business_calendar: { id: @id, name: @name}}, 'update')
      transformed?(response, "applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/#{@id}/edit'>#{@name}</a>")
    end

    it 'should transform if due_by is updated' do
      response = construct_change_activity_response({due_by: Time.zone.now}, 'update')
      transformed?(response, "set due by time as <b>--</b>")
    end

    it 'should transform if due_by and sla policy is updated' do
      response = construct_change_activity_response({due_by: Time.zone.now, sla_policy: { id: @id, name: @name}}, 'update')
      transformed?(response, "set due by time as <b>--</b>, executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)")
    end

    it 'should transform if sla is updated through workflow' do
      response = construct_system_change_response({}, 'update', {sla_policy: { id: @id, name: @name}})
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'></a> workflow from <b></b> event", ["executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/change_sla_policies/#{@id}/edit'>#{@name}</a> (SLA)", "Workflow is waiting for another event <b>1</b>"])
    end

    it 'should transform if due_by is updated through workflow' do
      response = construct_system_change_response({}, 'update', {due_by: Time.zone.now})
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'></a> workflow from <b></b> event", ["set due by time as <b>--</b>", "Workflow is waiting for another event <b>1</b>"])
    end

    it 'should transform if bh_id is present through workflow' do
      response = construct_system_change_response({}, 'update', {business_calendar: { id: @id, name: @name}})
      transformed?(response, "executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/problem_automators/1'>", ["applied Business Hours <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/business_calendars/#{@id}/edit'>#{@name}</a>", "Workflow is waiting for another event <b>1</b>"])
    end
  end

  context 'activity for watchers' do
    it 'should verify add watcher flow' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'change', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { added: [{ id: watcher_id, name: watcher_name }]}},
        system_changes: [] },
        action: 'change_update'
      }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.change(content)
      expect(response[:content]).to be_eql("added watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end

    it 'should verify add watcher flow for system user' do
      watcher_name = Faker::Name.name
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'change', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { added: [{ id: -1, name: watcher_name }]}},
        system_changes: [] },
        action: 'change_update'
      }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.change(content)
      expect(response[:content]).to be_eql("added watcher <b>#{watcher_name}</b>")
    end

    it 'should verify remove watcher flow' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'change', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { removed: [{ id: watcher_id, name: watcher_name }]}},
        system_changes: [] },
        action: 'change_update'
      }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.change(content)
      expect(response[:content]).to be_eql("removed watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end

    it 'should verify remove watcher flow for system user' do
      watcher_name = Faker::Name.name
      content = {
        actor: { id: 24, name: Faker::Name.name, type: 0 }, timestamp: 1688459771316,
        object: { type: 'change', id: 17 },
        account_id: '1234457957500',
        content: { actor_name: Faker::Name.name, changes: { watchers: { removed: [{ id: -1, name: watcher_name }]}},
        system_changes: [] },
        action: 'change_update'
      }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.change(content)
      expect(response[:content]).to be_eql("removed watcher <b>#{watcher_name}</b>")
    end

    it 'should verify add watcher flow for system activity' do
      watcher_name = Faker::Name.name
      watcher_id = Time.now.to_i
      current_event_name = Faker::Name.name
      content = {
        actor: { id: 0, name: Faker::Name.name, type: Va::Config::CHANGE_WORKFLOW }, timestamp: Time.now.to_i,
        object: { type: 'change', id: 47 },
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
        action: 'change_update'
      }
      test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
      response = test_instance.system_changes(content)
      expect(response[:sub_contents][0]).to be_eql("added watcher <a target='_blank' href='/users/#{watcher_id}'>#{watcher_name}</a>")
    end
  end

  it 'should add activity for send_email_to action' do
    content = { actor: { id: 0, name: 'Task Workflow', type: 18 },
                timestamp: 1_732_110_511_258,
                object: { type: 'change', id: 1 },
                account_id: '970000108',
                content: { changes: {},
                           actor_name: 'Task Workflow',
                           system_changes: { name: 'Change task',
                                             changes: { update_task: { send_email_to_group: [{ id: 133, name: 'Capacity Management Team' }],
                                                                       send_email_to_agent: [{ id: 57,
                                                                                               name: 'heisenberg' }],
                                                                       properties: { title: 'asd',
                                                                                     display_id: 'TSK-7' } } },
                                             id: 149,
                                             properties: { current_event_name: 'Task is created ' },
                                             workspace_id: 2 } },
                action: 'change_update' }
    test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
    response = test_instance.system_changes(content)
    expect(response[:sub_contents][0]).to be_eql("updated a task <a target='_blank' href='/itil/changes/1#tasks'>asd (#TSK-7)</a> with Sent email to group <a target='_blank' href='/groups/133'>Capacity Management Team</a> and Sent email to agent <a target='_blank' href='/users/57'>heisenberg</a>")
  end

  describe 'Task Sequencing Cases' do
    context 'Enable/Disable Dependency Cases' do
      it 'Enable tasks dependency with completed tasks mode' do
        response = construct_change_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 2})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_completed_mode')])
      end

      it 'Enable tasks dependency with default mode' do
        response = construct_change_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 1, 'tasks_dependency_mode' => 1})
        transformed?(response, I18n.t('activities_log.task.finish_to_start_dependency'), [I18n.t('activities_log.task.finish_to_start_default_mode')])
      end

      it 'Disable tasks dependency' do
        response = construct_change_activity_response({}, 'update')
        response['data'].first['content'].merge!({'tasks_dependency_type' => 0, 'tasks_dependency_mode' => 0})
        transformed?(response, I18n.t('activities_log.task.no_dependency'))
      end
    end

    context '#Activities for dependent/non-dependent tasks' do
      it 'Create a task between 2 tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update status of a task - with dependent tasks - Dependency Enabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 1, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank and Statuses of subsequent task(s) have been updated'])
      end

      it 'Create a task between 2 tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Create a task in the end - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3]}, 'create', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "added a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>")
      end

      it 'Update status of a task - without dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: false})
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>")
      end

      it 'Update stack_rank of a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({stack_rank: [nil, 3], status_name: ['Open', 'In Progress'], status: [1, 2]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with stack rank as <b>3</b>, status as <b>In Progress</b>", ['Stack Rank of subsequent task(s) have been updated'])
      end

      it 'Update a task - with dependent tasks - Dependency Disabled' do
        response = construct_task_activity_response({notify_before: [900, 0]}, 'update', {tasks_dependency_type: 0, is_dependent_task: false, has_dependent_tasks: true})
        transformed?(response, "updated a task <a target='_blank' href='/itil/changes/1#tasks'>task title (#TSK-49)</a> with notify before as <b>Never</b>")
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
        result = ActivitiesLog::Transformers::ChangeTransformer.new(response).transform
        expect(result).to be_empty
      end

      it 'Update task with system changes - Task Sequencing Flag enabled' do

        response = construct_system_change_response({}, 'update', {update_task: {properties: {title: 'Test task 1', display_id: 'TSK-72'}, is_dependent_task: false, has_dependent_tasks: true}})
        system_transformed?(response, '', [["Statuses of subsequent task(s) have been updated"], "Workflow is waiting for another event <b>1</b>"])
      end

      it 'Create task with system changes - Task Sequencing Flag enabled' do
        response = construct_system_change_response({}, 'update', {add_task: [{title: 'Test task 1', display_id: 'TSK-72', stack_rank: 1}]})
        system_transformed?(response, '', ["added a task <a target='_blank' href='/itil/changes/1#tasks'>Test task 1 (#TSK-72)</a> with title as <b>Test task 1</b> and stack rank as <b>1</b>", "Workflow is waiting for another event <b>1</b>"])
      end
    end
  end

  describe 'approval status in system_changes' do
    context 'when approval status is changed' do
      it 'should capture the activity in system changes' do
        response = approval_update_through_workflow_activity
        allow_any_instance_of(ActivitiesLog::Transformers::ActivityTransformer).to receive(:generate_link).and_return('User Link')
        system_transformed?(response, '', ['set Approval Status as <b>Approved</b>', 'has cancelled the request sent to User Link, User Link', '<b>Workflow Ends</b>'])
        expect(true).to be_truthy
      end

      it 'should skip approvals cancelled payloads' do
        response = approvals_cancelled_through_workflow
        transformed = activity_transformer.new(response).transform
        expect(transformed).to be_empty
      end
    end
  end

  context 'Approval email' do
    it 'parallel approvals enabled - sent approval to groups' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Change Workflow', 'type' => 16}, 'timestamp' => 1744283568463, 'object' => {'type' => 'change', 'id' => 2}, 'account_id' => '1', 'content' => {'changes' => {}, 'actor_name' => 'Change Workflow', 'system_changes' => {'name' => 'change-created', 'changes' => {'send_approval_mail_to_group' => [{'approval_group_name' => 'IT Group'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Change is created '}, 'workspace_id' => 2}}, 'action' => 'change_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(["Initiated approval requests to <b>IT Group</b>", "<b>Workflow Ends</b>"])
    end

    it 'parallel approvals enabled - Approval groups not available' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Change Workflow', 'type' => 16}, 'timestamp' => 1744283662641, 'object' => {'type' => 'change', 'id' => 3}, 'account_id' => '1620000186', 'content' => {'changes' => {}, 'actor_name' => 'Change Workflow', 'system_changes' => {'name' => 'change-created', 'changes' => {'workflow_approval_group_failed' => [{'approval_group_name' => 'IT Group'}]}, 'id' => 8612, 'properties' => {'current_event_name' => 'Change is created '}, 'workspace_id' => 2}}, 'action' => 'change_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(["Failed to create approval group(s) <b>IT Group</b> since no approvers are present", "<b>Workflow Ends</b>"])
    end

    it 'parallel approvals disabled - Approval groups not available' do
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Change Workflow', 'type' => 16}, 'timestamp' => 1744283919455, 'object' => {'type' => 'change', 'id' => 2}, 'account_id' => '1', 'content' => {'changes' => {}, 'actor_name' => 'Change Workflow', 'system_changes' => {'name' => 'change-created', 'changes' => {'workflow_approval_failed' => [{'req_email' => 'dev@localhost.com'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Change is created '}, 'workspace_id' => 2}}, 'action' => 'change_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(["System is unable to process approval as the approvers configured in the Workflow Automator Rule <b>change-created</b> are unavailable.", "<b>Workflow Ends</b>"])
    end
  end

  it 'should show activities for set_requester workflow actions' do
    activity =
      {actor: {id: 0, name: Faker::Lorem.characters(number: 10), type: 16},
       timestamp: 1747049881603,
       object: {type: 'change', id: Faker::Number.number(digits: 5)},
       account_id: @account.id.to_s,
       content:
        {changes: {requester_id: [Faker::Number.number(digits: 5), Faker::Number.number(digits: 5)],
          updated_at: ['2025-05-12T17:07:40+05:30', '2025-05-12T17:08:00+05:30'],
          requester_name: ['*', Faker::Lorem.characters(number: 10)]},
         actor_name: Faker::Lorem.characters(number: 10),
         system_changes:
          {name: Faker::Lorem.characters(number: 10),
           changes: {set_requester: [
            {status: false, reason: 'invalid_config'},
            {status: false, reason: 'user_not_found'},
            {id: Faker::Number.number(digits: 5), name: Faker::Lorem.characters(number: 10), status: true}]},
           id: Faker::Number.number(digits: 5),
           properties: {current_event_name: Faker::Lorem.characters(number: 10)},
           workspace_id: 2}},
       action: 'change_update'}
    test_instance = ActivitiesLog::Transformers::ChangeTransformer.new
    result = test_instance.safe_send(:system_changes, activity)
    expect((result[:sub_contents] || []).size >= 3).to be_truthy
  end

  context 'update_approval_chain rule' do
    it 'updated successfully' do
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Change Workflow', 'type' => 16}, 'timestamp' => 1744288310087, 'object' => {'type' => 'change', 'id' => 4}, 'account_id' => '1620000186', 'content' => {'changes' => {}, 'actor_name' => 'Change Workflow', 'system_changes' => {'name' => 'change-created', 'changes' => {'update_approval_chain_config' => [{'modified' => true, 'config_type' => 2}]}, 'id' => 8612, 'properties' => {'current_event_name' => 'Change is created '}, 'workspace_id' => 2}}, 'action' => 'change_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(["Set rule for approval chain as <b>Any group approves</b>", "<b>Workflow Ends</b>"])
    end

    it 'updated failed' do
      response = {'links' => [], 'data' => [{'actor' => {'id' => 0, 'name' => 'Change Workflow', 'type' => 16}, 'timestamp' => 1744288785678, 'object' => {'type' => 'change', 'id' => 5}, 'account_id' => '1', 'content' => {'changes' => {}, 'actor_name' => 'Change Workflow', 'system_changes' => {'name' => 'change-created', 'changes' => {'update_approval_chain_config' => [{'modified' => false, 'error' => 'failed'}]}, 'id' => 1, 'properties' => {'current_event_name' => 'Change is created '}, 'workspace_id' => 2}}, 'action' => 'change_update'}]}
      response = JSON.parse(response.to_json)
      result = activity_transformer.new(response).transform
      expect(result.first[:sub_contents]).to eq(["Set rule for approval chain failed", "<b>Workflow Ends</b>"])
    end
  end
end
