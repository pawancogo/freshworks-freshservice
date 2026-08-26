# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ChangeRiskProfileTransformer, type: :unit do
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

  describe '#root_model' do
    it 'uses the nested field itself so sibling levels get distinct sandbox markers' do
      nested = instance_double(Itil::NestedField)
      allow(nested).to receive(:is_a?).with(Itil::NestedField).and_return(true)
      expect(described_class.new.send(:root_model, nested)).to eq(nested)
    end

    it 'delegates to the parent implementation for non-nested models' do
      other = instance_double('SomeModel')
      allow(other).to receive(:is_a?).with(Itil::NestedField).and_return(false)
      allow(other).to receive(:respond_to?).with(:im_dependency_root).and_return(false)
      expect(described_class.new.send(:root_model, other)).to eq(other)
    end

    it 'returns im_dependency_root from the superclass chain when set' do
      root = instance_double('RootDep')
      model = instance_double('SomeModel')
      allow(model).to receive(:is_a?).with(Itil::NestedField).and_return(false)
      allow(model).to receive(:respond_to?).with(:im_dependency_root).and_return(true)
      allow(model).to receive(:im_dependency_root).and_return(root)
      expect(described_class.new.send(:root_model, model)).to eq(root)
    end
  end

  describe '#field_module_type' do
    subject(:t) { described_class.new }

    it 'maps user evaluate_on values' do
      %w[requester requested_for current_user].each do |evaluate_on_name|
        t.evaluate_on = evaluate_on_name
        expect(t.field_module_type).to eq(:UserFieldConfiguration)
      end
    end

    it 'maps change_analysis' do
      t.evaluate_on = 'change_analysis'
      expect(t.field_module_type).to eq(:ChangeAnalysisFieldConfiguration)
    end

    it 'defaults to ChangeFieldConfiguration' do
      t.evaluate_on = 'change'
      expect(t.field_module_type).to eq(:ChangeFieldConfiguration)
    end

    it 'defaults to ChangeFieldConfiguration when evaluate_on is nil' do
      t.evaluate_on = nil
      expect(t.field_module_type).to eq(:ChangeFieldConfiguration)
    end
  end

  describe '#fields_list' do
    subject(:t) { described_class.new }

    it 'uses contact fields for requester-like evaluate_on' do
      %w[requester requested_for current_user].each do |evaluate_on_name|
        t.evaluate_on = evaluate_on_name
        list = [instance_double(Helpdesk::TicketField)]
        allow(contact_form).to receive(:contact_fields_from_cache).and_return(list)
        expect(t.fields_list).to eq(list)
      end
    end

    it 'uses the profile workspace change fields for other evaluate_on (same idea as ticket assignment policy + policy.workspace)' do
      t.evaluate_on = 'change'
      t.workspace = workspace
      expect(t.fields_list).to eq(ws_fields)
    end
  end

  describe '#field_column_name' do
    it 'returns column_name' do
      field = instance_double(Itil::ChangeField, column_name: 'impact')
      expect(described_class.new.field_column_name(field)).to eq('impact')
    end
  end

  describe '#field_choice_module_type' do
    it 'is ChangePicklistConfiguration' do
      expect(described_class.new.field_choice_module_type).to eq(:ChangePicklistConfiguration)
    end
  end

  describe '#mark' do
    it 'calls fetch_sandbox_marker with :score_conditions (config_export top-level key)' do
      t = described_class.new(dependency: false)
      profile = instance_double('RiskProfiles::RiskProfile', workspace_id: 8)
      t.risk_profile = profile
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(99)
      allow(root).to receive(:workspace_id).and_return(4)

      expect(t).to receive(:fetch_sandbox_marker).with(
        profile,
        Itil::ChangeField.name,
        :ChangeFieldConfiguration,
        99,
        :score_conditions,
        4,
        :sandbox
      ).and_return('marker_ref')

      expect(t.mark(root, :ChangeFieldConfiguration)).to eq('marker_ref')
    end

    it 'uses risk_profile workspace when root has no workspace_id' do
      t = described_class.new(dependency: false)
      profile = instance_double('RiskProfiles::RiskProfile', workspace_id: 20)
      t.risk_profile = profile
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(1)
      allow(root).to receive(:respond_to?).with(:workspace_id).and_return(true)
      allow(root).to receive(:workspace_id).and_return(nil)

      expect(t).to receive(:fetch_sandbox_marker).with(
        profile,
        Itil::ChangeField.name,
        :ChangePicklistConfiguration,
        1,
        :score_conditions,
        20,
        :sandbox
      ).and_return('m')

      expect(t.mark(root, :ChangePicklistConfiguration)).to eq('m')
    end

    it 'uses User namespace and user_id for UserConfiguration when root is an Agent' do
      t = described_class.new(dependency: false)
      profile = instance_double('RiskProfiles::RiskProfile', workspace_id: 8)
      t.risk_profile = profile
      root = Object.new
      def root.is_a?(mod); mod == ::Agent; end
      def root.class; ::Agent; end
      def root.id; 55; end
      def root.user_id; 2001; end
      def root.workspace_id; 3; end

      expect(t).to receive(:fetch_sandbox_marker).with(
        profile,
        User.name,
        :UserConfiguration,
        2001,
        :score_conditions,
        3,
        :sandbox
      ).and_return('user_marker')

      expect(t.mark(root, :UserConfiguration)).to eq('user_marker')
    end

    it 'uses global workspace when root and risk_profile have no workspace_id' do
      t = described_class.new(dependency: false)
      profile_obj = Object.new
      t.risk_profile = profile_obj
      root = instance_double(Itil::ChangeField)
      allow(root).to receive(:class).and_return(Itil::ChangeField)
      allow(root).to receive(:id).and_return(3)
      allow(root).to receive(:respond_to?).with(:workspace_id).and_return(true)
      allow(root).to receive(:workspace_id).and_return(nil)

      expect(t).to receive(:fetch_sandbox_marker).with(
        profile_obj,
        Itil::ChangeField.name,
        :ChangePicklistConfiguration,
        3,
        :score_conditions,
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

  describe '#transform_status_value' do
    it 'builds a dependency when a status exists' do
      t = described_class.new(dependency: false)
      t.risk_profile = instance_double('RiskProfiles::RiskProfile', workspace: workspace)
      status = instance_double(Itil::Status, id: 15, status_id: 3)
      allow(workspace).to receive(:change_status_values_from_cache).and_return([status])
      expect(t).to receive(:construct_dependency).with(status, 15, :ChangeFieldStatusConfiguration).and_return('dep')
      expect(t.transform_status_value(3)).to eq('dep')
    end

    it 'still calls construct_dependency when no status row exists' do
      t = described_class.new(dependency: false)
      t.risk_profile = instance_double('RiskProfiles::RiskProfile', workspace: workspace)
      allow(workspace).to receive(:change_status_values_from_cache).and_return([])
      expect(t).to receive(:construct_dependency).with(nil, 9, :ChangeFieldStatusConfiguration).and_return('skip')
      expect(t.transform_status_value(9)).to eq('skip')
    end

    it 'uses empty list when change_risk_sandbox_workspace is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      t = described_class.new(dependency: false)
      expect(t).to receive(:construct_dependency).with(nil, 6, :ChangeFieldStatusConfiguration).and_return('w')
      expect(t.transform_status_value(6)).to eq('w')
    end

    it 'wraps a single non-array value from change_status_values_from_cache in Array()' do
      t = described_class.new(dependency: false)
      t.risk_profile = instance_double('RiskProfiles::RiskProfile', workspace: workspace)
      status = instance_double(Itil::Status, id: 22, status_id: 11)
      allow(workspace).to receive(:change_status_values_from_cache).and_return(status)
      expect(t).to receive(:construct_dependency).with(status, 22, :ChangeFieldStatusConfiguration).and_return('z')
      expect(t.transform_status_value(11)).to eq('z')
    end
  end

  describe '#add_sandbox_marker' do
    it 'returns when model_obj is nil' do
      t = described_class.new(dependency: false)
      expect(t.add_sandbox_marker(nil, :ChangeFieldConfiguration)).to be_nil
    end

    it 'delegates to construct_dependency with model id' do
      t = described_class.new(dependency: false)
      change_field = instance_double(Itil::ChangeField, id: 5)
      expect(t).to receive(:construct_dependency).with(change_field, 5, :ChangeFieldConfiguration).and_return('marker')
      expect(t.add_sandbox_marker(change_field, :ChangeFieldConfiguration)).to eq('marker')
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
      expect(t).to receive(:mark).with(root, :ChangeFieldConfiguration, :score_conditions).and_return('m')
      expect(t.construct_dependency(model, 1, :ChangeFieldConfiguration)).to eq('m')
    end

    it 'passes sandbox_payload_field through to mark' do
      model = double('model')
      root = instance_double(Itil::ChangeField)
      allow(t).to receive(:root_model).with(model).and_return(root)
      expect(t).to receive(:mark).with(root, :ChangeRiskProfileConfiguration, :data).and_return('m')
      expect(
        t.construct_dependency(model, 1, :ChangeRiskProfileConfiguration, sandbox_payload_field: :data)
      ).to eq('m')
    end
  end

  describe '#transform_lookup_value' do
    subject(:t) { described_class.new(dependency: false) }

    it 'returns blank values unchanged' do
      expect(t.transform_lookup_value({ name: 'requester_id' }, nil)).to be_nil
      expect(t.transform_lookup_value({ name: 'requester_id' }, '')).to eq('')
    end

    it 'returns the raw value when the field is not in the lookup mapper' do
      expect(t.transform_lookup_value({ name: 'unknown_field' }, 'keep')).to eq('keep')
    end

    it 'delegates :source to transform_source_value' do
      expect(t).to receive(:transform_source_value).with(7).and_return('src-out')
      expect(t.transform_lookup_value({ name: 'source' }, 7)).to eq('src-out')
    end

    it 'resolves workspace_id via Account workspaces_from_cache_by_display_ids' do
      ws_target = instance_double(Workspace)
      workspaces_by_display = { 2 => ws_target }
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspaces_by_display)
      expect(t).to receive(:construct_dependency).with(ws_target, '2', :WorkspaceConfiguration).and_return('ws-marker')
      expect(t.transform_lookup_value({ name: 'workspace_id' }, '2')).to eq('ws-marker')
    end

    it 'passes nil workspace when display id is missing from workspaces_from_cache_by_display_ids' do
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
      expect(t).to receive(:construct_dependency).with(nil, '404', :WorkspaceConfiguration).and_return('marker-nil')
      expect(t.transform_lookup_value({ name: 'workspace_id' }, '404')).to eq('marker-nil')
    end

    it 'resolves requester_id via User and configuration_name' do
      user = instance_double(User, id: 88)
      user_template = instance_double(User)
      allow(User).to receive(:find_by).with(id: '88').and_return(user)
      allow(User).to receive(:new).and_return(user_template)
      allow(user_template).to receive(:safe_send).with(:configuration_name).and_return(:UserConfiguration)
      expect(t).to receive(:construct_dependency).with(user, '88', :UserConfiguration).and_return('u-marker')
      expect(t.transform_lookup_value({ name: 'requester_id' }, '88')).to eq('u-marker')
    end

    it 'resolves group_id via ActiveRecord::Base.const_get and configuration_name' do
      grp = instance_double(Group, id: 3)
      grp_template = instance_double(Group)
      allow(Group).to receive(:find_by).with(id: '3').and_return(grp)
      allow(Group).to receive(:new).and_return(grp_template)
      allow(grp_template).to receive(:safe_send).with(:configuration_name).and_return(:GroupConfiguration)
      expect(t).to receive(:construct_dependency).with(grp, '3', :GroupConfiguration).and_return('grp-marker')
      expect(t.transform_lookup_value({ name: 'group_id' }, '3')).to eq('grp-marker')
    end

    it 'returns the id when User is missing for a mapped lookup' do
      allow(User).to receive(:find_by).with(id: 1).and_return(nil)
      user_template = instance_double(User)
      allow(User).to receive(:new).and_return(user_template)
      allow(user_template).to receive(:safe_send).with(:configuration_name).and_return(:UserConfiguration)
      expect(t.transform_lookup_value({ name: 'requester_id' }, 1)).to eq(1)
    end
  end

  describe 'marker field_names for InstanceManagement::MarkerProcessor' do
    it 'skips normalize when api_markers is not an array' do
      t = described_class.new
      profile = instance_double('RiskProfiles::RiskProfile', sandbox_data: { api_markers: 'x' })
      expect { t.send(:normalize_profile_export_marker_field_names!, profile, {}) }.not_to raise_error
    end

    it 'rewrites api_markers field_names from ["data"] to ["score_conditions"] on profile and result_hash sandbox_data' do
      t = described_class.new
      profile = instance_double(
        'RiskProfiles::RiskProfile',
        sandbox_data: { api_markers: [{ 'field_names' => %w[data], marker_id: 'm1' }] }
      )
      result_hash = { sandbox_data: { api_markers: [{ field_names: %i[data], marker_id: 'm2' }] } }

      t.send(:normalize_profile_export_marker_field_names!, profile, result_hash)

      expect(profile.sandbox_data[:api_markers].first[:field_names]).to eq(%w[score_conditions])
      expect(result_hash[:sandbox_data][:api_markers].first[:field_names]).to eq(%w[score_conditions])
    end

    it 'does not change markers that already use score_conditions' do
      t = described_class.new
      profile = instance_double(
        'RiskProfiles::RiskProfile',
        sandbox_data: { api_markers: [{ field_names: %w[score_conditions], marker_id: 'ok' }] }
      )
      t.send(:normalize_profile_export_marker_field_names!, profile, {})

      expect(profile.sandbox_data[:api_markers].first[:field_names]).to eq(%w[score_conditions])
    end

    it 'adds config to marker field_names when export has weightage_distribution (MarkerProcessor contract)' do
      t = described_class.new
      marker = {
        field_names: %w[score_conditions],
        marker_id: 'changefieldconfiguration^1^2',
        model_config: 'ChangeFieldConfiguration',
        model_namespace: 'Itil::ChangeField'
      }
      profile = instance_double('RiskProfiles::RiskProfile', sandbox_data: { api_markers: [marker] })
      result_hash = { config: { type: 2, weightage_distribution: { 'text_1' => 5 } } }

      t.send(:normalize_profile_export_marker_field_names!, profile, result_hash)

      expect(marker[:field_names]).to eq(%w[score_conditions config])
    end

    it 'does not append config when weightage_distribution is missing or empty (skips merge branch)' do
      t = described_class.new
      marker = {
        field_names: %w[score_conditions],
        model_config: 'ChangeFieldConfiguration',
        model_namespace: 'Itil::ChangeField'
      }
      profile = instance_double('RiskProfiles::RiskProfile', sandbox_data: { api_markers: [marker] })

      t.send(:normalize_profile_export_marker_field_names!, profile, { config: {} })
      expect(marker[:field_names]).to eq(%w[score_conditions])

      t.send(:normalize_profile_export_marker_field_names!, profile, { config: { weightage_distribution: {} } })
      expect(marker[:field_names]).to eq(%w[score_conditions])
    end

    it 'does not duplicate config when field_names already includes config' do
      t = described_class.new
      marker = {
        field_names: %w[score_conditions config],
        model_config: 'ChangeFieldConfiguration',
        model_namespace: 'Itil::ChangeField'
      }
      profile = instance_double('RiskProfiles::RiskProfile', sandbox_data: { api_markers: [marker] })
      result_hash = { config: { weightage_distribution: { 'a' => 1 } } }

      t.send(:normalize_profile_export_marker_field_names!, profile, result_hash)

      expect(marker[:field_names]).to eq(%w[score_conditions config])
    end

    it 'ignores non-hash api_markers entries when merging config (merge early return)' do
      t = described_class.new
      marker = {
        field_names: %w[score_conditions],
        model_config: 'ChangeFieldConfiguration',
        model_namespace: 'Itil::ChangeField'
      }
      profile = instance_double(
        'RiskProfiles::RiskProfile',
        sandbox_data: { api_markers: ['ignored', marker] }
      )
      result_hash = { config: { weightage_distribution: { 'k' => 1 } } }

      expect { t.send(:normalize_profile_export_marker_field_names!, profile, result_hash) }.not_to raise_error
      expect(marker[:field_names]).to eq(%w[score_conditions config])
    end

    it 'does not append config when marker is not a change-field marker target' do
      t = described_class.new
      marker = {
        field_names: %w[score_conditions],
        model_config: 'WorkspaceConfiguration',
        model_namespace: 'Workspace'
      }
      profile = instance_double('RiskProfiles::RiskProfile', sandbox_data: { api_markers: [marker] })
      result_hash = { config: { weightage_distribution: { 'a' => 1 } } }

      t.send(:normalize_profile_export_marker_field_names!, profile, result_hash)

      expect(marker[:field_names]).to eq(%w[score_conditions])
    end

    it 'normalizes result_hash sandbox_data when profile is nil' do
      t = described_class.new
      markers = [{ field_names: %w[data] }]
      result = { sandbox_data: { api_markers: markers } }
      t.send(:normalize_profile_export_marker_field_names!, nil, result)
      expect(markers.first[:field_names]).to eq(%w[score_conditions])
    end
  end

  describe '#profile_export_has_weightage_distribution?' do
    subject(:t) { described_class.new }

    it 'returns false when result_hash is not a Hash' do
      expect(t.send(:profile_export_has_weightage_distribution?, nil)).to be(false)
      expect(t.send(:profile_export_has_weightage_distribution?, [])).to be(false)
    end

    it 'returns false when config is missing or not a Hash' do
      expect(t.send(:profile_export_has_weightage_distribution?, {})).to be(false)
      expect(t.send(:profile_export_has_weightage_distribution?, { config: nil })).to be(false)
      expect(t.send(:profile_export_has_weightage_distribution?, { config: 'x' })).to be(false)
    end

    it 'returns false when weightage_distribution is missing, not a Hash, or empty' do
      expect(t.send(:profile_export_has_weightage_distribution?, { config: { type: 1 } })).to be(false)
      expect(t.send(:profile_export_has_weightage_distribution?, { config: { weightage_distribution: {} } })).to be(false)
      expect(t.send(:profile_export_has_weightage_distribution?, { config: { weightage_distribution: [] } })).to be(false)
    end

    it 'returns true for string-keyed config and non-empty weightage_distribution' do
      result = { 'config' => { 'weightage_distribution' => { 'a' => 1 } } }
      expect(t.send(:profile_export_has_weightage_distribution?, result)).to be(true)
    end

    it 'returns true when weightage_distribution uses string keys under symbol config' do
      result = { config: { 'weightage_distribution' => { 'a' => 1 } } }
      expect(t.send(:profile_export_has_weightage_distribution?, result)).to be(true)
    end
  end

  describe '#change_risk_marker_should_include_config_weightage?' do
    subject(:t) { described_class.new }

    it 'uses the raw marker when it does not respond to deep_symbolize_keys' do
      raw_like = Class.new do
        def initialize(data)
          @data = data
        end

        def respond_to?(method_name, _include_private = false)
          return false if method_name == :deep_symbolize_keys

          super
        end

        def [](key)
          @data[key]
        end
      end.new(
        field_names: %w[score_conditions],
        model_config: 'ChangeFieldConfiguration',
        model_namespace: 'Itil::ChangeField'
      )

      expect(t.send(:change_risk_marker_should_include_config_weightage?, raw_like)).to be(true)
    end

    it 'returns false when field_names omits score_conditions' do
      marker = { field_names: %w[data], model_config: 'ChangeFieldConfiguration', model_namespace: 'Itil::ChangeField' }
      expect(t.send(:change_risk_marker_should_include_config_weightage?, marker)).to be(false)
    end

    it 'returns false when model does not target change fields' do
      marker = { field_names: %w[score_conditions], model_config: 'OtherConfiguration', model_namespace: 'Other' }
      expect(t.send(:change_risk_marker_should_include_config_weightage?, marker)).to be(false)
    end
  end

  describe '#merge_config_into_change_risk_marker_field_names!' do
    subject(:t) { described_class.new }

    it 'returns early when marker is not a Hash' do
      expect { t.send(:merge_config_into_change_risk_marker_field_names!, 'x') }.not_to raise_error
    end

    it 'returns early when should_include_config_weightage is false' do
      marker = { field_names: %w[score_conditions], model_config: 'WorkspaceConfiguration' }
      t.send(:merge_config_into_change_risk_marker_field_names!, marker)
      expect(marker[:field_names]).to eq(%w[score_conditions])
    end
  end

  describe 'field_conditions / weightage_distribution key alignment (config_export)' do
    subject(:t) { described_class.new }

    it 'rekeys field_conditions to match the first condition name after leaves are written' do
      score_payload = {
        field_conditions: {
          'msf_custom_stale_111' => {
            condition_groups: [
              { conditions: [{ name: 'msf_custom_resolved_222', value: '1', evaluate_on: 'change' }] }
            ]
          }
        }
      }
      t.send(:rekey_field_conditions_hash_keys_to_match_leaves!, score_payload)
      expect(score_payload[:field_conditions].keys).to contain_exactly('msf_custom_resolved_222')
      expect(score_payload[:field_conditions]['msf_custom_resolved_222'][:condition_groups].first[:conditions].first[:name]).to eq('msf_custom_resolved_222')
    end

    it 'rekeys weightage_distribution custom field keys to field.name for the current account' do
      field = instance_double(Itil::ChangeField, name: 'custom_decimal_999', column_name: 'custom_decimal_111', default_field?: false)
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
      t.evaluate_on = :change
      t.workspace = workspace
      t.risk_profile = instance_double('RiskProfiles::RiskProfile')
      allow(workspace).to receive(:change_fields_with_planning).and_return([field])
      expect(t).to receive(:field_api_name).with('custom_decimal_999', :change).and_return('custom_decimal_999')

      result = {
        config: { type: 2, weightage_distribution: { 'custom_decimal_111' => 1, 'subject' => 1 } }
      }
      t.send(:rekey_config_weightage_distribution_keys_to_match_fields!, result)
      weight_dist = result[:config][:weightage_distribution] || result[:config]['weightage_distribution']
      expect(weight_dist['custom_decimal_999']).to eq(1)
      expect(weight_dist['subject'] || weight_dist[:subject]).to eq(1)
    end

    it 'keeps weightage_distribution when config is HashWithIndifferentAccess (Blueprinter-style)' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
      t.evaluate_on = :change
      t.workspace = workspace
      allow(workspace).to receive(:change_fields_with_planning).and_return([])

      result = {
        config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 50, 'status' => 50 } }.with_indifferent_access
      }
      t.send(:rekey_config_weightage_distribution_keys_to_match_fields!, result)
      weight_dist = result[:config][:weightage_distribution] || result[:config]['weightage_distribution']
      expect(weight_dist).to eq({ 'subject' => 50, 'status' => 50 })
    end

    it 'rekeys weightage when config lives only under the string key config' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
      t.evaluate_on = :change
      t.workspace = workspace
      allow(workspace).to receive(:change_fields_with_planning).and_return([])

      result = { 'config' => { 'type' => 2, 'weightage_distribution' => { 'a' => 1 } } }
      t.send(:rekey_config_weightage_distribution_keys_to_match_fields!, result)
      cfg = result[:config]
      weight_dist = cfg['weightage_distribution'] || cfg[:weightage_distribution]
      expect(weight_dist).to eq({ 'a' => 1 })
      expect(result).not_to have_key('config')
    end

    it 'returns early when config has no weightage_distribution' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
      t.evaluate_on = :change
      t.workspace = workspace
      allow(workspace).to receive(:change_fields_with_planning).and_return([])

      result = { config: { 'type' => 1 } }
      t.send(:rekey_config_weightage_distribution_keys_to_match_fields!, result)
      expect(result[:config]).to eq('type' => 1)
    end

    it 'returns early when result_hash has no config' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(Account).to receive(:current).and_return(account)
      t.evaluate_on = :change
      t.workspace = workspace
      result = { other: 1 }
      t.send(:rekey_config_weightage_distribution_keys_to_match_fields!, result)
      expect(result).to eq(other: 1)
    end

    it 'does not drop a second field_conditions block when two buckets share the same canonical key' do
      shared = 'same_marker'
      score_payload = {
        field_conditions: {
          'dep11_src' => {
            condition_groups: [
              { conditions: [{ name: shared, value: 'cat', evaluate_on: 'change', field_type: 'custom_dropdown' }] }
            ]
          },
          'dep12_src' => {
            condition_groups: [
              { conditions: [{ name: shared, value: 'sub', evaluate_on: 'change', field_type: 'custom_dropdown' }] }
            ]
          }
        }
      }
      t.send(:rekey_field_conditions_hash_keys_to_match_leaves!, score_payload)
      expect(score_payload[:field_conditions].keys).to contain_exactly(shared, 'dep12_src')
      expect(score_payload[:field_conditions][shared][:condition_groups].first[:conditions].first[:value]).to eq('cat')
      expect(score_payload[:field_conditions]['dep12_src'][:condition_groups].first[:conditions].first[:value]).to eq('sub')
    end
  end

  describe '#transform_source_value' do
    it 'returns the value unchanged' do
      allow(account).to receive(:ticket_sources_from_cache).and_return([])
      expect(described_class.new.transform_source_value(42)).to eq(42)
    end
  end

  describe '#transform_field_value' do
    subject(:t) { described_class.new }

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
      allow(account).to receive(:id).and_return(42)
    end

    it 'delegates to the concern when the condition is not a dropdown picklist case' do
      condition = { field_type: 'nested_field', name: 'some_nested', evaluate_on: 'change' }
      allow(t).to receive(:transform_lookup_value).with(condition, 'raw').and_return('lookup_result')
      expect(t.transform_field_value(condition, 'raw')).to eq('lookup_result')
    end

    it 'resolves requester_id numeric id via LOOKUP (User + UserConfiguration marker)' do
      user = instance_double(User)
      allow(User).to receive(:find_by).with(id: 295_417).and_return(user)
      allow(t).to receive(:construct_dependency).with(user, 295_417, :UserConfiguration).and_return('marker-user')

      condition = {
        name: 'requester_id',
        field_type: 'custom_lookup',
        evaluate_on: 'change'
      }
      expect(t.transform_field_value(condition, 295_417)).to eq('marker-user')
    end

    it 'leaves requester_id value unchanged when user is not found' do
      allow(User).to receive(:find_by).and_return(nil)
      condition = { name: 'requester_id', field_type: 'custom_lookup', evaluate_on: 'change' }
      expect(t.transform_field_value(condition, 999)).to eq(999)
    end

    it 'delegates to the concern when the resolved field is not an Itil::NestedField' do
      change_field = instance_double(Itil::ChangeField, name: 'priority', column_name: 'priority')
      allow(workspace).to receive(:change_fields_with_planning).and_return([change_field])
      condition = { field_type: 'custom_dropdown', name: 'priority', evaluate_on: 'change' }
      allow(change_field).to receive(:picklist_values).and_return([])
      expect(t.transform_field_value(condition, '1')).to eq('1')
    end

    context 'when the field is Itil::NestedField' do
      let(:custom_form) { instance_double(Itil::ChangeField) }
      # Plain double: NestedField has no #picklist_values in the model API, but export uses the
      # concern’s fetch_picklist(field, …) which calls picklist_values on the resolved field.
      let(:nested_field) do
        double(
          'Itil::NestedField',
          custom_form_field: custom_form,
          level: 2,
          name: 'nf_sub',
          column_name: 'gf_string_01'
        )
      end

      before do
        allow(workspace).to receive(:change_fields_with_planning).and_return([nested_field])
      end

      it 'matches by :value for custom_dropdown and resolves the picklist via fetch_picklist (picklist_values)' do
        choice = instance_double(Itil::PicklistValue, entity_api_name: 'choice_api')
        allow(choice).to receive(:safe_send).with(:value).and_return('Alpha')
        allow(nested_field).to receive(:picklist_values).and_return([choice])
        expect(t).to receive(:construct_dependency).with(choice, 'Alpha', :ChangePicklistConfiguration).and_return('marker')

        condition = { field_type: 'custom_dropdown', name: 'nf_sub', evaluate_on: 'change' }
        expect(t.transform_field_value(condition, 'Alpha')).to eq('marker')
      end

      it 'matches by :display_id for custom_multi_select_dropdown' do
        choice = instance_double(Itil::PicklistValue, entity_api_name: 'choice_api')
        allow(choice).to receive(:safe_send).with(:display_id).and_return(11_002)
        allow(nested_field).to receive(:picklist_values).and_return([choice])
        expect(t).to receive(:construct_dependency).with(choice, '11002', :ChangePicklistConfiguration).and_return('marker')

        condition = {
          field_type: 'custom_multi_select_dropdown',
          name: 'gf_string_01',
          evaluate_on: 'change'
        }
        expect(t.transform_field_value(condition, '11002')).to eq('marker')
      end

      it 'returns the raw value when no choice row matches (construct_dependency with nil picklist)' do
        other = instance_double(Itil::PicklistValue)
        allow(other).to receive(:safe_send).with(:value).and_return('Other')
        allow(nested_field).to receive(:picklist_values).and_return([other])

        condition = { field_type: 'custom_dropdown', name: 'nf_sub', evaluate_on: 'change' }
        expect(t.transform_field_value(condition, 'nope')).to eq('nope')
      end

      it 'returns the raw value when picklist_values is nil' do
        allow(nested_field).to receive(:picklist_values).and_return(nil)

        condition = { field_type: 'custom_dropdown', name: 'nf_sub', evaluate_on: 'change' }
        expect(t.transform_field_value(condition, 'Alpha')).to eq('Alpha')
      end
    end
  end

  describe '#transform' do
    it 'keeps score_conditions and strips published_risk_profile_id when not dep_required' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskProfile',
        present?: true,
        draft?: false,
        published_risk_profile_id: nil,
        account_id: 1,
        workspace: workspace,
        sandbox_data: nil
      )
      incoming = {
        score_conditions: { field_conditions: {} },
        published_risk_profile_id: 9
      }
      allow(t).to receive(:transform_score_conditions_structure)
      out, = t.transform(incoming.deep_dup, obj)
      expect(out[:score_conditions]).to be_a(Hash)
      expect(out).not_to have_key(:published_risk_profile_id)
      expect(t).to have_received(:transform_score_conditions_structure)
    end

    it 'walks score conditions but does not merge when dependency export is required' do
      t = described_class.new(dependency: true)
      obj = instance_double(
        'RiskProfile',
        present?: true,
        draft?: false,
        published_risk_profile_id: 9,
        account_id: 1,
        workspace: workspace,
        sandbox_data: nil
      )
      incoming = {
        score_conditions: { field_conditions: { 'a' => { condition_groups: [] } } },
        published_risk_profile_id: 9
      }
      allow(t).to receive(:transform_score_conditions_structure)
      out, = t.transform(incoming.deep_dup, obj)
      expect(out[:published_risk_profile_id]).to eq(9)
      expect(t).to have_received(:transform_score_conditions_structure)
    end

    it 'skips attach_published_profile_marker! when object is nil' do
      t = described_class.new(dependency: false)
      incoming = { score_conditions: { field_conditions: {} }, published_risk_profile_id: 1 }
      allow(t).to receive(:transform_score_conditions_structure)
      expect(t).not_to receive(:attach_published_profile_marker!)
      t.transform(incoming.deep_dup, nil)
    end

    it 'attaches published_profile_marker when object is a draft with a published_risk_profile_id' do
      t = described_class.new(dependency: false)
      parent = instance_double(RiskProfiles::RiskProfile, id: 5, api_name: 'published_from_transform')
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 5, account_id: 2).and_return(parent)
      expect(t).to receive(:construct_dependency).with(
        parent, 5, :ChangeRiskProfileConfiguration, sandbox_payload_field: :data
      ).and_return('published_from_transform')
      obj = instance_double(
        'RiskProfile',
        draft?: true,
        published_risk_profile_id: 5,
        account_id: 2,
        workspace: workspace,
        sandbox_data: nil,
        score_conditions: { 'field_conditions' => {} }
      )
      incoming = { score_conditions: { field_conditions: {} }, published_risk_profile_id: 9 }
      allow(t).to receive(:transform_score_conditions_structure)
      out, = t.transform(incoming.deep_dup, obj)
      expect(out[:published_profile_marker]).to eq('published_from_transform')
    end

    it 'rekeys score_conditions and weightage after structure transform when not dep_required' do
      t = described_class.new(dependency: false)
      obj = instance_double(
        'RiskProfile',
        present?: true,
        draft?: false,
        published_risk_profile_id: nil,
        account_id: 1,
        workspace: workspace,
        sandbox_data: nil
      )
      incoming = { score_conditions: { field_conditions: {} }, published_risk_profile_id: 9 }
      allow(t).to receive(:transform_score_conditions_structure)
      allow(t).to receive(:rekey_profile_score_condition_container_keys!)
      t.transform(incoming.deep_dup, obj)
      expect(t).to have_received(:rekey_profile_score_condition_container_keys!)
    end

    it 'falls back to object.score_conditions when result_hash score_conditions is blank' do
      t = described_class.new(dependency: false)
      from_obj = { field_conditions: { 'k' => { condition_groups: [] } } }
      obj = instance_double(
        'RiskProfile',
        present?: true,
        draft?: false,
        published_risk_profile_id: nil,
        account_id: 1,
        workspace: workspace,
        sandbox_data: nil,
        score_conditions: from_obj
      )
      incoming = { score_conditions: {}, published_risk_profile_id: 9 }
      allow(t).to receive(:transform_score_conditions_structure) do |score_conditions_hash|
        expect(score_conditions_hash[:field_conditions]).to eq(from_obj[:field_conditions].deep_symbolize_keys)
      end
      allow(t).to receive(:rekey_profile_score_condition_container_keys!)
      t.transform(incoming.deep_dup, obj)
      expect(t).to have_received(:transform_score_conditions_structure)
    end
  end

  describe '#transform_score_conditions_structure' do
    it 'no-ops when score_conditions is blank' do
      t = described_class.new
      expect { t.send(:transform_score_conditions_structure, nil) }.not_to raise_error
    end

    it 'no-ops when score_conditions is an empty hash (blank?)' do
      t = described_class.new
      expect { t.send(:transform_score_conditions_structure, {}) }.not_to raise_error
    end

    it 'returns early when field_conditions is blank' do
      t = described_class.new
      expect { t.send(:transform_score_conditions_structure, { field_conditions: nil }) }.not_to raise_error
    end

    it 'returns early when field_conditions is not a hash' do
      t = described_class.new
      expect { t.send(:transform_score_conditions_structure, { field_conditions: [] }) }.not_to raise_error
    end

    it 'TC-022: Verify scores and weights are synced accurately — walks field_conditions entries' do
      t = described_class.new
      entry = { condition_groups: [{ conditions: [{ evaluate_on: 'change', name: 'status', field_type: 'custom_dropdown', value: 1 }] }] }
      allow(t).to receive(:export_change_risk_condition_leaf_for_config_export!)
      t.send(:transform_score_conditions_structure, { field_conditions: { 'a' => entry } })
      expect(t).to have_received(:export_change_risk_condition_leaf_for_config_export!).at_least(:once)
    end
  end

  describe '#transform_condition_groups_for_entry' do
    it 'returns when groups is not an array' do
      t = described_class.new
      expect { t.send(:transform_condition_groups_for_entry, { condition_groups: {} }) }.not_to raise_error
    end
  end

  describe '#transform_conditions_in_group' do
    it 'returns when conditions is not an array' do
      t = described_class.new
      expect { t.send(:transform_conditions_in_group, { conditions: {} }) }.not_to raise_error
    end

    it 'skips non-hash condition rows' do
      t = described_class.new
      expect(t).not_to receive(:transform_single_score_condition)
      t.send(:transform_conditions_in_group, { conditions: ['x'] })
    end
  end

  describe '#transform_single_score_condition' do
    it 'delegates to export_change_risk_condition_leaf_for_config_export!' do
      t = described_class.new
      condition_row = { 'evaluate_on' => 'change', 'name' => 'status' }
      expect(t).to receive(:export_change_risk_condition_leaf_for_config_export!) do |export_arg|
        expect(export_arg).to include(evaluate_on: 'change', name: 'status')
      end
      t.send(:transform_single_score_condition, condition_row)
    end
  end

  describe '#attach_published_profile_marker!' do
    it 'sets published reference via construct_dependency (SDK marker) when draft' do
      t = described_class.new(dependency: false)
      parent = instance_double(RiskProfiles::RiskProfile, id: 77, api_name: 'published_prof')
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 77, account_id: 3).and_return(parent)
      expect(t).to receive(:construct_dependency).with(
        parent, 77, :ChangeRiskProfileConfiguration, sandbox_payload_field: :data
      ).and_return('published_prof_marker')
      obj = instance_double('DraftProfile', draft?: true, published_risk_profile_id: 77, account_id: 3)
      attach_result = {}
      t.send(:attach_published_profile_marker!, attach_result, obj)
      expect(attach_result[:published_profile_marker]).to eq('published_prof_marker')
    end

    it 'no-ops when not draft' do
      t = described_class.new(dependency: false)
      obj = instance_double('RiskProfile', draft?: false, published_risk_profile_id: 77, account_id: 3)
      attach_result = {}
      t.send(:attach_published_profile_marker!, attach_result, obj)
      expect(attach_result).to eq({})
    end

    it 'no-ops when published_risk_profile_id is blank' do
      t = described_class.new(dependency: false)
      obj = instance_double('DraftProfile', draft?: true, published_risk_profile_id: nil, account_id: 3)
      attach_result = {}
      t.send(:attach_published_profile_marker!, attach_result, obj)
      expect(attach_result).to eq({})
    end

    it 'does not set published_profile_marker when parent profile is missing' do
      t = described_class.new(dependency: false)
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 77, account_id: 3).and_return(nil)
      obj = instance_double('DraftProfile', draft?: true, published_risk_profile_id: 77, account_id: 3)
      attach_result = {}
      t.send(:attach_published_profile_marker!, attach_result, obj)
      expect(attach_result[:published_profile_marker]).to be_nil
    end
  end

  describe '#dropdown_picklist_condition? (branch coverage)' do
    subject(:t) { described_class.new }

    it 'is true for custom_multi_select_dropdown' do
      expect(t.send(:dropdown_picklist_condition?, { field_type: 'custom_multi_select_dropdown', name: 'x' })).to be true
    end

    it 'is true for custom_dropdown when name is not in the lookup mapper' do
      expect(t.send(:dropdown_picklist_condition?, { field_type: 'custom_dropdown', name: 'priority' })).to be true
    end

    it 'is false for custom_dropdown when name is in the lookup mapper' do
      expect(t.send(:dropdown_picklist_condition?, { field_type: 'custom_dropdown', name: 'group_id' })).to be false
    end

    it 'is false for other field types' do
      expect(t.send(:dropdown_picklist_condition?, { field_type: 'text', name: 'n' })).to be false
    end
  end

  describe '#nested_picklist_match_key' do
    it 'returns :display_id for custom_multi_select_dropdown' do
      t = described_class.new
      expect(t.send(:nested_picklist_match_key, { field_type: 'custom_multi_select_dropdown' })).to eq(:display_id)
    end

    it 'returns :value otherwise' do
      t = described_class.new
      expect(t.send(:nested_picklist_match_key, { field_type: 'custom_dropdown' })).to eq(:value)
    end
  end

  describe '#transform_field_value picklist wiring (non-nested)' do
    subject(:t) { described_class.new }

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
      allow(account).to receive(:id).and_return(99)
    end

    it 'calls fetch_picklist with :display_id for custom_multi_select_dropdown' do
      fld = instance_double(Itil::ChangeField, column_name: 'cf_multi')
      allow(workspace).to receive(:change_fields_with_planning).and_return([fld])
      expect(t).to receive(:fetch_picklist).with(fld, '55', :display_id).and_return('disp-dep')
      cond = { field_type: 'custom_multi_select_dropdown', name: 'cf_multi', evaluate_on: 'change' }
      expect(t.transform_field_value(cond, '55')).to eq('disp-dep')
    end

    it 'calls fetch_picklist with :value for flat custom_dropdown when name is not in the lookup mapper' do
      fld = instance_double(Itil::ChangeField, name: 'priority', column_name: 'priority')
      allow(workspace).to receive(:change_fields_with_planning).and_return([fld])
      expect(t).to receive(:fetch_picklist).with(fld, '2', :value).and_return('pv')
      cond = { field_type: 'custom_dropdown', name: 'priority', evaluate_on: 'change' }
      expect(t.transform_field_value(cond, '2')).to eq('pv')
    end

    it 'delegates to transform_lookup_value for custom_dropdown with mapped lookup name' do
      cond = { field_type: 'custom_dropdown', name: 'group_id', evaluate_on: 'change' }
      expect(t).to receive(:transform_lookup_value).with(cond, '1').and_return('lk')
      expect(t.transform_field_value(cond, '1')).to eq('lk')
    end
  end

  describe '#score_condition_picklist_field_value' do
    subject(:t) { described_class.new }

    let(:fld) { instance_double(Itil::ChangeField) }

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
    end

    it 'calls fetch_picklist with :display_id for custom_multi_select_dropdown' do
      expect(t).to receive(:fetch_picklist).with(fld, '9', :display_id).and_return('dep')
      cond = { field_type: 'custom_multi_select_dropdown' }
      expect(t.send(:score_condition_picklist_field_value, cond, '9', fld)).to eq('dep')
    end

    it 'calls fetch_picklist with :value for other dropdown picklist types' do
      expect(t).to receive(:fetch_picklist).with(fld, '3', :value).and_return('dep2')
      cond = { field_type: 'custom_dropdown' }
      expect(t.send(:score_condition_picklist_field_value, cond, '3', fld)).to eq('dep2')
    end
  end

  describe '#read_config_hash and #read_weightage_distribution' do
    subject(:t) { described_class.new }

    it 'returns nil when config is missing or not a hash' do
      expect(t.send(:read_config_hash, {})).to be_nil
      expect(t.send(:read_config_hash, { config: [] })).to be_nil
    end

    it 'returns nil when weightage_distribution is empty' do
      expect(t.send(:read_weightage_distribution, { weightage_distribution: {} })).to be_nil
    end

    it 'returns nil when weightage_distribution is not a Hash' do
      expect(t.send(:read_weightage_distribution, { weightage_distribution: [] })).to be_nil
      expect(t.send(:read_weightage_distribution, { 'weightage_distribution' => 'x' })).to be_nil
    end
  end

  describe '#write_weightage_distribution! string-key branch' do
    subject(:t) { described_class.new }

    it 'writes only string weightage_distribution when symbol key is absent' do
      result = { 'config' => { 'type' => 1, 'weightage_distribution' => { 'a' => 1 } } }
      cfg = result['config']
      t.send(:write_weightage_distribution!, result, cfg, { 'b' => 2 })
      expect(result[:config]).to be_a(Hash)
      weight_dist = result[:config]['weightage_distribution'] || result[:config][:weightage_distribution]
      expect(weight_dist).to eq({ 'b' => 2 })
      expect(result).not_to have_key('config')
    end

    it 'drops string weightage_distribution after assigning symbol key on a plain Hash config' do
      result = {
        config: {
          type: 1,
          weightage_distribution: { old: 1 },
          'weightage_distribution' => { legacy: 99 }
        }
      }
      cfg = result[:config]
      t.send(:write_weightage_distribution!, result, cfg, { newk: 50 })
      expect(result[:config][:weightage_distribution]).to eq({ newk: 50 })
      expect(result[:config].key?('weightage_distribution')).to be(false)
    end
  end

  describe '#rekey_weightage_distribution_key' do
    subject(:t) { described_class.new }

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
    end

    it 'returns the old key when resolved name matches the key string' do
      allow(workspace).to receive(:change_fields_with_planning).and_return([])
      expect(t.send(:rekey_weightage_distribution_key, 'subject')).to eq('subject')
    end

    it 'rekeys via field_api_name when export column differs from the field name (sandbox markers)' do
      field = instance_double(Itil::ChangeField, name: 'resolved_weight_key', column_name: 'export_col_1', default_field?: false)
      allow(workspace).to receive(:change_fields_with_planning).and_return([field])
      profile = instance_double('RiskProfiles::RiskProfile')
      t.risk_profile = profile
      expect(t).to receive(:field_api_name).with('resolved_weight_key', :change).and_return('marker_ref')
      expect(t).to receive(:coalesce_rekey).with('marker_ref', 'export_col_1').and_call_original
      expect(t.send(:rekey_weightage_distribution_key, 'export_col_1')).to eq('marker_ref')
    end

    it 'coalesces to a Symbol when the weightage key is a Symbol and the field name differs' do
      field = instance_double(Itil::ChangeField, name: 'weight_resolved', column_name: 'weight_export', default_field?: false)
      allow(workspace).to receive(:change_fields_with_planning).and_return([field])
      profile = instance_double('RiskProfiles::RiskProfile')
      t.risk_profile = profile
      expect(t).to receive(:field_api_name).with('weight_resolved', :change).and_return('weight_resolved')
      expect(t).to receive(:coalesce_rekey).with('weight_resolved', :weight_export).and_call_original
      expect(t.send(:rekey_weightage_distribution_key, :weight_export)).to eq(:weight_resolved)
    end

    it 'uses field.name when the field is a default field (branch before risk_profile / field_api_name)' do
      field = instance_double(Itil::ChangeField, name: 'subject', column_name: 'export_subject_col', default_field?: true)
      allow(workspace).to receive(:change_fields_with_planning).and_return([field])
      t.risk_profile = instance_double('RiskProfiles::RiskProfile')
      expect(t).not_to receive(:field_api_name)
      expect(t.send(:rekey_weightage_distribution_key, 'export_subject_col')).to eq('subject')
    end

    it 'uses field.name without field_api_name when risk_profile is blank' do
      field = instance_double(Itil::ChangeField, name: 'custom_plain', column_name: 'export_plain', default_field?: false)
      allow(workspace).to receive(:change_fields_with_planning).and_return([field])
      t.risk_profile = nil
      expect(t).not_to receive(:field_api_name)
      expect(t.send(:rekey_weightage_distribution_key, 'export_plain')).to eq('custom_plain')
    end
  end

  describe '#coalesce_rekey' do
    it 'returns old_key when new_name string-equals old_key' do
      t = described_class.new
      expect(t.send(:coalesce_rekey, 'same', 'same')).to eq('same')
      expect(t.send(:coalesce_rekey, 'same', :same)).to eq(:same)
    end

    it 'returns new_name as String when old_key is a String and names differ' do
      t = described_class.new
      expect(t.send(:coalesce_rekey, 'resolved', 'stale')).to eq('resolved')
    end

    it 'returns a symbol when old_key is a Symbol' do
      t = described_class.new
      expect(t.send(:coalesce_rekey, 'newname', :oldkey)).to eq(:newname)
    end
  end

  describe '#canonical_key_for_field_conditions_block' do
    subject(:t) { described_class.new }

    it 'falls back to old_key when no condition name and no matching field' do
      allow(t).to receive(:find_field_by_export_name).and_return(nil)
      entry = { condition_groups: [{ conditions: [{ value: '1', evaluate_on: 'change' }] }] }
      expect(t.send(:canonical_key_for_field_conditions_block, 'orphan_key', entry)).to eq('orphan_key')
    end

    it 'uses find_field_by_export_name when the entry has no exported condition names' do
      field = instance_double(Itil::ChangeField, name: 'resolved_from_export')
      allow(t).to receive(:find_field_by_export_name).with('export_bucket').and_return(field)
      entry = { condition_groups: [{ conditions: [{ value: '1', evaluate_on: 'change' }] }] }
      expect(t.send(:canonical_key_for_field_conditions_block, 'export_bucket', entry)).to eq('resolved_from_export')
    end

    it 'falls back to stringified Symbol old_key when no name and no field' do
      allow(t).to receive(:find_field_by_export_name).with('sym_bucket').and_return(nil)
      entry = { condition_groups: [] }
      expect(t.send(:canonical_key_for_field_conditions_block, :sym_bucket, entry)).to eq('sym_bucket')
    end
  end

  describe '#each_condition_hash_in_entry edge cases' do
    subject(:t) { described_class.new }

    it 'returns when condition_groups is not an array' do
      yielded = []
      t.send(:each_condition_hash_in_entry, { condition_groups: {} }) { |condition_hash| yielded << condition_hash }
      expect(yielded).to be_empty
    end

    it 'skips groups that are not hashes' do
      yielded = []
      t.send(:each_condition_hash_in_entry, { condition_groups: ['x'] }) { |condition_hash| yielded << condition_hash }
      expect(yielded).to be_empty
    end

    it 'skips when conditions is not an array' do
      yielded = []
      t.send(:each_condition_hash_in_entry, { condition_groups: [{ conditions: {} }] }) do |condition_hash|
        yielded << condition_hash
      end
      expect(yielded).to be_empty
    end

    it 'skips non-hash condition rows' do
      yielded = []
      t.send(:each_condition_hash_in_entry, { condition_groups: [{ conditions: ['x'] }] }) do |condition_hash|
        yielded << condition_hash
      end
      expect(yielded).to be_empty
    end
  end

  describe '#coerce_marker_field_names_to_score_conditions!' do
    it 'returns when field_names normalizes to something other than data' do
      t = described_class.new
      marker_hash = { field_names: %w[score_conditions] }
      t.send(:coerce_marker_field_names_to_score_conditions!, marker_hash)
      expect(marker_hash[:field_names]).to eq(%w[score_conditions])
    end

    it 'returns when marker is not a Hash' do
      t = described_class.new
      expect { t.send(:coerce_marker_field_names_to_score_conditions!, 'x') }.not_to raise_error
    end

    it 'rewrites data-only markers to score_conditions and drops string field_names' do
      t = described_class.new
      marker_hash = { 'field_names' => %w[data] }
      t.send(:coerce_marker_field_names_to_score_conditions!, marker_hash)
      expect(marker_hash[:field_names]).to eq(%w[score_conditions])
      expect(marker_hash).not_to have_key('field_names')
    end

    it 'returns when field_names is blank so normalized == data is never evaluated' do
      t = described_class.new
      empty_names = { field_names: [] }
      t.send(:coerce_marker_field_names_to_score_conditions!, empty_names)
      expect(empty_names[:field_names]).to eq([])

      missing_names = {}
      t.send(:coerce_marker_field_names_to_score_conditions!, missing_names)
      expect(missing_names).to eq({})
    end
  end

  describe '#field_for_dropdown_condition' do
    subject(:t) { described_class.new }

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
    end

    it 'finds multi-select fields by column_name' do
      fld = instance_double(Itil::ChangeField, column_name: 'cf_ms', name: 'other')
      allow(workspace).to receive(:change_fields_with_planning).and_return([fld])
      cond = { field_type: 'custom_multi_select_dropdown', name: 'cf_ms', evaluate_on: 'change' }
      expect(t.send(:field_for_dropdown_condition, cond)).to eq(fld)
    end

    it 'finds custom_dropdown fields by name' do
      fld = instance_double(Itil::ChangeField, column_name: 'col_x', name: 'priority')
      allow(workspace).to receive(:change_fields_with_planning).and_return([fld])
      cond = { field_type: 'custom_dropdown', name: 'priority', evaluate_on: 'change' }
      expect(t.send(:field_for_dropdown_condition, cond)).to eq(fld)
    end
  end

  describe 'nested dropdown without matching row' do
    subject(:t) { described_class.new }

    let(:custom_form) { instance_double(Itil::ChangeField) }
    let(:nested_field) do
      double(
        'Itil::NestedField',
        custom_form_field: custom_form,
        level: 1,
        name: 'nf',
        column_name: 'gf'
      )
    end

    before do
      t.evaluate_on = 'change'
      t.workspace = workspace
      allow(account).to receive(:id).and_return(1)
      allow(workspace).to receive(:change_fields_with_planning).and_return([nested_field])
      allow(nested_field).to receive(:picklist_values).and_return([])
    end

    it 'returns the raw field value when no row matches (model blank in construct_dependency)' do
      cond = { field_type: 'custom_dropdown', name: 'nf', evaluate_on: 'change' }
      expect(t.transform_field_value(cond, 'missing')).to eq('missing')
    end
  end

  describe '#first_exported_condition_name_in_entry' do
    it 'returns the first condition name when present' do
      t = described_class.new
      entry = {
        condition_groups: [
          { conditions: [{ name: 'status', value: '1', evaluate_on: 'change' }] }
        ]
      }
      expect(t.send(:first_exported_condition_name_in_entry, entry)).to eq('status')
    end

    it 'returns nil when entry is not a Hash' do
      t = described_class.new
      expect(t.send(:first_exported_condition_name_in_entry, 'not_a_hash')).to be_nil
    end

    it 'returns nil when condition_groups is empty' do
      t = described_class.new
      expect(t.send(:first_exported_condition_name_in_entry, { condition_groups: [] })).to be_nil
    end

    it 'returns nil when conditions exist but none have a present name' do
      t = described_class.new
      entry = {
        condition_groups: [
          { conditions: [{ value: '1', evaluate_on: 'change' }, { name: '', value: '2', evaluate_on: 'change' }] }
        ]
      }
      expect(t.send(:first_exported_condition_name_in_entry, entry)).to be_nil
    end
  end
end
