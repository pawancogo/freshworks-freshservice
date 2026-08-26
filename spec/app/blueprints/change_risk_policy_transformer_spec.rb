# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChangeRiskPolicyTransformer, type: :unit do
  it 'includes SandboxManagement::ChangeRiskExportWiring' do
    expect(described_class.included_modules).to include(::SandboxManagement::ChangeRiskExportWiring)
  end

  let(:ws_fields) { [] }
  let(:workspace) { instance_double(Workspace, change_fields_with_planning: ws_fields) }
  let(:contact_form) { instance_double('ContactForm', contact_fields_from_cache: []) }
  let(:account) { instance_double(Account, contact_form: contact_form) }

  before do
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(Account).to receive(:current).and_return(account)
  end

  def policy_detail_double(condition: { 'all' => [] }, action: { risk_assessment_sources: {} })
    pd = instance_double('Policy::PolicyDetail')
    allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return(condition)
    allow(pd).to receive(:read_attribute_before_type_cast).with(:action_data).and_return(action)
    pd
  end

  describe '#fields_list' do
    subject(:t) { described_class.new }

    it 'returns workspace change fields with planning when evaluate_on is unset' do
      expect(t.fields_list).to eq(ws_fields)
    end

    it 'returns contact fields when evaluate_on is requester' do
      contact_fields = [instance_double(Helpdesk::TicketField)]
      allow(contact_form).to receive(:contact_fields_from_cache).and_return(contact_fields)
      t.evaluate_on = 'requester'
      expect(t.fields_list).to eq(contact_fields)
    end

    it 'uses #workspace when Workspace.current is nil (export without current workspace)' do
      allow(Workspace).to receive(:current).and_return(nil)
      t.workspace = workspace
      expect(t.fields_list).to eq(ws_fields)
    end
  end

  describe '#field_module_type' do
    subject(:t) { described_class.new }

    it 'maps user-ish field types to UserFieldConfiguration' do
      %i[current_user requester requested_for].each do |ft|
        expect(t.field_module_type(ft)).to eq(:UserFieldConfiguration)
        expect(t.field_module_type(ft.to_s)).to eq(:UserFieldConfiguration)
      end
    end

    it 'maps change_analysis' do
      expect(t.field_module_type(:change_analysis)).to eq(:ChangeAnalysisFieldConfiguration)
    end

    it 'defaults to ChangeFieldConfiguration' do
      expect(t.field_module_type(:change)).to eq(:ChangeFieldConfiguration)
    end
  end

  describe '#field_column_name' do
    it 'returns column_name on the field' do
      field = instance_double(Itil::ChangeField, column_name: 'priority')
      expect(described_class.new.field_column_name(field)).to eq('priority')
    end
  end

  describe '#fields_based_on_type' do
    subject(:t) { described_class.new }

    it 'uses contact fields for current_user, requester, and requested_for (aligned with user_fields?)' do
      list = [instance_double(Helpdesk::TicketField, name: 'email')]
      allow(contact_form).to receive(:contact_fields_from_cache).and_return(list)
      %i[current_user requester requested_for].each do |ft|
        expect(t.fields_based_on_type(ft)).to eq(list)
        expect(t.fields_based_on_type(ft.to_s)).to eq(list)
      end
    end

    it 'uses workspace change fields otherwise' do
      expect(t.fields_based_on_type(:change)).to eq(ws_fields)
    end

    it 'uses #workspace when Workspace.current is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      t.workspace = workspace
      expect(t.fields_based_on_type(:change)).to eq(ws_fields)
    end
  end

  describe '#field_choice_module_type' do
    it 'is ChangePicklistConfiguration' do
      expect(described_class.new.field_choice_module_type).to eq(:ChangePicklistConfiguration)
    end
  end

  describe '#nested_choice_module_type' do
    it 'uses shared picklist for category nested choices' do
      t = described_class.new
      t.nested_choice_type = 'category'
      expect(t.nested_choice_module_type).to eq('ItilSharedPicklistConfiguration')
    end

    it 'defaults to ChangePicklistConfiguration' do
      t = described_class.new
      t.nested_choice_type = nil
      expect(t.nested_choice_module_type).to eq('ChangePicklistConfiguration')
    end

    it 'defaults when nested_choice_type is present but not category' do
      t = described_class.new
      t.nested_choice_type = 'subcategory'
      expect(t.nested_choice_module_type).to eq('ChangePicklistConfiguration')
    end
  end

  describe '#transform_status_value' do
    it 'builds a dependency when a status exists' do
      t = described_class.new(dependency: false)
      status = instance_double(Itil::Status, id: 15, status_id: 3)
      allow(workspace).to receive(:change_status_values_from_cache).and_return([status])
      expect(t).to receive(:construct_dependency).with(status, 15, :ChangeFieldStatusConfiguration).and_return('dep')
      expect(t.transform_status_value(3)).to eq('dep')
    end

    it 'still calls construct_dependency when no status row exists' do
      t = described_class.new(dependency: false)
      allow(workspace).to receive(:change_status_values_from_cache).and_return([])
      expect(t).to receive(:construct_dependency).with(nil, 9, :ChangeFieldStatusConfiguration).and_return('skip')
      expect(t.transform_status_value(9)).to eq('skip')
    end

    it 'uses policy.workspace for status rows when Workspace.current is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      status = instance_double(Itil::Status, id: 20, status_id: 4)
      ws_from_policy = instance_double(Workspace, change_status_values_from_cache: [status])
      pol = instance_double('Policy::Change::RiskPolicy', workspace: ws_from_policy)
      t = described_class.new(dependency: false)
      t.policy = pol
      expect(t).to receive(:construct_dependency).with(status, 20, :ChangeFieldStatusConfiguration).and_return('dep2')
      expect(t.transform_status_value(4)).to eq('dep2')
    end

    it 'wraps nil change_status_values_from_cache in Array() for detect_change_status_row' do
      t = described_class.new(dependency: false)
      allow(workspace).to receive(:change_status_values_from_cache).and_return(nil)
      expect(t).to receive(:construct_dependency).with(nil, '7', :ChangeFieldStatusConfiguration).and_return('x')
      expect(t.transform_status_value('7')).to eq('x')
    end

    it 'uses empty list when change_risk_sandbox_workspace is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      t = described_class.new(dependency: false)
      expect(t).to receive(:construct_dependency).with(nil, 5, :ChangeFieldStatusConfiguration).and_return('y')
      expect(t.transform_status_value(5)).to eq('y')
    end

    it 'wraps a single non-array value from change_status_values_from_cache in Array()' do
      t = described_class.new(dependency: false)
      status = instance_double(Itil::Status, id: 22, status_id: 11)
      allow(workspace).to receive(:change_status_values_from_cache).and_return(status)
      expect(t).to receive(:construct_dependency).with(status, 22, :ChangeFieldStatusConfiguration).and_return('z')
      expect(t.transform_status_value(11)).to eq('z')
    end
  end

  describe '#mark' do
    it 'calls fetch_sandbox_marker with :condition_data (policy config_export top-level key)' do
      t = described_class.new(dependency: false)
      policy_obj = instance_double('Policy::Change::RiskPolicy', workspace_id: 5)
      t.policy = policy_obj
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(42)
      allow(root).to receive(:workspace_id).and_return(7)

      expect(t).to receive(:fetch_sandbox_marker).with(
        policy_obj,
        Itil::ChangeField.name,
        :ChangeFieldConfiguration,
        42,
        :condition_data,
        7,
        :sandbox
      ).and_return('marker_ref')

      expect(t.mark(root, :ChangeFieldConfiguration)).to eq('marker_ref')
    end

    it 'uses policy workspace when root has no workspace_id' do
      t = described_class.new(dependency: false)
      policy_obj = instance_double('Policy::Change::RiskPolicy', workspace_id: 12)
      t.policy = policy_obj
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(3)
      allow(root).to receive(:respond_to?).with(:workspace_id).and_return(true)
      allow(root).to receive(:workspace_id).and_return(nil)

      expect(t).to receive(:fetch_sandbox_marker).with(
        policy_obj,
        Itil::ChangeField.name,
        :ChangePicklistConfiguration,
        3,
        :condition_data,
        12,
        :sandbox
      ).and_return('m')

      expect(t.mark(root, :ChangePicklistConfiguration)).to eq('m')
    end

    it 'uses User namespace and user_id for UserConfiguration when root is an Agent' do
      t = described_class.new(dependency: false)
      policy_obj = instance_double('Policy::Change::RiskPolicy', workspace_id: 2)
      t.policy = policy_obj
      root = Object.new
      def root.is_a?(mod); mod == ::Agent; end
      def root.class; ::Agent; end
      def root.id; 1; end
      def root.user_id; 9000; end
      def root.workspace_id; 5; end

      expect(t).to receive(:fetch_sandbox_marker).with(
        policy_obj,
        User.name,
        :UserConfiguration,
        9000,
        :action_data,
        5,
        :sandbox
      ).and_return('m')

      expect(t.mark(root, :UserConfiguration, :action_data)).to eq('m')
    end

    it 'uses global workspace when root and policy have no workspace_id' do
      t = described_class.new(dependency: false)
      policy_obj = Object.new
      t.policy = policy_obj
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(3)
      allow(root).to receive(:respond_to?).with(:workspace_id).and_return(true)
      allow(root).to receive(:workspace_id).and_return(nil)

      expect(t).to receive(:fetch_sandbox_marker).with(
        policy_obj,
        Itil::ChangeField.name,
        :ChangePicklistConfiguration,
        3,
        :condition_data,
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        :sandbox
      ).and_return('g')

      expect(t.mark(root, :ChangePicklistConfiguration)).to eq('g')
    end

    it 'returns nil when root is blank' do
      t = described_class.new(dependency: false)
      expect(t.mark(nil, :ChangeFieldConfiguration)).to be_nil
    end
  end

  describe '#add_sandbox_marker' do
    it 'returns when model_obj is nil' do
      t = described_class.new(dependency: false)
      expect(t.add_sandbox_marker(nil, :ChangeFieldConfiguration)).to be_nil
    end

    it 'delegates to construct_dependency with model id' do
      t = described_class.new(dependency: false)
      m = instance_double(Itil::ChangeField, id: 5)
      expect(t).to receive(:construct_dependency).with(m, 5, :ChangeFieldConfiguration).and_return('marker')
      expect(t.add_sandbox_marker(m, :ChangeFieldConfiguration)).to eq('marker')
    end
  end

  describe '#construct_dependency' do
    subject(:t) { described_class.new(dependency: false) }

    it 'returns nil when model and value are blank' do
      expect(t.construct_dependency(nil, nil, :ChangeFieldConfiguration)).to be_nil
    end

    it 'returns value when model is blank' do
      expect(t.construct_dependency(nil, 42, :ChangeFieldConfiguration)).to eq(42)
    end

    it 'returns value when root_model is blank' do
      model = double('model')
      allow(t).to receive(:root_model).with(model).and_return(nil)
      expect(t).not_to receive(:mark)
      expect(t.construct_dependency(model, 99, :ChangeFieldConfiguration)).to eq(99)
    end

    it 'calls mark when root_model is present' do
      model = double('model')
      root = instance_double(Itil::ChangeField)
      allow(t).to receive(:root_model).with(model).and_return(root)
      expect(t).to receive(:mark).with(root, :ChangeFieldConfiguration, :condition_data).and_return('m')
      expect(t.construct_dependency(model, 1, :ChangeFieldConfiguration)).to eq('m')
    end

    it 'passes sandbox_payload_field through to mark' do
      model = double('model')
      root = instance_double(Itil::ChangeField)
      allow(t).to receive(:root_model).with(model).and_return(root)
      expect(t).to receive(:mark).with(root, :UserConfiguration, :action_data).and_return('m')
      expect(t.construct_dependency(model, 1, :UserConfiguration, sandbox_payload_field: :action_data)).to eq('m')
    end
  end

  describe '#root_model' do
    subject(:t) { described_class.new }

    it 'returns category field for SharedPicklistValue models' do
      spv = instance_double(Itil::SharedPicklistValue, class: Itil::SharedPicklistValue)
      cat_field = instance_double(Itil::ChangeField)
      allow(Itil::ChangeField).to receive(:category_field).and_return(cat_field)
      expect(t.root_model(spv)).to eq(cat_field)
    end

    it 'returns the model when it is a nested field' do
      other = instance_double(Itil::ChangeField)
      nf = double('nested_field')
      allow(nf).to receive(:class).and_return(Itil::NestedField)
      allow(nf).to receive(:is_a?).with(Itil::NestedField).and_return(true)
      allow(nf).to receive(:respond_to?).with(:im_dependency_root).and_return(true)
      allow(nf).to receive(:im_dependency_root).and_return(other)
      expect(t.root_model(nf)).to eq(nf)
    end

    it 'uses im_dependency_root when present' do
      root = instance_double(Itil::ChangeField)
      model = double('model')
      allow(model).to receive(:class).and_return(Itil::ChangeField)
      allow(model).to receive(:respond_to?).with(:im_dependency_root).and_return(true)
      allow(model).to receive(:im_dependency_root).and_return(root)
      expect(t.root_model(model)).to eq(root)
    end

    it 'falls back to the model' do
      model = Object.new
      expect(t.root_model(model)).to eq(model)
    end
  end

  describe '#transform_change_risk_condition_tree_for_export!' do
    it 'walks nested condition_data and yields each leaf to export_change_risk_condition_leaf_for_config_export!' do
      t = described_class.new(dependency: false)
      allow(t).to receive(:export_change_risk_condition_leaf_for_config_export!) { |c| c[:exported] = true }
      cd = { all: [{ x: 1 }, { any: [{ y: 2 }] }] }
      t.send(:transform_change_risk_condition_tree_for_export!, cd)
      expect(cd[:all][0][:exported]).to be true
      expect(cd[:all][1][:any][0][:exported]).to be true
    end

    it 'does not replace the node when walk! returns a non-Hash' do
      t = described_class.new(dependency: false)
      cd = { all: [] }
      allow(SandboxManagement::ChangeRiskConditionDataTree).to receive(:walk!).and_return([])
      allow(t).to receive(:export_change_risk_condition_leaf_for_config_export!)
      t.send(:transform_change_risk_condition_tree_for_export!, cd)
      expect(cd).to eq({ all: [] })
    end
  end

  describe '#transform' do
    it 'rewrites condition and action data when dependencies are not required' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double,
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: workspace
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      result_hash = { published_policy_id: 9, other: 1 }
      out, = t.transform(result_hash.deep_dup, obj)
      expect(out).to have_key(:condition_data)
      expect(out).to have_key(:action_data)
      expect(out).not_to have_key(:published_policy_id)
      expect(t).to have_received(:transform_change_risk_condition_tree_for_export!)
      expect(t).to have_received(:transform_action_data_export).with(obj)
    end

    it 'mutates the same hash Blueprinter passes so serialized export includes detail keys' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double,
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: workspace
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({ risk: 1 })
      result_hash = { 'name' => 'p', 'published_policy_id' => 9 }
      id_before = result_hash.object_id
      t.transform(result_hash, obj)
      expect(result_hash.object_id).to eq(id_before)
      expect(result_hash).to include(:condition_data, :action_data)
      expect(result_hash[:action_data]).to eq({ risk: 1 })
    end

    it 'normalizes sandbox marker field_names from ["data"] to condition_data and action_data on export' do
      t = described_class.new(dependency: false)
      markers = [{ 'field_names' => %w[data], marker_id: 'x' }]
      policy = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: { 'api_markers' => markers },
        draft?: false,
        published_policy_id: nil,
        workspace: nil
      )
      result_hash = { sandbox_data: {} }
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})

      t.transform(result_hash, policy)

      expect(markers.first[:field_names]).to eq(%w[condition_data action_data])
    end

    it 'normalizes markers in result_hash sandbox_data using symbol api_markers' do
      t = described_class.new(dependency: false)
      markers = [{ field_names: %w[data] }]
      policy = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        workspace: nil
      )
      result_hash = { sandbox_data: { api_markers: markers } }
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})

      t.transform(result_hash, policy)

      expect(markers.first[:field_names]).to eq(%w[condition_data action_data])
    end

    it 'runs condition and action export transforms and merges payload even when dependency export is required' do
      t = described_class.new(dependency: true)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: workspace
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      result_hash = { published_policy_id: 9, other: 1 }
      out, deps = t.transform(result_hash.deep_dup, obj)
      expect(out[:published_policy_id]).to eq(9)
      expect(out[:condition_data]).to eq({ all: [] })
      expect(out[:action_data]).to eq({})
      expect(t).to have_received(:transform_change_risk_condition_tree_for_export!)
      expect(t).to have_received(:transform_action_data_export).with(obj)
      expect(deps).to eq(t.dependency_hash)
    end

    it 'attaches published_policy_marker when exporting a draft with published_policy_id' do
      t = described_class.new(dependency: false)
      parent = instance_double(Policy::Change::RiskPolicy, id: 8, api_name: 'from_transform')
      unscoped = double('RiskPolicy.unscoped')
      allow(Policy::Change::RiskPolicy).to receive(:unscoped).and_return(unscoped)
      allow(unscoped).to receive(:find_by).with(id: 8, account_id: 4).and_return(parent)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: nil,
        draft?: true,
        published_policy_id: 8,
        account_id: 4,
        workspace: workspace
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      expect(t).to receive(:construct_dependency).with(
        parent, 8, :ChangeRiskPolicyConfiguration, sandbox_payload_field: :data
      ).and_return('from_transform')
      result_hash = { published_policy_id: 9 }
      out, = t.transform(result_hash.deep_dup, obj)
      expect(out[:published_policy_marker]).to eq('from_transform')
    end

    it 'rewrites top-level risk_profile_id in action_data via transform when profile exists' do
      t = described_class.new(dependency: false)
      profile = instance_double(RiskProfiles::RiskProfile)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: { 'risk_profile_id' => 55 }),
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 3,
        workspace: workspace
      )
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 55, account_id: 3).and_return(profile)
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:construct_dependency).with(profile, 55, :ChangeRiskProfileConfiguration, sandbox_payload_field: :action_data).and_return('dep_55')
      out, = t.transform({}, obj)
      expect(out[:action_data][:risk_profile_id]).to eq('dep_55')
    end

    it 'uses empty condition_data when read_policy_detail_hash_for_export returns a non-Hash' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double,
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: nil
      )
      allow(t).to receive(:read_policy_detail_hash_for_export).with(obj, :condition_data).and_return([])
      allow(t).to receive(:read_policy_detail_hash_for_export).with(obj, :action_data).and_return({})
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform({ a: 1 }, obj)
      expect(t).to have_received(:transform_change_risk_condition_tree_for_export!).with({})
    end

    it 'assigns workspace from object.workspace during transform' do
      t = described_class.new(dependency: false)
      ws_other = instance_double(Workspace, change_fields_with_planning: [])
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double,
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: ws_other
      )
      allow(t).to receive(:read_policy_detail_hash_for_export).and_return({})
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform({}, obj)
      expect(t.workspace).to eq(ws_other)
    end

    it 'assigns workspace to nil when object.workspace is nil' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double,
        sandbox_data: nil,
        draft?: false,
        published_policy_id: nil,
        account_id: 1,
        workspace: nil
      )
      allow(t).to receive(:read_policy_detail_hash_for_export).and_return({})
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform({}, obj)
      expect(t.workspace).to be_nil
    end

    it 'normalizes markers on both policy sandbox_data and result_hash and skips non-hash marker rows' do
      t = described_class.new(dependency: false)
      markers_policy = ['skip_string', { 'field_names' => %w[data] }]
      markers_result = [{ field_names: %w[other] }]
      policy = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: { 'api_markers' => markers_policy },
        draft?: false,
        published_policy_id: nil,
        workspace: nil
      )
      result_hash = { sandbox_data: { api_markers: markers_result } }
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform(result_hash, policy)
      expect(markers_policy[1][:field_names]).to eq(%w[condition_data action_data])
      expect(markers_result.first[:field_names]).to eq(%w[other])
    end

    it 'leaves marker field_names unchanged when blank' do
      t = described_class.new(dependency: false)
      m = { 'field_names' => [] }
      policy = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: { api_markers: [m] },
        draft?: false,
        published_policy_id: nil,
        workspace: nil
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform({}, policy)
      # [] is blank? — coerce returns before mutating; string key is preserved
      expect(m['field_names']).to eq([])
    end

    it 'skips normalize when sandbox_data api_markers is not an array' do
      t = described_class.new(dependency: false)
      policy = instance_double(
        'RiskPolicy',
        policy_detail: policy_detail_double(condition: { 'all' => [] }, action: {}),
        sandbox_data: { api_markers: 'not-array' },
        draft?: false,
        published_policy_id: nil,
        workspace: nil
      )
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      expect { t.transform({}, policy) }.not_to raise_error
    end

    it 'normalizes result_hash sandbox_data when policy is nil' do
      t = described_class.new(dependency: true)
      markers = [{ field_names: %w[data] }]
      result_hash = { sandbox_data: { api_markers: markers } }
      allow(t).to receive(:read_policy_detail_hash_for_export).and_return({})
      allow(t).to receive(:transform_change_risk_condition_tree_for_export!)
      allow(t).to receive(:transform_action_data_export).and_return({})
      t.transform(result_hash, nil)
      expect(markers.first[:field_names]).to eq(%w[condition_data action_data])
    end
  end

  describe '#transform_action_data_export' do
    it 'rewrites nested risk_profile id when the profile exists' do
      t = described_class.new(dependency: false)
      profile = instance_double(RiskProfiles::RiskProfile)
      action = { 'risk_assessment_sources' => { 'risk_profile' => { 'id' => 12 } } }
      obj = instance_double('RiskPolicy', account_id: 5, policy_detail: policy_detail_double(action: action))
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 12, account_id: 5).and_return(profile)
      expect(t).to receive(:embed_change_risk_profile_export!).twice.and_call_original
      expect(t).to receive(:construct_dependency).with(profile, 12, :ChangeRiskProfileConfiguration, sandbox_payload_field: :action_data).and_return('prof_api')
      out = t.send(:transform_action_data_export, obj)
      expect(out.dig(:risk_assessment_sources, :risk_profile, :id)).to eq('prof_api')
    end

    it 'leaves nested risk_profile id when profile is missing' do
      t = described_class.new(dependency: false)
      action = { 'risk_assessment_sources' => { 'risk_profile' => { 'id' => 99 } } }
      obj = instance_double('RiskPolicy', account_id: 5, policy_detail: policy_detail_double(action: action))
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 99, account_id: 5).and_return(nil)
      expect(t).not_to receive(:construct_dependency)
      out = t.send(:transform_action_data_export, obj)
      expect(out.dig(:risk_assessment_sources, :risk_profile, :id)).to eq(99)
    end

    it 'rewrites top-level risk_profile_id when the profile exists' do
      t = described_class.new(dependency: false)
      profile = instance_double(RiskProfiles::RiskProfile)
      obj = instance_double('RiskPolicy', account_id: 2, policy_detail: policy_detail_double(action: { 'risk_profile_id' => 44 }))
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 44, account_id: 2).and_return(profile)
      expect(t).to receive(:construct_dependency).with(profile, 44, :ChangeRiskProfileConfiguration, sandbox_payload_field: :action_data).and_return('rp_api')
      out = t.send(:transform_action_data_export, obj)
      expect(out[:risk_profile_id]).to eq('rp_api')
    end

    it 'leaves top-level risk_profile_id when profile is missing' do
      t = described_class.new(dependency: false)
      obj = instance_double('RiskPolicy', account_id: 2, policy_detail: policy_detail_double(action: { 'risk_profile_id' => 77 }))
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 77, account_id: 2).and_return(nil)
      expect(t).not_to receive(:construct_dependency)
      out = t.send(:transform_action_data_export, obj)
      expect(out[:risk_profile_id]).to eq(77)
    end

    it 'ignores non-hash risk_assessment_sources' do
      t = described_class.new(dependency: false)
      obj = instance_double('RiskPolicy', account_id: 1, policy_detail: policy_detail_double(action: { 'risk_assessment_sources' => 'x' }))
      out = t.send(:transform_action_data_export, obj)
      expect(out[:risk_assessment_sources]).to eq('x')
    end

    it 'treats non-hash action_data from read_policy_detail_hash_for_export as empty hash' do
      t = described_class.new(dependency: false)
      obj = instance_double('RiskPolicy', account_id: 1, policy_detail: policy_detail_double)
      allow(t).to receive(:read_policy_detail_hash_for_export).with(obj, :action_data).and_return([])
      out = t.send(:transform_action_data_export, obj)
      expect(out).to eq({})
    end

    it 'does not rewrite nested risk_profile when id is missing' do
      t = described_class.new(dependency: false)
      action = { 'risk_assessment_sources' => { 'risk_profile' => { 'name' => 'x' } } }
      obj = instance_double('RiskPolicy', account_id: 5, policy_detail: policy_detail_double(action: action))
      expect(t).not_to receive(:construct_dependency)
      out = t.send(:transform_action_data_export, obj)
      expect(out.dig(:risk_assessment_sources, :risk_profile)).to eq(name: 'x')
    end

    it 'skips nested embed when risk_profile is absent but still runs top-level embed once' do
      t = described_class.new(dependency: false)
      action = { 'risk_assessment_sources' => { 'other' => 1 } }
      obj = instance_double('RiskPolicy', account_id: 3, policy_detail: policy_detail_double(action: action))
      expect(t).to receive(:embed_change_risk_profile_export!).once.and_call_original
      out = t.send(:transform_action_data_export, obj)
      expect(out[:risk_assessment_sources]).to eq(other: 1)
    end

    it 'skips nested embed when risk_profile is not a Hash but still runs top-level embed once' do
      t = described_class.new(dependency: false)
      action = { 'risk_assessment_sources' => { 'risk_profile' => 12 } }
      obj = instance_double('RiskPolicy', account_id: 4, policy_detail: policy_detail_double(action: action))
      expect(t).to receive(:embed_change_risk_profile_export!).once.and_call_original
      out = t.send(:transform_action_data_export, obj)
      expect(out.dig(:risk_assessment_sources, :risk_profile)).to eq(12)
    end

  end

  describe '#attach_published_policy_marker!' do
    it 'sets published reference via construct_dependency (SDK marker) when draft' do
      t = described_class.new(dependency: false)
      parent = instance_double(Policy::Change::RiskPolicy, id: 50, api_name: 'published_api')
      unscoped = double('RiskPolicy.unscoped')
      allow(Policy::Change::RiskPolicy).to receive(:unscoped).and_return(unscoped)
      allow(unscoped).to receive(:find_by).with(id: 50, account_id: 2).and_return(parent)
      expect(t).to receive(:construct_dependency).with(
        parent, 50, :ChangeRiskPolicyConfiguration, sandbox_payload_field: :data
      ).and_return('published_api_marker')
      obj = instance_double(Policy::Change::RiskPolicy, draft?: true, published_policy_id: 50, account_id: 2)
      h = {}
      t.send(:attach_published_policy_marker!, h, obj)
      expect(h[:published_policy_marker]).to eq('published_api_marker')
    end

    it 'no-ops when not draft' do
      t = described_class.new(dependency: false)
      obj = instance_double(Policy::Change::RiskPolicy, draft?: false, published_policy_id: 50, account_id: 2)
      h = {}
      t.send(:attach_published_policy_marker!, h, obj)
      expect(h).to eq({})
    end

    it 'no-ops when published_policy_id is blank' do
      t = described_class.new(dependency: false)
      obj = instance_double(Policy::Change::RiskPolicy, draft?: true, published_policy_id: nil, account_id: 2)
      h = {}
      t.send(:attach_published_policy_marker!, h, obj)
      expect(h).to eq({})
    end

    it 'sets nil api_name when parent record is missing' do
      t = described_class.new(dependency: false)
      unscoped = double('RiskPolicy.unscoped')
      allow(Policy::Change::RiskPolicy).to receive(:unscoped).and_return(unscoped)
      allow(unscoped).to receive(:find_by).with(id: 50, account_id: 2).and_return(nil)
      obj = instance_double(Policy::Change::RiskPolicy, draft?: true, published_policy_id: 50, account_id: 2)
      h = {}
      t.send(:attach_published_policy_marker!, h, obj)
      expect(h[:published_policy_marker]).to be_nil
    end
  end

  describe '#read_policy_detail_hash_for_export' do
    subject(:t) { described_class.new(dependency: false) }

    it 'returns {} when policy_detail is missing' do
      policy = instance_double('RiskPolicy', policy_detail: nil)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :condition_data)).to eq({})
    end

    it 'treats JSON null as empty hash' do
      pd = instance_double('Policy::PolicyDetail')
      allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return('null')
      allow(pd).to receive(:has_attribute?).with('condition_data').and_return(true)
      allow(pd).to receive(:read_attribute).with('condition_data').and_return(nil)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :condition_data)).to eq({})
    end

    it 'parses a JSON object string' do
      pd = instance_double('Policy::PolicyDetail')
      allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return('{"all":[]}')
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :condition_data)).to eq('all' => [])
    end

    it 'returns a dup when raw is already a Hash' do
      pd = instance_double('Policy::PolicyDetail')
      h = { 'all' => [] }
      allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return(h)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      out = t.send(:read_policy_detail_hash_for_export, policy, :condition_data)
      expect(out).to eq(h)
      expect(out).not_to be(h)
    end

    it 'falls back to read_attribute when before_type_cast yields nothing useful' do
      pd = instance_double('Policy::PolicyDetail')
      from_cast = { 'all' => [{ 'name' => 'change_type' }] }
      allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return('   ')
      allow(pd).to receive(:has_attribute?).with('condition_data').and_return(true)
      allow(pd).to receive(:read_attribute).with('condition_data').and_return(from_cast)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      out = t.send(:read_policy_detail_hash_for_export, policy, :condition_data)
      expect(out).to include('all')
      expect(out['all'].first['name']).to eq('change_type')
    end

    it 'falls back to read_attribute for action_data when before_type_cast is empty' do
      pd = instance_double('Policy::PolicyDetail')
      from_cast = { 'risk_assessment_sources' => { 'risk_profile' => { 'id' => 1 } } }
      allow(pd).to receive(:read_attribute_before_type_cast).with(:action_data).and_return(nil)
      allow(pd).to receive(:has_attribute?).with('action_data').and_return(true)
      allow(pd).to receive(:read_attribute).with('action_data').and_return(from_cast)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      out = t.send(:read_policy_detail_hash_for_export, policy, :action_data)
      expect(out.dig('risk_assessment_sources', 'risk_profile', 'id')).to eq(1)
    end

    it 'returns {} when casted action_data is strip-only with blank? false (coerce strip branch)' do
      strip_only = Class.new(String) do
        def blank?
          false
        end
      end.new(" \t ")
      pd = instance_double('Policy::PolicyDetail')
      allow(pd).to receive(:read_attribute_before_type_cast).with(:action_data).and_return(nil)
      allow(pd).to receive(:has_attribute?).with('action_data').and_return(true)
      allow(pd).to receive(:read_attribute).with('action_data').and_return(strip_only)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :action_data)).to eq({})
    end

    it 'reads from attributes_before_type_cast when read_attribute_before_type_cast is unavailable' do
      pd = double('PolicyDetail')
      allow(pd).to receive(:respond_to?).with(:read_attribute_before_type_cast).and_return(false)
      allow(pd).to receive(:attributes_before_type_cast).and_return({ 'condition_data' => '{"all":[]}' })
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :condition_data)).to eq('all' => [])
    end

    it 'returns empty hash for columns without cast fallback' do
      pd = instance_double('Policy::PolicyDetail')
      allow(pd).to receive(:read_attribute_before_type_cast).with(:position).and_return(nil)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :position)).to eq({})
    end

    it 'returns empty hash when JSON string parses to a non-hash' do
      pd = instance_double('Policy::PolicyDetail')
      allow(pd).to receive(:read_attribute_before_type_cast).with(:condition_data).and_return('[1]')
      allow(pd).to receive(:has_attribute?).with('condition_data').and_return(false)
      policy = instance_double('RiskPolicy', policy_detail: pd)
      expect(t.send(:read_policy_detail_hash_for_export, policy, :condition_data)).to eq({})
    end

    it 'returns {} when policy is nil' do
      expect(t.send(:read_policy_detail_hash_for_export, nil, :condition_data)).to eq({})
    end
  end

  describe '#coerce_policy_detail_column_to_hash' do
    subject(:t) { described_class.new(dependency: false) }

    # Line 132 treats normal whitespace strings as blank? before the String branch; use a
    # String whose blank? is false so execution reaches strip + line 138 (blank stripped).
    let(:whitespace_only_not_blank) do
      Class.new(String) do
        def blank?
          false
        end
      end.new("  \n\t  ")
    end

    it 'returns {} for blank stripped JSON strings' do
      expect(t.send(:coerce_policy_detail_column_to_hash, '   ')).to eq({})
    end

    it 'returns {} when strip is blank but raw.blank? is false (covers strip branch)' do
      expect(t.send(:coerce_policy_detail_column_to_hash, whitespace_only_not_blank)).to eq({})
    end

    it 'returns {} when JSON is invalid' do
      expect(t.send(:coerce_policy_detail_column_to_hash, '{not json')).to eq({})
    end

    it 'returns {} when JSON parses to a non-hash' do
      expect(t.send(:coerce_policy_detail_column_to_hash, '[1,2]')).to eq({})
    end

    it 'returns parsed hash for valid JSON object strings' do
      out = t.send(:coerce_policy_detail_column_to_hash, '{"k":1}')
      expect(out).to eq('k' => 1)
    end

    it 'returns {} for non-string non-hash raw values' do
      expect(t.send(:coerce_policy_detail_column_to_hash, 1)).to eq({})
      expect(t.send(:coerce_policy_detail_column_to_hash, [])).to eq({})
    end
  end

  describe '#embed_change_risk_profile_export!' do
    subject(:t) { described_class.new(dependency: false) }

    it 'returns when attrs is not a Hash' do
      expect(t.send(:embed_change_risk_profile_export!, 'x', :id, 1)).to be_nil
    end

    it 'returns when the id key is blank' do
      h = { risk_profile_id: '' }
      t.send(:embed_change_risk_profile_export!, h, :risk_profile_id, 9)
      expect(h[:risk_profile_id]).to eq('')
    end
  end

  describe '#coerce_marker_field_names_for_policy_export!' do
    subject(:t) { described_class.new(dependency: false) }

    it 'returns when marker is not a Hash' do
      expect { t.send(:coerce_marker_field_names_for_policy_export!, 'x') }.not_to raise_error
    end
  end
end
