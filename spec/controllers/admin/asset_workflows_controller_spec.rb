require 'spec_helper'

describe Admin::AssetWorkflowsController do
  include WorkflowsHelper
  include Itil::AdminHelper
  include Cmdb::CmdbTestHelper
  include GroupHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper
  include Itil::PlaceHoldersHelper
  include Cmdb::DiscoveryHelper
  include WorkspaceHelper

  setup :activate_authlogic
  let(:workflows_type) { 'configitem_workflows'.freeze }
  let(:module_name) { 'config_item'.freeze }

  before(:each) do
    login_admin

    @workflow1 = create_workflow({ account_id: @account.id, module_id: 5 })
    workflow_hash = {
      name: 'Set impact as high when ticket is created', description: 'attachments testing',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                 wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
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
      status: Workflow::STATES[:draft], position: nil, module_id: 5, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
                wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": "ticket_action", "value": "create"]},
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
    @webreq_workflow = create_workflow({ account_id: @account.id, module_id: 5 })
    @webreq_workflow.reload
    @workflow_expression = create_workflow({ account_id: @account.id, module_id: 5 })
    @workflow_expression.reload
    @workflow_parser = create_workflow({ account_id: @account.id, module_id: 5 })
    @workflow_parser.reload
    @workflow_timer = create_workflow({ account_id: @account.id, module_id: 5 })
    @workflow_timer.reload
  end

  before_all do
    ActsAsTenant.current_tenant = @account

    @account.features.workflow.create
    @hardware_ci_type_id = @account.ci_types.hardware.id
  end

  it_should_behave_like :AutomatorActions, { slack_pagerduty: false, asset_workflow: true }

  describe '#module_type' do
    it 'returns :asset by default' do
      expect(controller.send(:module_type)).to eq(:asset)
    end

    it 'returns overridden module type when set' do
      controller.instance_variable_set(:@overriden_module_type, :custom_type)
      expect(controller.send(:module_type)).to eq(:custom_type)
      controller.remove_instance_variable(:@overriden_module_type)
    end
  end

  context 'Asset workflow specific cases' do

  after(:each) do
    @account.workflows.configitem_workflows.destroy_all
  end

  it 'should trigger workflow when asset is created and set location' do
    location = create_location
    workflow_hash = {
        name: 'set location on asset creation', description: 'set location when an asset is created.',
        status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events:[{ name:'asset_action', value:'create' }] }, flow: { 1=>40001 }, label: 'Asset is created.',
          nodes: [ action_hash(40001, 'asset', 'set location', 'location_id', location.id) ]
        }]
      }
    workflow = create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ci = create_config_item
      expect(ci.reload.location_id).to eql(location.id)
      ci.destroy
      location.destroy
    end
  end

  context 'when fst_data_migration is enabled' do
    let(:location) { create_location }

    before do
      workflow_hash = {
        name: 'set location on asset creation', description: 'set location when an asset is created.',
        status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1, data: { events:[{ name:'asset_action', value:'create' }] }, flow: { 1 => 40001 }, label: 'Asset is created.',
                   nodes: [ action_hash(40001, 'asset', 'set location', 'location_id', location.id) ]
                 }]
      }
      create_consolidated_workflow(workflow_hash)
      Current::StatusPage.fst_data_migration!
    end

    context 'when asset is created' do
      it 'does not trigger workflow to set location' do
        Sidekiq::Testing.inline! do
          ci = create_config_item
          expect(ci.reload.location_id).to be_nil
        end
      end
    end
  end

  it 'should trigger workflow when asset is created and set a date field' do
    current_time = Time.zone.now
    node = action_hash(40001, 'asset', 'set ', "acquisition_date_#{@hardware_ci_type_id}", current_time, 'custom_date', 'custom_field')
    node[:data][:actions][0][:date_field] = 'true'
    workflow_hash = {
        name: 'set date fields on asset creation', description: 'set date fields when an asset is created.',
        status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events:[{ name:'asset_action', value:'create' }] }, flow: { 1 => 40001 }, label: 'Asset is created.',
          nodes: [ node ]
        }]
      }
    create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ci = create_config_item({ci_type_id: @hardware_ci_type_id})
      acq_date = ci.reload.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.acq_date_field)
      expect(acq_date.to_s).to eql(current_time.to_s)
      ci.destroy
    end
  end

  it 'should trigger workflow when acquisition date is updated and set impact as high' do
    new_date = Time.zone.now + 1.day
    workflow_hash = {
      name: 'Set impact as high when acquisition date is updated', description: 'asset impact is set to high when acquisition date is changed',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: "acquisition_date_#{@hardware_ci_type_id}", field_type: 'custom_date' }] }, flow: { 1 => 40001 }, label: 'Acquisition date changed',
          nodes: [
            action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
          ]
        }]
    }
    create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low] })
    Sidekiq::Testing.inline! do
      ci.update({ level_field_attributes: {"acquisition_date_#{@hardware_ci_type_id}": new_date} }.with_indifferent_access)
      expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
    end
  end

  it 'should not trigger workflow for malformed date event trigger' do
    new_date = Time.zone.now + 1.day
    workflow_hash = {
      name: 'Set impact as high when acquisition date is updated with malformed config', description: 'workflow should not trigger with malformed date event',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: "acquisition_date_#{@hardware_ci_type_id}", value: "3 Nov, 2025" }] }, flow: { 1 => 40001 }, label: 'Acquisition date changed with malformed config',
          nodes: [
            action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
          ]
        }]
    }
    create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low] })
    Sidekiq::Testing.inline! do
      ci.update({ level_field_attributes: {"acquisition_date_#{@hardware_ci_type_id}": new_date} }.with_indifferent_access)
      # Workflow should NOT trigger because the event is malformed (missing field_type: 'custom_date')
      expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low])
    end
  end

  it 'should trigger workflow when asset is created and set location and map workflow source' do
    location = create_location
    workflow_hash = {
      name: 'set location on asset creation', description: 'set location when an asset is created.',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
                 wf_node: 1, data: { events:[{ name:'asset_action', value:'create' }] }, flow: { 1 => 40001 }, label: 'Asset is created.',
                 nodes: [ action_hash(40001, 'asset', 'set location', 'location_id', location.id) ]
               }]
    }
    create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ci = create_config_item
      expect(ci.reload.location_id).to eql(location.id)
      expect(ci.sources.pluck(:name)).to eql(%w(User Workflow))
      ci.destroy
      location.destroy
    end
  end

  it 'should trigger workflow for asset update and set group' do
    group = create_group(@account)
    workflow_hash = {
      name: 'Update group', description: '', status: Workflow::STATES[:active],
      position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1=> 40001 }, label: 'Asset updated',
        nodes:[ action_hash(40001, 'asset', 'update group id', 'group_id', group.id) ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    dept = create_department
    ci = create_config_item
    Sidekiq::Testing.inline! do
      ci.update_attribute(:department_id, dept.id)
      expect(ci.reload.group_id).to eql(group.id)
      ci.destroy
      dept.destroy
      group.destroy
    end
  end

  context 'when fst_data_migration is enabled' do
    let(:group) { create_group(@account) }
    let(:name) { Faker::Lorem.word }
    let(:ci) { create_config_item }

    before do
      workflow_hash = {
        name: 'Update group', description: '', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 40001 }, label: 'Asset updated',
                   nodes:[ action_hash(40001, 'asset', 'update group id', 'group_id', group.id) ]
                 }]
      }
      create_consolidated_workflow(workflow_hash)
      Current::StatusPage.fst_data_migration!
    end

    context 'when asset is updated' do
      it 'does not trigger workflow to set group' do
        Sidekiq::Testing.inline! do
          ci.update(name: name)
          expect(ci.reload.group_id).not_to eq(group.id)
        end
      end
    end
  end

  it 'should set asset state as IN STOCK when used by is none' do
    workflow_hash = {
      name: 'Set Asset state as IN STOCK', description: 'asset state moved to IN STOCK when user returns the asset',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: 'user_id' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Used by is changed',
          nodes: [
            filter_hash(20001, :any, 'asset', 'user_id', 'is', '', 'user id is none'),
            action_hash(40001, 'asset', 'set state as IN STOCK', "asset_state_#{@hardware_ci_type_id}", Cmdb::CmdbHelper::IN_STOCK.to_s, 'custom_dropdown', 'custom_field' )
          ]
        }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    user = add_new_user(@account)
    ci = create_config_item({ user_id: user.id, ci_type_id: @hardware_ci_type_id })
    Sidekiq::Testing.inline! do
      ci.update_attribute(:user_id, nil)
      expect(ci.reload.asset_state).to eql(Cmdb::CmdbHelper::IN_STOCK)
      user.destroy
      ci.destroy
    end
  end

  it 'should set impact impact as high if end_of_life is updated to current_date' do
    current_date = Time.zone.now.to_date.strftime(@account.date_type(:short_day_separated))
    workflow_hash = {
      name: 'Set imapct as high', description: 'set impact impact as high if end_of_life is set to current_date',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: 'end_of_life' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'End of life is updated',
          nodes: [
            filter_hash(20001, :any, 'asset', 'end_of_life', 'is', current_date, 'Asset fields.end of life is curren_date', nil, nil, nil, {multilevel_key: 'Asset Fields', multilevel_label: 'Asset Fields.End of Life'}),
            action_hash(40001, 'asset', 'set imapct as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
          ]
        }]
    }
    create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ci_type_id: @hardware_ci_type_id, impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low], end_of_life: Time.zone.yesterday})
    Sidekiq::Testing.inline! do
      ci.update(end_of_life: current_date)
      expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
    end
    ensure
      ci.destroy
  end

  it 'should trigger workflow for location changed from-to event and set impact as high' do
    workflow_hash = {
      name: 'Set impact as high when location is changed', description: 'asset impact is set to high when location is changed',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: 'location_id', from: '--', to: '--' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            filter_hash(20001, :any, 'asset', 'impact', 'is_not', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high], 'impact is not high'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
          ]
        }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    location = create_location
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id })
    Sidekiq::Testing.inline! do
      ci.update_attribute(:location_id,location.id)
      expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
      ci.destroy
      location.destroy
    end
  end

  it 'should trigger workflow for particular value change in group and set used by' do
    computer_ci_type_id = @account.ci_types.computer.id
    group1 = create_group(@account)
    group2 = create_group(@account)
    user = add_new_user(@account)
    workflow_hash = {
      name: 'Trigger for group change', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: computer_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { events: [{ name: 'group_id', from: group1.id, to: group2.id }] }, flow: { 1 => 40001 }, label: 'Group changed',
        nodes: [ action_hash(40001, 'asset', 'update user', 'user_id', user.id) ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: computer_ci_type_id, name: 'old_name', group_id: group1.id })
    Sidekiq::Testing.inline! do
      ci.update_attribute(:group_id,group2.id)
      expect(ci.reload.user_id).to eql(user.id)
      ci.destroy
      group1.destroy
      group2.destroy
      user.destroy
    end
  end

  it 'should update custom text for depatment changed event' do
    custom_text = create_ci_type_field({ci_type_id: @hardware_ci_type_id})
    dept = create_department
    workflow_hash = {
      name: 'Update custom text field', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { events: [{ name: 'department_id' }] }, flow: { 1 => 40001 }, label: 'Department is changed',
        nodes: [action_hash(40001, 'asset', 'update custom text', custom_text.name, 'department updated', 'custom_text', 'custom_field')]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id })
    Sidekiq::Testing.inline! do
      ci.update_attribute(:department_id, dept.id)
      expect(ci.reload.level_fields_hash[custom_text.name]).to eql('department updated')
      ci.destroy
      dept.destroy
      custom_text.destroy
    end
  end

  it 'should evaluate node based on lookup field configured' do
    @hardware = @account.ci_types.hardware
    @product = create_itil_product(ci_type_id: @hardware.id, status: 1)
    @vendor = create_itil_vendor(@product.id)
    lookup_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})
    user = @account.agents.sample
    user2 = @account.agents.sample
    workflow_hash = {
      name: 'Set lookup field when asset is created', description: 'lookup field needs to be set during asset creation', status: Workflow::STATES[:active],
      position: nil, module_id: 5, additional_config: { asset_type_id: @hardware.id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'create'}]}, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Asset created',
          nodes: [
            filter_hash(20001, :any, 'asset', "#{lookup_field.name}", 'includes_any', [user.id.to_s], Faker::Lorem.sentence(word_count: 1), lookup_field.field_type, :lookup_fields),
            action_hash(40001, 'asset', 'set user', 'user_id', user2.id) ]
        }]
    }
    @workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
    Sidekiq::Testing.inline! do
      ci = create_config_item(ci_type_id: @hardware.id, level_field_attributes: ({ "#{lookup_field.name}": user.name}))
      expect(JSON.parse(response.body)['item']['data']['actions'][0]['user_name']).to eql(user2.name)
      ci.destroy
      lookup_field.destroy
    end
  end

  it 'should show name of the user for used by value in the nodes' do
    user = add_new_user(@account)
    workflow_hash = {
      name: 'Set user when asset is created', description: 'User needs to be set during asset creation', status: Workflow::STATES[:active],
      position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'create'}]}, flow: { 1 => 40001 }, label: 'Asset created',
          nodes: [ action_hash(40001, 'asset', 'set user', 'user_id', user.id) ]
        }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: workflow.id, wf_node: 40001, stage_id: 1 }
    expect(JSON.parse(response.body)["item"]["data"]["actions"][0]["user_name"]).to eql(user.name)
    user.destroy
  end

  context "disable asset discovery" do

    before_all do
      @computer_ci_type_id = @account.ci_types.computer.id
      @cloud_ci_type_id = @account.ci_types.cloud.id
    end

    it 'should trigger workflow to disable discovery for asset state changed from-to event and set is_discovery_enabled as false for hardware asset' do
      workflow_hash = {
        name: 'Disable Discovery when asset state is changed', description: ' is_discovery_enabled is set to false when asset state is changed', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_state_3', from: '--', to: '2' }, { name: 'asset_state_3', from: '--', to: '5' }] }, flow: { 1 => 40001 }, label: 'Asset state updated',
          nodes:[ action_hash(40001, 'asset', 'Disable Asset Discovery', 'disable_asset_discovery', nil) ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, usage_type: 1 })
      Sidekiq::Testing.inline! do
        ci.update({ level_field_attributes: {"asset_state_#{@hardware_ci_type_id}": 2} }.with_indifferent_access)
        expect(ci.reload.is_discovery_enabled).to be(false)
        ci.destroy
      end
    end

    it 'should trigger workflow to disable discovery for asset state changed from-to event and set is_discovery_enabled as false for computer asset' do
      workflow_hash = {
        name: 'Disable Discovery when asset state is changed', description: ' is_discovery_enabled is set to false when asset state is changed', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @computer_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_state_3', from: '--', to: '2' }, { name: 'asset_state_3', from: '--', to: '5' }] }, flow: { 1 => 40001 }, label: 'Asset state updated',
          nodes:[ action_hash(40001, 'asset', 'Disable Asset Discovery', 'disable_asset_discovery', nil) ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @computer_ci_type_id, usage_type: 1 })
      Sidekiq::Testing.inline! do
        ci.update({ level_field_attributes: {"asset_state_#{@hardware_ci_type_id}": 2} }.with_indifferent_access)
        expect(ci.reload.is_discovery_enabled).to be(false)
        ci.destroy
      end
    end

    it 'should disable asset discovery when department is updated on cloud asset ' do
      department = create_department
      workflow_hash = {
        name: 'Disable Asset Discovery', description: 'disable discovery when department is updated', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @cloud_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'department_id'}]}, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Department field updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'department_id', 'is', department.id, 'Department  updated'),
            action_hash(40001, 'asset', 'Disable Asset Discovery', 'disable_asset_discovery', nil)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @cloud_ci_type_id })
      Sidekiq::Testing.inline! do
        ci.update(department_id: department.id)
        expect(ci.reload.is_discovery_enabled).to be(false)
        ci.destroy
        department.destroy
      end
    end
  end

  it 'should show nested field labels in the workflow show page' do
    aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm]).id
    nested_field = create_nested_custom_field({ ci_type_id: aws_vm_ci_type_id })
    workflow_hash = {
      name: 'Nested field event', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: aws_vm_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events:[{
        wf_node: 1, data: { events: [{ name: "#{nested_field.name}", from: '--', to: '--'}] }, flow: { 1 => 40001 }, label: 'Nested field changed',
        nodes: [ action_hash(40001, 'asset', 'set impact', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]) ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :show, format: :html, params: { id: workflow.id }
    response.body.should =~ /#{nested_field.nested_fields.first.label}/
    nested_field.destroy
  end

  it 'should show nested field labels in the workflow show page with hr_data_management_enabled' do
    aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm]).id
    nested_field = create_nested_custom_field({ ci_type_id: aws_vm_ci_type_id })
    workflow_hash = {
      name: 'Nested field event', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: aws_vm_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events:[{
        wf_node: 1, data: { events: [{ name: "#{nested_field.name}", from: '--', to: '--'}] }, flow: { 1 => 40001 }, label: 'Nested field changed',
        nodes: [ action_hash(40001, 'asset', 'set impact', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]) ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :show, format: :html, params: { id: workflow.id }
    response.body.should =~ /#{nested_field.nested_fields.first.label}/
    nested_field.destroy
  end

  it 'should set nested field value through workflow action' do
    aws_vm_ci_type_id = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm]).id
    nested_field = create_nested_custom_field({ ci_type_id: aws_vm_ci_type_id })
    set_nest_value = nested_field.picklist_values.first.value
    location = create_location
    workflow_hash = {
      name: 'Nested in action', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: aws_vm_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events:[{
        wf_node: 1, data: { events: [{ name: 'location_id', from: '--', to: '--' }] }, flow: { 1 => 40001 }, label: 'Location changed',
        nodes: [
          filter_hash(20001, :any, 'asset', 'location_id', 'is', location.id, 'check location'),
          action_hash(40001, 'asset', 'set nested field', "#{nested_field.name}", set_nest_value, 'nested_field', 'custom_field')
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: aws_vm_ci_type_id })
    Sidekiq::Testing.inline! do
      ci.update_attribute(:location_id,location.id)
      expect(ci.reload.level_fields_hash["#{nested_field.name}"]).to eql(set_nest_value)
      ci.destroy
      nested_field.destroy
      location.destroy
    end
  end

  it "should validate asset placeholders with date fields" do
    field_hash = {label: 'Asset Date', field_type: "custom_date", column_name: 'datetime_ci_04', col_type: 'date', name: 'asset_date'}
    field = @account.ci_type_fields.build(field_hash)
    field['ci_type_id'] = @hardware_ci_type_id
    field.save
    placeholders = asset_placeholders(@hardware_ci_type_id)
    assert_equal placeholders[:asset_properties].find { |field| field[0] == "{{asset['asset_date']}}" }, ["{{asset['asset_date']}}", "Asset Date", "", "asset['asset_date']", {nested: [["{{asset['asset_date_iso']}}", "Asset Date ISO", "", "asset['asset_date_iso']"]]}]
    field.destroy
  end

  it "should validate asset placeholders with foreign text" do
    field_hash = {label: 'امتحان', field_type: "custom_date", column_name: 'datetime_ci_04', col_type: 'date', name: 'asset_date'}
    field = @account.ci_type_fields.build(field_hash)
    field['ci_type_id'] = @hardware_ci_type_id
    field.save
    placeholders = asset_placeholders(@hardware_ci_type_id)
    asset_date_field = placeholders[:asset_properties].find { |field| field[0] == "{{asset['امتحان']}}" }
    assert_equal asset_date_field[1], 'امتحان', "The label for asset_date should be 'امتحان'"
    field.destroy
  end

  it 'should show names of all users when multiple users are compared in condition node' do
    user1 = add_new_user(@account)
    user2 = add_new_user(@account)
    workflow_hash ={
      name: 'Check for users', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
      events:[{
        wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Asset updated',
        nodes:[
          filter_hash(20001, :any, 'asset', 'user_id', 'includes', [user1.id, user2.id], 'check user'),
          action_hash(40001, 'asset', 'update serial number', "serial_number_#{@hardware_ci_type_id}", 'SER1234IAL')
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: workflow.id, wf_node: 20001, stage_id: 1 }
    user_names_array = JSON.parse(response.body)["item"]["data"]["any"][0]["user_name"].flatten
    expect(user_names_array[1]).to eql(user1.name)
    expect(user_names_array[3]).to eql(user2.name)
    user1.destroy
    user2.destroy
  end

  it 'should check reader data while having asset usedby in rhs and lhs' do
    workflow_hash = {
      name: 'Check for used by', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { },
      events:[{
        wf_node: 1, data: { events: [{ name: 'impact', from: '--', to: '--' }] }, flow: { 1 => 60003 }, label: 'Impact is changed from any to any ',
        nodes:[
          reader_hash(60003, :all, 'asset_fields', 'Read from assets', 'user_id', 'is', 'user_id', 'assets', '3', 'asset_fields')
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: workflow.id, wf_node: 60003, stage_id: 1 }
    expect(response.status).to be(200)
    expect(JSON.parse(response.body)["item"]["wf_node"]).to be(60003)
  end

  it 'should check reader data while having asset usedby in rhs and lhs where rhs is an array' do
    workflow_hash = {
      name: 'Check for used by', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
      additional_config: { },
      events:[{
        wf_node: 1, data: { events: [{ name: 'impact', from: '--', to: '--' }] }, flow: { 1 => 60003 }, label: 'Impact is changed from any to any ',
        nodes:[
          reader_hash(60003, :all, 'asset_fields', 'Read from assets', 'user_id', 'is_in', ['user_id'], 'assets', '3', 'asset_fields')
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    get :node_info, format: :json, params: { id: workflow.id, wf_node: 60003, stage_id: 1 }
    expect(response.status).to be(200)
    expect(JSON.parse(response.body)["item"]["wf_node"]).to be(60003)
  end

  it 'should trigger workflow for event with nested dropdown and set impact as high' do
    nested_field = create_nested_custom_field({ ci_type_id: @hardware_ci_type_id })
    workflow_hash = {
      name: 'Nested in event', description: 'Nested in event desc',
      status: Workflow::STATES[:active], position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: "#{nested_field.name}", from: '--', rule_type: [ 'nested_rule', 'nested_rule'], from_nested_rules: [{ name: "#{nested_field.nested_fields.first.name}", value: '--'},{ name: "#{nested_field.nested_fields.second.name}", value: '--'}], to: '--' , to_nested_rules:[{ name: "#{nested_field.nested_fields.first.name}", value: '--'},{ name: "#{nested_field.nested_fields.second.name}", value: '--'}], field_type: 'nested_field' , nested_rule: [{ name: "#{nested_field.nested_fields.first.name}",from: '--', to: '--'},{ name: "#{nested_field.nested_fields.second.name}",from: '--', to: '--'}] }] }, flow: { 1 => 40001 }, label: 'Custom nested dropdown changed',
          nodes:[ action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]) ]
        }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id , impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]})
      Current.wf_event_trigger_ids = nil
      ci.cmdb_ci_level_0_field["#{nested_field.column_name}"] = nested_field.picklist_values.first.value
      ci.save
      expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
      ci.destroy
      nested_field.destroy
    end
  end

  it 'should be able to list the custom_lookup field on workflow creation' do
    allow_any_instance_of(Account).to receive(:itam_asset_custom_lookup?).and_return(true)
    @hardware = @account.ci_types.hardware
    workflow = create_workflow({ account_id: @account.id, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id } })
    ci_type_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@hardware_ci_type_id  }", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})
    expect(@account.ci_types.hardware.ci_type_fields.event_fields.detect { |x| x.field_type == 'custom_lookup' }).not_to be_nil
    put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                  token: workflow.updated_at.to_i, data: {events: [{name: ci_type_field.name, field_type: ci_type_field.field_type}]}.to_json}
    expect(response.status).to be_eql(200)
    workflow.reload
    expect(workflow.events).not_to be_nil
    expect(workflow.events.first.data).not_to be_nil
    expect(workflow.events.first.data[:events].first[:name]).to eql(ci_type_field.name)
    get :edit, params: { id: workflow.id }, format: :html
    expect(response.status).to be_eql(200)
    expect(@account.ci_types.hardware.ci_type_fields.event_fields).not_to be_nil
    @account.ci_types.hardware.ci_type_fields.event_fields.each do |field|
      expect(@response.body).to include(field.name)
    end
  end

  it 'should be able to edit workflow with custom_text field update event' do
    ci_type_field = create_ci_type_field({ ci_type_id: @hardware_ci_type_id })
    workflow = create_workflow({ account_id: @account.id, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id } })

    @account.ci_types.hardware.ci_type_fields.event_fields.detect { |x| x.field_type == 'custom_text' }.should_not be_nil

    put :event, format: :json, params: { id: workflow.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                  token: workflow.updated_at.to_i, data: {events: [{name: ci_type_field.name, field_type: ci_type_field.field_type}]}.to_json}
    response.status.should eql(200)
    workflow.reload
    workflow.events.should_not be_nil
    workflow.events.first.data.should_not be_nil
    workflow.events.first.data[:events].first[:name].should be_eql(ci_type_field.name)

    get :edit, params: { id: workflow.id }, format: :html
    response.status.should eql(200)
    response.body.should_not be_nil
    @account.ci_types.hardware.ci_type_fields.event_fields.should_not be_nil
    @account.ci_types.hardware.ci_type_fields.event_fields.each do |field|
      @response.body.should include(field.name)
    end
  end

  it 'should trigger workflow for custom text field updated event' do
    Account.current.ci_type_fields.event_fields.where(field_type: 'custom_text').destroy_all
    create_ci_type_field({ ci_type_id: @hardware_ci_type_id })
    custom_field =  Account.current.ci_type_fields.event_fields.detect { |x| x[:field_type] == 'custom_text' }
    workflow_hash = {
      name: 'Custom text is updated', description: 'Custom text is updated event',
      status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
      events: [{
          wf_node: 1, data: { events: [{ name: custom_field[:name], field_type: :custom_text }] }, flow: { 1 => 40001 }, label: 'Custom text is changed',
          nodes:[ action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]) ]
        }]
    }
    create_consolidated_workflow(workflow_hash)
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id , impact: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]})
    Workflow::ProcessExecution.new.perform({
      current_events: {asset_action: 'update', custom_field[:name] => [nil, Faker::Lorem.characters(number: 10)]},
      account_id: @account.id, mod_id: ci.id, user_id: @agent.id, mod_class: 'Cmdb::ConfigItem', acts_as_tenant: true,
      account_id: Account.current.id, portal_id: Portal.current&.id, wf_event_trigger_ids: [], current_user_id: @agent.id
    })
    expect(ci.reload.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
  end
  end

  context 'Asset remove software installations case' do
    let(:app1) { create_cmdb_application({status: 3, app_type: 1}) }
    let(:app2) { create_cmdb_application({status: 3, app_type: 1}) }

    before_all do
      @aws_vm_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:aws_vm])
      @virtual_machine_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:virtual_machine])
    end

    it 'should destroy software installations associated with hardware asset when asset state is updated to missing or retired' do
      workflow_hash = {
        name: 'Remove software associations from hardware', description: 'remove software associated with hardware asset when asset state is updated to missing or retired', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: "asset_state_#{@hardware_ci_type_id}", from: '--', to: '2' }, { name: 'asset_state_3', from: '--', to: '5' }] }, flow: { 1 => 40001 }, label: 'Asset state updated',
          nodes:[ action_hash(40001, 'asset', 'Remove software associations', 'remove_software_associations', nil) ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent] })
      create_cmdb_application_installation({application_id: app1.id, config_item_id: ci.id})
      create_cmdb_application_installation({application_id: app2.id, config_item_id: ci.id})
      Sidekiq::Testing.inline! do
        ci.update({level_field_attributes: {"asset_state_#{@hardware_ci_type_id}": 2}}.with_indifferent_access)
        expect(ci.reload.application_installations.count).to be(0)
        ci.destroy
      end
    end

    it 'should destroy software installations associated with cloud asset when location is updated' do
      location = create_location
      workflow_hash = {
        name: 'Remove software associations from cloud', description: 'remove software associated with cloud asset  when asset state is updated to missing or retired', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @account.ci_types.cloud.id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'location_id', from: '--', to: location.id }] }, flow: { 1 => 40001 }, label: 'Asset location updated',
          nodes:[ action_hash(40001, 'asset', 'Remove software associations', 'remove_software_associations', nil) ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @aws_vm_type.id })
      create_cmdb_application_installation({application_id: app1.id, config_item_id: ci.id})
      create_cmdb_application_installation({application_id: app2.id, config_item_id: ci.id})
      Sidekiq::Testing.inline! do
        ci.update(location_id: location.id)
        expect(ci.reload.application_installations.count).to be(0)
        ci.destroy
        location.destroy
      end
    end

    it 'should destroy software installations associated with virtual machine when department is updated ' do
      department = create_department
      workflow_hash = {
        name: 'Remove software associations from aws', description: 'remove software associated with aws asset when asset state is updated to missing or retired', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: @virtual_machine_type.id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'department_id'}]}, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'Department field updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'department_id', 'is', department.id, 'Department  updated'),
            action_hash(40001, 'asset', 'Remove software associations', 'remove_software_associations', nil)
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @aws_vm_type.id })
      create_cmdb_application_installation({application_id: app1.id, config_item_id: ci.id})
      create_cmdb_application_installation({application_id: app2.id, config_item_id: ci.id})
      Sidekiq::Testing.inline! do
        ci.update(department_id: department.id)
        expect(ci.reload.application_installations.count).to be(0)
        ci.destroy
        department.destroy
      end
    end
  end

  context 'System trigger' do
    it 'should trigger workflow when text field is updated' do
      Account.current.features.system_trigger_workflow.create
      group = create_group(@account)
      workflow_hash = {
        name: 'Update group', description: '', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 40001 }, label: 'Asset updated',
          nodes:[ action_hash(40001, 'asset', 'update group id', 'group_id', group.id) ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      dept = create_department
      computer_ci_type_id = @account.ci_types.computer.id

      sys_workflow_hash = {
        name: 'Trigger for group change', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [{ name: 'group_id', from: '--', to: '--' }] }, flow: { 1 => 40001 }, label: 'Group changed',
          nodes:[ action_hash(40001, 'asset', 'set impact as high', 'impact', Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]) ]
        }]
      }
      sys_workflow = create_consolidated_workflow(sys_workflow_hash)
      ci = create_config_item({ ci_type_id: computer_ci_type_id, name: 'old_name1' })

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_process_id = nil
        Thread.current[:observer_type] = nil
        ci.update_attribute(:department_id, dept.id)
      end

      ci.reload
      expect(ci.group_id).to eql(group.id)
      expect(ci.impact).to eql(Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high])
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      sys_workflow.destroy
      ci.destroy
      dept.destroy
      group.destroy
    end
  end

  context 'Meta save' do
    it 'should trigger workflow from saved changes' do
      Account.current.features.system_trigger_workflow.create
      group = create_group(@account)
      location = create_location
      workflow_hash = {
        name: 'Update group', description: '', status: Workflow::STATES[:active],
        position: nil, module_id: 5, additional_config: { asset_type_id: Admin::WorkflowsHelper::ALL_ASSETS_ID, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 40001 }, label: 'Asset updated',
          nodes:[ action_hash(40001, 'asset', 'update group id', 'group_id', group.id) ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      dept = create_department
      computer_ci_type_id = @account.ci_types.computer.id
      ci = create_config_item({ ci_type_id: computer_ci_type_id, name: 'old_name1' })
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_process_id = nil
        Thread.current[:observer_type] = nil
        Current.wf_locked = true
        allow(ci).to receive(:system_trigger?).and_return(true)
        ci.update(department_id: dept.id)
        expect(ci.reload.group_id).to be(nil)
      end

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_process_id = nil
        Thread.current[:observer_type] = nil
        Current.wf_locked = nil
        allow(ci).to receive(:system_trigger?).and_call_original
        ci.update_attribute(:location_id, location.id)
        expect(ci.reload.group_id).to eql(group.id)
      end
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      ci.destroy
      dept.destroy
      group.destroy
    end
  end

  context 'Extend Reader Node for Asset' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @account.features.business_object.create
      create_ci_type_field({ ci_type_id: @hardware_ci_type_id })
      @workflow = create_workflow({ account_id: @account.id, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id } })
    end

    it 'should load all wf_params in show page' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(false)
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      get :show, format: :html, params: { id: @workflow.id }
      expect(response).to have_http_status(:success)
    end

    it 'should load all wf_params in show page - msp enabled' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      get :show, format: :html, params: { id: @workflow.id }
      expect(response).to have_http_status(:success)
    end

    it 'should render reader preview results' do
      args = { all: {"0" => { name: 'name', operator: 'is', value: 'Test'} },
               evaluate_on: 'asset_fields', order_by: 'DESC', sort_by:'updated_at',
               evaluate_type: 'assets',
               id: @workflow.id
             }
      post :reader_preview, format: :json, params: args
      expect(response).to have_http_status(:success)
      expect(JSON.parse(response.body)['data']).to be_eql({})
    end

    it 'should render reader preview results with source account id' do
      args = { all: {"0" => { name: 'name', operator: 'is', value: 'Test'} },
               evaluate_on: 'asset_fields', order_by: 'DESC', sort_by:'updated_at',
               evaluate_type: 'assets',
               id: @workflow.id
      }
      aws_vm_ci_type = @account.ci_types.find_by(name: "default_aws_vm_#{@account.id}")
      ci = create_config_item({ ci_type_id: aws_vm_ci_type })
      args[:all]["0"][:value] = ci.name
      args[:id] = ci.id # Setting the created ci id for aws vm
      ci.source_mappings.create(source_id: 8, source_account_id: SecureRandom.uuid.delete('-'))
      ci.update!(author_type: Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR)
      @account.reload.enable_itam_deprecated_cloud_actions!
      post :reader_preview, format: :json, params: args
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['data']).to have_key("Source Account ID (Marketplace Credential Identifier)")
    end
  end

  context 'Extend Special Nodes For Asset - featureless' do
    it 'should render show page without feature' do
      allow_any_instance_of(Account).to receive(:encrypt_marketplace_gallery_data).and_return({})
      allow(controller).to receive(:module_type).and_return('alert')
      controller.instance_variable_set(:@wf_params_hash, {})
      controller.safe_send(:mod_specific_nodes)
    end
  end

  context 'Created and Last Updated Source' do
    before_all do
      @user = @account.users.first
      @location = create_location
    end

    before(:each) do
      @account.workflows.configitem_workflows.destroy_all
    end

    it 'should have nested placeholder fields for end_of_life , created_at, updated_at' do
      workflow = create_workflow({ account_id: @account.id, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id } })
      get :show, format: :html, params: { id: workflow.id }
      expect(response.body).to include('Created Date ISO', 'Updated Date ISO')
    end

    it 'should not have group field in event and filter' do
      workflow = create_workflow({ account_id: @account.id, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id } })
      allow_any_instance_of(Admin::AssetWorkflowsController).to receive(:populate_node_choice).and_return(nil)
      get :show, format: :html, params: { id: workflow.id }
      expect(response.body).not_to include('Managed By Group is changed')
    end

    it 'should set impact as high when created by - source is user' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'author_type', 'is', 'User', 'created by source is user'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1, author_type: 'User', author_id: @user.id })
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end

    it 'should set impact as high when created by a specific user' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'author_id', 'is', "#{@user.id}", 'created by user is selected'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1, author_type: 'User', author_id: @user.id })
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end

    it 'should set impact as high when last updated source is user' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'last_updated_source', 'is', 'User', 'last updated source is user'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end

    it 'should set impact as high when last updated by user is selected' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'last_updated_source_id', 'is', "#{@user.id}", 'last updated by user is selected'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.last_updated_source_id = @user.id
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:set_create_update_sources).and_return(nil)
      ci.save(validate: false)
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end

    it 'should update department when created by - source is Probe' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: 'update department', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'author_type', 'is', "#{Cmdb::CmdbHelper::PROBE_AUTHOR}", 'created by source is probe'),
            action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}")
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1, author_type: "#{Cmdb::CmdbHelper::PROBE_AUTHOR}", author_id: get_probe.id })
      Sidekiq::Testing.inline! do
        ci.update(impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - source is Agent' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: 'update department', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'last_updated_source', 'is', "#{Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR}", 'last updated by source is scan agent'),
            action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}")
          ]
        }]
      }
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:set_create_update_sources).and_return(nil)
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.last_updated_source = Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR
      ci.last_updated_source_id = scan_agent.id
      ci.save(validate: false)
      Sidekiq::Testing.inline! do
        ci.update(impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    # last updated by - source in event node
    it 'should update department when last updated by - source changed from any to any' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source', from: '--', to: '--' }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: 'user', last_updated_source_id: nil)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - source changed from any to User' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source', from: '--', to: 'User' }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - source changed from scan agent to User' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source', from: 'Itil::ScanAgent', to: 'User' }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    # Last updated by - User in event node
    it 'should update department when last updated by - user changed from none to User' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source_id', from:'', to: @agent.id.to_s }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - user changed from none to any' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source_id', from: '', to: '--' }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      scan_agent = get_scan_agent
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, last_updated_source_id: scan_agent.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - user changed from any to any' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source_id', from: '--', to: '--' }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @user.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should update department when last updated by - user changed from any to User' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source_id', from: '--', to: @agent.id.to_s }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.update_columns(last_updated_source: Cmdb::CmdbHelper::USER_AUTHOR, last_updated_source_id: @user.id)
      ci.reload
      Sidekiq::Testing.inline! do
        ci.update(last_updated_source_id: @agent.id, impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(dept.id)
      end
    end

    it 'should not update department when not last updated by - user changes are present' do
      dept = create_department
      workflow_hash = {
        name: 'update department', description: '', status: Workflow::STATES[:active], position: nil, module_id: 5,
        additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'last_updated_source_id', from: '--', to: @agent.id.to_s }] }, flow: { 1 => 40001 }, label: 'Department changed',
          nodes: [ action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}") ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1 })
      ci.last_updated_source = Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR
      ci.last_updated_source_id = @user.id
      ci.save(validate: false)
      ci.reload
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:from_mkp_discovery).and_return(true)
      Sidekiq::Testing.inline! do
        RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL['Itil::ScanAgent']
        ci.update(impact: 2)
        expect(ci.reload.impact).to eq(2)
        expect(ci.reload.department_id).to eq(nil)
      end
      RequestStore.store[:discovery_author] = nil
    end
  end

  context 'Asset sources' do
    before_all do
      @user = @account.users.first
      @location = create_location
    end

    before(:each) do
      @account.workflows.configitem_workflows.destroy_all
    end

    it 'should set impact as high when asset sources includes user' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'sources', 'includes_any', ["#{Cmdb::ConfigItemSource.find_by(value: 'User').id}", "#{Cmdb::ConfigItemSource.find_by(value: 'Discovery Probe').id}"], 'Asset source is user'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1, author_type: 'User', author_id: @user.id })
      agent = Cmdb::ConfigItemSource.find_by(value: 'Discovery Agent')
      ci.source_mappings.create(source_id: agent.choice_id)
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end

    it 'should set impact as high when asset sources does not include Probe' do
      workflow_hash = {
        name: 'set impact as high', description: 'set impact as high', status: Workflow::STATES[:active],
        position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'asset_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 }}, label: 'Asset updated',
          nodes:[
            filter_hash(20001, :any, 'asset', 'sources', 'does_not_include', ["#{Cmdb::ConfigItemSource.find_by(value: 'Discovery Probe').id}"], 'Asset source is user'),
            action_hash(40001, 'asset', 'set impact as high', 'impact', '3')
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, impact: 1, author_type: 'User', author_id: @user.id })
      agent = Cmdb::ConfigItemSource.find_by(value: 'Discovery Agent')
      ci.source_mappings.create(source_id: agent.choice_id)
      Sidekiq::Testing.inline! do
        ci.update(location_id: @location.id)
        ci = ci.reload
        expect(ci.location_id).to eq(@location.id)
        expect(ci.impact).to be(3)
      end
    end
  end

  it 'should be capture workspace changed event' do
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['configitem']).destroy_all
    allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
    global_workspace = create_workspaces({name: 'Global Settings', template_type: 0, display_id: 1})
    it_workspace = create_workspaces({name: 'IT', template_type: 1, display_id: 2, primary: true})
    hr_workspace = create_workspaces({name: 'HR', template_type: 2, display_id: 3, primary: false})
    it_workspace.make_current
    dept = create_department
    workflow_hash = {
      name: 'update department', description: 'update department', status: Workflow::STATES[:active],
      position: 1, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1, data: { events: [name: 'workspace_id', from: '2', to: '3' ] }, flow: { 1 => 40001 }, label: 'Workspace is changed',
        nodes:[
          action_hash(40001, 'asset', "set depatment as #{dept.name}", 'department_id', "#{dept.id}")
        ]
      }]
    }
    workflow = create_consolidated_workflow(workflow_hash)
    workflow.workspace_id = global_workspace.display_id
    workflow.save!
    ci = create_config_item({ ci_type_id: @hardware_ci_type_id, workspace_id: it_workspace.display_id })
    Sidekiq::Testing.inline! do
      ci.update(workspace_id: hr_workspace.display_id)
      expect(ci.reload.department_id).to eq(dept.id)
    end
  end

  context 'when external email is added in send email to action node' do
  end

  context 'when email is not added in to emails column for send email to action node' do
    before(:each) do
      @account.workflows.configitem_workflows.destroy_all
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['configitem']).destroy_all
      Current.wf_event_trigger_ids = nil
      Current.wf_process_id = nil
      Thread.current[:observer_type] = nil
    end

    it 'should not be captured in system changes' do
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['configitem']).destroy_all
      allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(Account.current.primary_email_config)
      global_workspace = create_workspaces({name: 'Global Settings', template_type: 0, display_id: 1})
      primary_workspace = create_workspaces({name: 'IT', template_type: 1, display_id: 2, primary: true})
      primary_workspace.make_current
      ci = create_config_item({ ci_type_id: @hardware_ci_type_id, workspace_id: primary_workspace.display_id })
      workflow = create_workflow({ account_id: @account.id, name: 'wf asset empty send_email_to', module_id: Workflow::WF_MODULES_LIST['configitem'], additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } }, workspace_id: global_workspace.display_id }).reload
      workflow.status = Workflow::STATES[:active]
      workflow.position = 1
      workflow.save!
      event = create_event({ wf_node: 1, label: 'Asset updated', flow: { 1 => 40001 }, data: { events: [{ name: 'asset_action', value: 'update' }] }, workspace_id: global_workspace.display_id }, workflow.id)
      create_node({ label: 'send email to', wf_node: 40001, flow: {}, data: { target: 'asset', actions: [{ name: 'send_email_to', email_to: {}, email_subject: 'wfeml', email_body: 'wfeml_body_fixed_for_spec' }] } }, event.id)
      external_email_changes = { send_email_to: [{ users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [], email_cc: { users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [] }, email_bcc: { users: [], cc_emails: {}, requester_groups: [], agent_groups: [], cabs: [], external_emails: [] } }] }
      forbidden_system_changes = construct_system_changes_args(ci, workflow, event, external_email_changes)
      allow(ci).to receive(:system_changes=).and_wrap_original do |original, val|
        expect(val).not_to eq(forbidden_system_changes)
        original.call(val)
      end
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_process_id = nil
        Thread.current[:observer_type] = nil
        ci.impact = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:high]
        ci.save!
      end
    end
  end

  context 'when itam_powered_from_device42 flag is enabled' do
    before do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
      allow_any_instance_of(WorkspaceStrategies::Visible).to receive(:call).and_return(true)
    end

    describe 'GET #index' do
      it 'redirects to admin automators path when flag is enabled' do
        allow(Rails.application.routes.url_helpers).to receive(:workspaces_admin_automators_path).and_return('/ws/1/admin/automators?workflow_type=event')
        get :index, format: :html, params: { workspace_id: @account.workspaces.first.display_id }
        expect(response).to redirect_to('/ws/1/admin/automators?workflow_type=event#asset_automators')
      end
    end

    describe 'GET #show' do
      it 'redirects to admin automators path when flag is enabled' do
        workflow = create_workflow({ account_id: @account.id, module_id: 5 })
        allow(Rails.application.routes.url_helpers).to receive(:workspaces_admin_automators_path).and_return('/ws/1/admin/automators?workflow_type=event')
        get :show, format: :html, params: { id: workflow.id, workspace_id: @account.workspaces.first.display_id }
        expect(response).to redirect_to('/ws/1/admin/automators?workflow_type=event#asset_automators')
      end
    end

    describe 'GET #edit' do
      it 'redirects to admin automators path when flag is enabled' do
        workflow = create_workflow({ account_id: @account.id, module_id: 5 })
        allow(Rails.application.routes.url_helpers).to receive(:workspaces_admin_automators_path).and_return('/ws/1/admin/automators?workflow_type=event')
        get :edit, format: :html, params: { id: workflow.id, workspace_id: @account.workspaces.first.display_id }
        expect(response).to redirect_to('/ws/1/admin/automators?workflow_type=event#asset_automators')
      end
    end
  end

  context 'when itam_powered_from_device42 flag is disabled' do
    before do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
    end

    describe 'GET #show' do
      it 'does not redirect when flag is disabled' do
        workflow = create_workflow({ account_id: @account.id, module_id: 5 })
        get :show, format: :html, params: { id: workflow.id }
        expect(response).not_to be_redirect
      end
    end

    describe 'GET #edit' do
      it 'does not redirect when flag is disabled' do
        workflow = create_workflow({ account_id: @account.id, module_id: 5 })
        get :edit, format: :html, params: { id: workflow.id }
        expect(response).not_to be_redirect
      end
    end
  end
end
