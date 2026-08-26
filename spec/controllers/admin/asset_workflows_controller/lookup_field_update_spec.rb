# frozen_string_literal: true

require 'spec_helper'

# Lookup field update workflow specs covering both er_subflows enabled and disabled paths.
# Extracted from asset_workflows_controller_spec.rb to keep that file within the
# slow-spec CI time limit.
describe Admin::AssetWorkflowsController, type: :controller do
  include WorkflowsHelper
  include Itil::AdminHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Cmdb::VendorHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    stub_fake_services
    ActsAsTenant.current_tenant = @account
    @account.features.workflow.create
    @hardware_ci_type_id = @account.ci_types.hardware.id
    @hardware     = @account.ci_types.hardware
    @product      = create_itil_product(ci_type_id: @hardware.id, status: 1)
    @vendor       = create_itil_vendor(@product.id)
    @lookup_field = create_ci_type_field({name: 'lf_custom_field', ci_type_id: "#{@hardware.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_0_fields', column_name: 'lf_bigint_ci_01', field_options: {"data_source": '3', "conditions": []}, required: true})
    @user         = @account.agents.first
  end

  before(:each) do
    login_admin
    @account.all_workflows.where(module_id: 5).destroy_all
  end

  [true, false].each do |er_subflows_enabled|
    context "with er_subflows #{er_subflows_enabled ? 'enabled' : 'disabled'}" do
      before_all do

      end

      before do
        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(er_subflows_enabled)
      end

      it 'should update lookup field when asset is created' do
        workflow_hash = {
          name: 'Set lookup field when asset is created', description: 'lookup field needs to be set during asset creation', status: Workflow::STATES[:active],
          position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
              wf_node: 1, data: { events: [{ name: 'asset_action', value: 'create'}]}, flow: { 1 => 40001 }, label: 'Asset created',
              nodes: [ action_hash(40001, 'asset', 'set lookup field value', @lookup_field.name, "#{@user.id}", @lookup_field.field_type, 'update_to_lf') ]
            }]
        }
        @workflow = create_consolidated_workflow(workflow_hash)
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
        Sidekiq::Testing.inline! do
          ci = create_config_item(ci_type_id: @hardware.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id}))
          expect(ci.reload.level_fields_hash[@lookup_field.name]).to eql(@user.id)
        end
      end

      it 'should update lookup and custom field when asset is created' do
        custom_text = create_ci_type_field({ci_type_id: @hardware_ci_type_id})
        workflow_hash = {
          name: 'Set lookup field when asset is created', description: 'lookup field needs to be set during asset creation', status: Workflow::STATES[:active],
          position: nil, module_id: 5, additional_config: { asset_type_id: @hardware_ci_type_id, 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
          events: [{
              wf_node: 1, data: { events: [{ name: 'asset_action', value: 'create'}]}, flow: { 1 => 40001, 40001 => 40002}, label: 'Asset created',
              nodes: [ action_hash(40001, 'asset', 'update custom text', custom_text.name, 'department updated', 'custom_text', 'custom_field'),
               action_hash(40002, 'asset', 'set lookup field value', @lookup_field.name, "#{@user.id}", @lookup_field.field_type, 'update_to_lf')]
            }]
        }
        @workflow = create_consolidated_workflow(workflow_hash)
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
        Sidekiq::Testing.inline! do
          ci = create_config_item(ci_type_id: @hardware.id, level_field_attributes: ({ "product_#{@hardware.id}": @product.id, "vendor_#{@hardware.id}": @vendor.id}))
          expect(ci.reload.level_fields_hash[@lookup_field.name]).to eql(@user.id)
          expect(ci.reload.level_fields_hash[custom_text.name]).to eql('department updated')
        end
      end
    end
  end
end
