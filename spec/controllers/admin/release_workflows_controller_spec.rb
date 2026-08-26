require 'spec_helper'

describe Admin::ReleaseWorkflowsController do
  include Itil::AdminHelper
  include WorkflowsHelper
  include Itil::PlaceHoldersHelper
  include ApplicationHelper
  include Itil::ReleaseHelper
  include WorkspaceHelper

  setup :activate_authlogic
  let(:workflows_type) { "#{controller.send :module_type}_workflows" }
  let(:module_name) { 'release'.freeze }

  before(:each) do
    login_admin
    @workflow1 = create_workflow({ account_id: @account.id, module_id: 4 })
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                 wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                 flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
                 nodes: [
                     filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                 ]
               }]
    }
    @workflow_with_first_cond = create_consolidated_workflow(workflow_hash)
    workflow_hash = {
      name: 'Set impact as high when ticket is created with two events', description: 'attachments testing',
      status: Workflow::STATES[:draft], position: nil, module_id: 4, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                flow: { 1 => 20001, 20001 => { 1 => 40001 }, 40001 => 2 }, label: 'State changed',
                nodes: [
                    filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
                    action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                ]
              },
              {wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]}, flow: {} , label: 'Ticket Automtor' }
            ]
    }
    @workflow_with_two_events = create_consolidated_workflow(workflow_hash)
    @webreq_workflow = create_workflow({ account_id: @account.id, module_id: 4})
    @webreq_workflow.reload
    @workflow_expression = create_workflow({ account_id: @account.id, module_id: 4 })
    @workflow_expression.reload
    @workflow_parser = create_workflow({ account_id: @account.id, module_id: 4 })
    @workflow_parser.reload
  end

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @account.features.business_object.create
    create_custom_field('release', {field_type: 'custom_date'})
    @wf_associated_asset ||= create_workflow({ account_id: @account.id, module_id: 4 })
    @wf_associated_asset.reload
    @account.release_fields.custom_fields.destroy_all
    @workflow_timer ||= create_workflow({ account_id: @account.id, module_id: 4 })
    @workflow_timer.reload
  end

  it_should_behave_like :AutomatorActions, {slack_pagerduty: false, associated_ci_condition: true, itam_reader_node: true}
  it_should_behave_like :SubflowValidations, { current_module_id: 4, slack_pagerduty: false }
  it_should_behave_like :LoopSubflowValidations, { current_module_id: 4 }

  context 'when itam_powered_from_device42 is enabled' do
    before_all do
       Account.current.enable_itam_powered_from_device42!
       @release = create_release
       @release.priority = Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low]
       @release.status = Itil::ReleaseConstants::OPEN
       @release.release_type = Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:minor]
       @release.save
       @release1 = create_release
       @release1.priority = Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:low]
       @release1.status = Itil::ReleaseConstants::OPEN
       @release1.release_type = Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:minor]
       @release1.save
    end

    it 'should trigger release workflow when d42 associated asset is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:medium] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @release.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
      end

      expect(@release.reload.priority).to be_eql(Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    ensure
      wf&.destroy
    end

    it 'should trigger release workflow when d42 associated device is added' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'status', Itil::ReleaseConstants::INPROGRESS )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @release.update({'device42_cmdb_requests_attributes' => {'device_ids' => [1, 2] }})
      end

      expect(@release.reload.status).to be_eql(Itil::ReleaseConstants::INPROGRESS)
    ensure
      wf&.destroy
    end

    it 'should trigger release workflow when d42 associated resource is added' do
       workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'release_type', Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @release.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
      end

      expect(@release.reload.release_type).to be_eql(Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard])
    ensure
      wf&.destroy
    end

    it 'should trigger release workflow when d42 associated business_service is added' do
       workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 40001 => {c: '2', r: '1'} },
        events: [{
                 wf_node: 1, data: { events: [{ name: 'associated_d42_business_service_added'}] }, flow: { 1 => 40001 }, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'release_type', Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard] )
                 ]
        }]
      }
      wf = create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        @release.update({'device42_cmdb_requests_attributes' => {'businessapp_ids' => [1, 2] }})
      end

      expect(@release.reload.release_type).to be_eql(Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard])
    ensure
      wf&.destroy
    end

    context 'validate filter condition' do

      it 'should trigger release workflow when d42 associated assets condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_asset_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'release', 'associated_d42_asset_ids', 'includes_any', %w(1 2), 'Associated Inventory Assets'),
                     action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'priority', Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:medium] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @release1.update({'device42_cmdb_requests_attributes' => {'asset_ids' => [1, 2] }})
        end

        expect(@release1.reload.priority).to be_eql(Itil::ReleaseConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
      ensure
        wf&.destroy
      end

      it 'should trigger release workflow when d42 associated devices condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_device_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'release', 'associated_d42_device_ids', 'does_not_include', %(1 2), 'Associated Inventory Devices'),
                     action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'status', Itil::ReleaseConstants::INPROGRESS )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @release1.update({'device42_cmdb_requests_attributes' => {'device_ids' => [3, 4] }})
        end

        expect(@release1.reload.status).to be_eql(Itil::ReleaseConstants::INPROGRESS)
      ensure
        wf&.destroy
      end

      it 'should trigger release workflow when d42 associated resources condition matches' do
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'} },
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'release', 'associated_d42_resource_ids', 'is_not_empty', nil, 'Associated Inventory Resources'),
                     action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'release_type', Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard] )
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @release1.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@release1.reload.release_type).to be_eql(Itil::ReleaseConstants::TYPE_KEYS_BY_TOKEN[:standard])
      ensure
        wf&.destroy
      end

      it 'should trigger release workflow when d42 associated business_services condition matches' do
        planned_end_date = (DateTime.now + 12.days).utc.iso8601
        workflow_hash = {
          name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
          status: Workflow::STATES[:active], position: nil, module_id: 4, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c:'2', r:'1'}, 40001 => {c: '3', r: '1'}},
          events: [{
                   wf_node: 1, data: { events: [{ name: 'associated_d42_resource_added'}] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
                   nodes: [
                     filter_hash(20001, :any, 'release', 'associated_d42_business_service_ids', 'is_empty', nil, 'Associated Inventory business_services'),
                     action_hash(40001, 'release', Faker::Lorem.sentence(word_count: 1), 'planned_end_date', planned_end_date)
                   ]
          }]
        }
        wf = create_consolidated_workflow(workflow_hash)

        Sidekiq::Testing.inline! do
          @release1.update({'device42_cmdb_requests_attributes' => {'resource_ids' => [1, 2] }})
        end

        expect(@release1.reload.planned_end_date).to be_eql(Time.zone.parse(planned_end_date))
      ensure
        wf&.destroy
      end

    end

    after(:all) do
       Account.current.clear_itam_powered_from_device42!
    end
  end

  context 'Placeholders test' do
    it 'should show the planned attributes placeholders with exp node' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = release_placeholders
        nested_vals = [[['{{release.planned_start_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Release)}_iso", 'planned_start_date_iso']], [['{{release.planned_end_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Release)}_iso", 'planned_end_date_iso']]]
        expect(placeholders[:release_fields]).to include(['{{release.planned_start_date}}', I18n.t('itil.release.fields.planned_start_date'), I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Release), 'planned_start_date', { nested: nested_vals[0] }])
        expect(placeholders[:release_fields]).to include(['{{release.planned_end_date}}', I18n.t('itil.release.fields.planned_end_date'), I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Release), 'planned_end_date', { nested: nested_vals[1] }])
      end
    end

    it 'should show the planned attributes placeholders with exp node' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
        placeholders = release_placeholders
        nested_vals = [
          [['{{release.planned_start_date_iso}}', 'Planned Start Date ISO', 'Release planned start date_iso', 'planned_start_date_iso']],
          [['{{release.planned_end_date_iso}}', 'Planned Start Date ISO', 'Release planned end date_iso', 'planned_end_date_iso']]
        ]
        expect(placeholders[:release_fields]).to include(['{{release.planned_start_date}}', I18n.t('itil.release.fields.planned_start_date'), I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Release), 'planned_start_date', { nested: nested_vals[0] }])
        expect(placeholders[:release_fields]).to include(['{{release.planned_end_date}}', I18n.t('itil.release.fields.planned_end_date'), I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Release), 'planned_end_date', { nested: nested_vals[1] }])
      end
    end

    it 'should not show the planned attributes placeholders' do
      begin
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
        placeholders = release_placeholders
        nested_vals = [[['{{release.planned_start_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Release)}_iso", 'planned_start_date_iso']], [['{{release.planned_end_date_iso}}', "#{I18n.t('itil.release.fields.planned_start_date')} ISO", "#{I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Release)}_iso", 'planned_end_date_iso']]]
        expect(placeholders[:release_fields]).not_to include(['{{release.planned_start_date}}', I18n.t('itil.release.fields.planned_start_date'), I18n.t('itil.email_notifications.placeholders.planned_start_date', module: :Release), 'planned_start_date', { nested: nested_vals[0] }])
        expect(placeholders[:release_fields]).not_to include(['{{release.planned_end_date}}', I18n.t('itil.release.fields.planned_end_date'), I18n.t('itil.email_notifications.placeholders.planned_end_date', module: :Release), 'planned_end_date', { nested: nested_vals[1] }])
      end
    end
  end

  context 'when CMDB Feature is not present' do
    it 'should return release_events_def without associated_asset_added' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:release)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
      release_events_def_obj = wf_automation_obj.send(:release_events_def)
      expect(release_events_def_obj.any? { |f| f[0] == :associated_asset_added }).to be(false)
    end
  end

  context 'Release events def when Cmdb feature is enabled' do

    before(:each) do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
    end

    it 'should return release_events_def with all events for D42 world when itam_powered_from_device42 is enabled' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:release)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
      allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

      release_events_def_obj = wf_automation_obj.send(:release_events_def)

      events_def = release_events_def_obj.collect { |f| f[0] }
      expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added]
      expect(expected_events.all? { |e| events_def.include?(e) }).to be(true)
    end

    it 'should not return events applicable for d42 world when itam_powered_from_device42 is not enabled' do
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      allow(wf_automation_obj).to receive(:module_type).and_return(:release)
      allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
      allow(wf_automation_obj).to receive(:msp_enabled?).and_return(false)

      release_events_def_obj = wf_automation_obj.send(:release_events_def)

      events_def = release_events_def_obj.collect { |f| f[0] }
      not_expected_events = [:associated_d42_asset_added, :associated_d42_device_added, :associated_d42_resource_added, :associated_d42_business_service_added]
      expect(not_expected_events.none? { |e| events_def.include?(e) }).to be(true)
      expect(events_def.any? { |f| f == :associated_asset_added }).to be(true)
    end
  end

  describe 'watcher' do
    context 'when ember release' do
      before(:each) do
        @wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(@wf_automation_obj).to receive(:current_account).and_return(Account.current)
        allow(@wf_automation_obj).to receive(:module_type).and_return(:release)
        allow(@wf_automation_obj).to receive(:department_search_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
        allow(@wf_automation_obj).to receive(:msp_content_change).and_return('testing')
        allow(@wf_automation_obj).to receive(:task_fields).and_return('testing')
      end

      it 'should verify feature is present' do
        release_action_def_obj = @wf_automation_obj.send(:release_actions_def)
        expect(release_action_def_obj.any? { |f| f[:name] == :add_itil_watcher }).to be(true)
      end
    end

    context 'verify workflow actions' do
      before(:each) do
        @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['release']).destroy_all
        @workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['release'] })
        @user_id = @account.agents.sample.user_id
      end

      it 'should verify add single watcher workflow execution flow' do
        create_params = { target: 'release', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Release is created', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: @user_id }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          rel = create_release
          expect(rel.watchers.collect(&:user_id)).to be_eql([@user_id])
        end
      end

      it 'should verify add multiple watcher workflow execution flow' do
        user = add_test_agent(@account)
        watchers = [@user_id, user.id]
        create_params = { target: 'release', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Release is created', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: watchers }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          rel = create_release
          expect(rel.watchers.collect(&:user_id)).to be_eql(watchers)
        end
      end

      it 'should verify watcher workflow execution flow if watchers is not sent' do
        create_params = { target: 'release', performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], event_label: 'Release is created', node_label: 'add itil watcher', event: { name: 'itil_action', value: 'create' }, action: { name: 'add_itil_watcher', value: nil }}
        update_workflow(@workflow, create_params)
        @workflow.reload
        Sidekiq::Testing.inline! do
          rel = create_release
          expect(rel.watchers.collect(&:user_id)).to be_eql([])
        end
      end
    end
  end
end
