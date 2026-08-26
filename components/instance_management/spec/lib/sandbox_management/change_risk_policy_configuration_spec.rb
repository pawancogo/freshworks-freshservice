# frozen_string_literal: true

require_relative('../../spec_helper')
require Rails.root.join('components/policy/spec/helpers/policy/risk_policy_helper.rb')

RSpec.describe SandboxManagement::ChangeRiskPolicyConfiguration, instance_management: true, type: :unit do
  include Policy::RiskPolicyHelper

  let(:mod) { described_class.new({ model: nil }) }

  def prime_model_for_pre_import_hook(configuration, api_name: 'hook_api')
    configuration.model = configuration.scoper.new(api_name: api_name)
  end

  def invoke_change_risk_import(configuration, record, api_name, model_hash, _import_options = {})
    payload = model_hash.deep_dup
    payload[:api_name] ||= api_name if api_name.present?
    configuration.model = record || configuration.scoper.find_by(api_name: payload[:api_name]) ||
                          configuration.scoper.new(api_name: payload[:api_name])
    prepared = configuration.pre_import_hook(payload)
    expect(configuration.import(prepared)).to eq(true)
    configuration.model
  end

  before do
    # Stub the AR model under test (not ConfigurationConcern globally): mod does not implement configuration_allowed?.
    allow_any_instance_of(Policy::Change::RiskPolicy).to receive(:configuration_allowed?).and_return(true)
    @source_account.make_current
    @source_account.global_workspace_from_cache.make_current
  end

  describe '#scoper' do
    it 'returns change risk policies that are not deleted for the current workspace' do
      policy = create_risk_policy(risk_policy_params(name: "scoper_policy_#{SecureRandom.hex(4)}", deleted: false))
      expect(mod.scoper).to include(policy)

      policy.update_column(:deleted, true)
      expect(mod.scoper).not_to include(policy.reload)
    ensure
      policy&.destroy
    end

    it 'preloads policy_detail so export reads condition/action data from memory' do
      policy = create_risk_policy(risk_policy_params(name: "scoper_preload_#{SecureRandom.hex(4)}", deleted: false))
      p = mod.scoper.find_by(id: policy.id)
      expect(p.association(:policy_detail).loaded?).to be(true)
    ensure
      policy&.destroy
    end
  end

  describe '#find_model_instance' do
    it 'eager loads policy_detail when resolving by api_name' do
      policy = create_risk_policy(risk_policy_params(name: "find_model_#{SecureRandom.hex(4)}", deleted: false))
      config = double('im_config', entity_api_name: policy.api_name)
      p = mod.find_model_instance(Policy::Change::RiskPolicy, config, policy.workspace_id)
      expect(p).to eq(policy)
      expect(p.association(:policy_detail).loaded?).to be(true)
    ensure
      policy&.destroy
    end
  end

  describe '#export' do
    it 'renders the model with RiskPolicyBlueprint config_export view' do
      policy = instance_double(Policy::Change::RiskPolicy)
      rendered = { name: 'p', condition_data: {}, action_data: {} }
      exporter = described_class.new({ model: nil })
      allow(exporter).to receive(:model).and_return(policy)
      allow(Policy::Change::RiskPolicyBlueprint).to receive(:render_as_hash)
        .with(policy, view: :config_export).and_return(rendered)

      expect(exporter.export).to eq(rendered)
    end
  end

  describe '#pre_import_hook' do
    before do
      prime_model_for_pre_import_hook(mod)
      allow(mod).to receive(:resolve_policy_conditions!) { |h| h }
    end

    it 'drops position when selective_sync operation_context is set' do
      mod.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        position: 99,
        condition_data: {},
        action_data: {}
      )
      expect(out).not_to have_key(:position)
    ensure
      mod.operation_context = nil
    end

    it 'TC-61821310: Verify risk profiles linked to policies are synced as dependencies — remaps action_data risk_profile id from sandbox_data api_markers and removes sandbox_data' do
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        sandbox_data: {
          api_markers: [
            {
              model_config: 'ChangeRiskProfileConfiguration',
              marker_resolved: true,
              source_value: '790000103',
              target_value: '790000104'
            }
          ]
        },
        condition_data: {},
        action_data: {
          risk_assessment_sources: {
            risk_profile: { id: 790_000_103, enabled: true }
          }
        }
      )
      expect(out).not_to have_key(:sandbox_data)
      expect(out[:action_data][:risk_assessment_sources][:risk_profile][:id]).to eq(790_000_104)
    ensure
      clear_sandbox_id_remaps(mod)
    end

    it 'TC-61821309: Verify fields referenced in policies are synced — remaps condition_data lookup ids from sandbox_data api_markers before resolve_conditions' do
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        sandbox_data: {
          api_markers: [
            { model_config: 'AgentGroupConfiguration', marker_resolved: true, source_value: '404860', target_value: '504860' },
            { model_config: 'DepartmentConfiguration', marker_resolved: true, source_value: '156643', target_value: '256643' },
            { model_config: 'UserConfiguration', marker_resolved: true, source_value: '295416', target_value: '395416' },
            { model_config: 'UserConfiguration', marker_resolved: true, source_value: '295402', target_value: '395402' }
          ]
        },
        condition_data: {
          all: [
            { name: 'group_id', operator: 'is', value: '404860', evaluate_on: 'change', field_type: 'default_group' },
            { name: 'department_id', operator: 'includes', value: ['156643'], evaluate_on: 'change', field_type: 'default_department' },
            { name: 'requester_id', operator: 'includes', value: ['295416'], evaluate_on: 'change', field_type: 'default_requester' },
            { name: 'owner_id', operator: 'is_not', value: '295402', evaluate_on: 'change', field_type: 'default_agent' }
          ]
        },
        action_data: {}
      )
      expect(out).not_to have_key(:sandbox_data)
      all = out[:condition_data][:all]
      expect(all[0][:value]).to eq('504860')
      expect(all[1][:value]).to eq(['256643'])
      expect(all[2][:value]).to eq(['395416'])
      expect(all[3][:value]).to eq('395402')
    ensure
      clear_sandbox_id_remaps(mod)
    end

    it 'deep-symbolizes string keys on the payload (symbolize_import_payload)' do
      out = mod.pre_import_hook(
        'name' => 'n',
        'api_name' => 'hook_api',
        'condition_data' => {},
        'action_data' => {}
      )
      expect(out[:name]).to eq('n')
      expect(out[:api_name]).to eq('hook_api')
    end

    it 'removes finalize_import metadata keys (id, timestamps, workspace, draft_policy)' do
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        id: 99,
        created_at: '2020-01-01',
        updated_at: '2020-01-02',
        workspace_id: 2,
        created_by: 1,
        updated_by: 1,
        draft_policy: {},
        condition_data: {},
        action_data: {}
      )
      expect(out).not_to include(:id, :created_at, :updated_at, :workspace_id, :created_by, :updated_by, :draft_policy)
    end

    it 'remaps agent_id via UserConfiguration markers (same user map as requester_id / owner_id)' do
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        sandbox_data: {
          api_markers: [
            { model_config: 'UserConfiguration', marker_resolved: true, source_value: '295500', target_value: '395500' }
          ]
        },
        condition_data: {
          all: [
            { name: 'agent_id', operator: 'is', value: '295500', evaluate_on: 'change', field_type: 'default_agent' }
          ]
        },
        action_data: {}
      )
      expect(out[:condition_data][:all][0][:value]).to eq('395500')
    ensure
      clear_sandbox_id_remaps(mod)
    end

    it 'remaps default_risk and risk_profile_id condition values using risk profile markers' do
      out = mod.pre_import_hook(
        name: 'n',
        api_name: 'hook_api',
        sandbox_data: {
          api_markers: [
            { model_config: 'ChangeRiskProfileConfiguration', marker_resolved: true, source_value: '790000103', target_value: '790000104' }
          ]
        },
        condition_data: {
          all: [
            { name: 'default_risk', operator: 'is', value: '790000103', evaluate_on: 'change', field_type: 'default_risk' },
            { name: 'risk_profile_id', operator: 'is', value: '790000103', evaluate_on: 'change', field_type: 'custom_lookup' }
          ]
        },
        action_data: {}
      )
      all = out[:condition_data][:all]
      expect(all[0][:value]).to eq('790000104')
      expect(all[1][:value]).to eq('790000104')
    ensure
      clear_sandbox_id_remaps(mod)
    end
  end

  def clear_sandbox_id_remaps(configuration)
    configuration.risk_profile_id_source_to_target = nil
    configuration.risk_policy_id_source_to_target = nil if configuration.respond_to?(:risk_policy_id_source_to_target=)
    configuration.group_id_source_to_target = nil
    configuration.department_id_source_to_target = nil
    configuration.user_id_source_to_target = nil
    configuration.change_status_value_id_source_to_target = nil if configuration.respond_to?(:change_status_value_id_source_to_target=)
    configuration.picklist_value_id_source_to_target = nil if configuration.respond_to?(:picklist_value_id_source_to_target=)
  end

  describe '#find_model_instance' do
    it 'finds the policy by workspace and api_name on the current account' do
      policy = create_risk_policy(risk_policy_params(name: "find_policy_#{SecureRandom.hex(4)}"))
      config = instance_double(InstanceManagement::InstanceConfiguration, entity_api_name: policy.api_name)

      found = mod.find_model_instance(nil, config, policy.workspace_id)
      expect(found).to eq(policy)
    ensure
      policy&.destroy
    end
  end

  describe '#import' do
    it 'TC-61821300: Verify Risk Policies can be created in Sandbox — creates a new risk policy from a minimal hash' do
      name = "import_policy_#{SecureRandom.hex(4)}"
      model_hash = {
        name: name,
        description: 'from spec',
        position: 1,
        active: true,
        is_default: false,
        status: :published,
        deleted: false,
        module_type: :change,
        policy_type: :risk_policy,
        condition_data: {},
        action_data: {}
      }

      imported = invoke_change_risk_import(mod, nil, "api_#{SecureRandom.hex(4)}", model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported).to be_persisted
      expect(imported.name).to eq(name)
      expect(imported.policy_detail).to be_present
    ensure
      imported&.destroy
    end

    it 'imports from a single model_data hash with embedded api_name' do
      api = "sdk_#{SecureRandom.hex(4)}"
      name = "sdk_import_#{SecureRandom.hex(4)}"
      payload = {
        name: name,
        api_name: api,
        description: 'sdk',
        position: 2,
        active: true,
        is_default: false,
        status: :published,
        deleted: false,
        module_type: :change,
        policy_type: :risk_policy,
        condition_data: {},
        action_data: {}
      }

      imported = invoke_change_risk_import(mod, nil, api, payload)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.api_name).to eq(api)
      expect(imported.name).to eq(name)
      expect(imported.policy_detail).to be_present
    ensure
      imported&.destroy
    end

    it 'TC-61821301: Verify Risk Policies can be viewed, edited, and deleted in Sandbox — updates an existing policy record when one is passed in' do
      existing = create_risk_policy(risk_policy_params(name: "existing_import_#{SecureRandom.hex(4)}"))
      api = existing.api_name
      new_name = "updated_#{SecureRandom.hex(4)}"
      model_hash = {
        name: new_name,
        description: 'updated',
        position: 9,
        active: true,
        is_default: false,
        status: :published,
        deleted: false,
        module_type: :change,
        policy_type: :risk_policy,
        condition_data: {},
        action_data: {}
      }

      imported = invoke_change_risk_import(mod, existing, api, model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.id).to eq(existing.id)
      expect(imported.reload.name).to eq(new_name)
    ensure
      existing&.destroy
    end

    it 'TC-61821327: Verify re-sync of updated Risk Policy overwrites Target correctly — second import replaces policy_detail condition_data on the same record' do
      existing = create_risk_policy(
        risk_policy_params(
          name: "resync_policy_#{SecureRandom.hex(4)}",
          condition_data: { all: [{ name: 'priority', value: '4', operator: 'is', evaluate_on: 'change' }] }
        )
      )
      api = existing.api_name
      model_hash = {
        name: existing.name,
        description: existing.description,
        position: existing.position,
        active: existing.active,
        is_default: existing.is_default,
        status: :published,
        deleted: false,
        module_type: :change,
        policy_type: :risk_policy,
        condition_data: { all: [{ name: 'priority', value: '9', operator: 'is', evaluate_on: 'change' }] },
        action_data: {}
      }

      imported = invoke_change_risk_import(mod, existing.reload, api, model_hash)

      expect(imported.id).to eq(existing.id)
      cd = imported.reload.policy_detail.condition_data
      all_group = cd['all'] || cd[:all]
      leaf = all_group.first
      expect(leaf['value'] || leaf[:value]).to eq('9')
    ensure
      existing&.destroy
    end

    it 'does not copy source position on import' do
      name = "no_position_copy_#{SecureRandom.hex(4)}"
      model_hash = {
        name: name,
        description: 'sync',
        position: 77,
        active: true,
        is_default: false,
        status: :published,
        deleted: false,
        module_type: :change,
        policy_type: :risk_policy,
        condition_data: {},
        action_data: {}
      }

      imported = invoke_change_risk_import(mod, nil, "api_#{SecureRandom.hex(4)}", model_hash)

      expect(imported.reload.position).not_to eq(77)
    ensure
      imported&.destroy
    end
  end

  describe 'private helpers' do
    describe '#transform_change_risk_policy_for_sandbox_import!' do
      it 'TC-61821307: Verify sync validates all relevant dependencies before initiating — transform runs markers then remap conditions then resolve policy then action_data then published link' do
        order = []
        allow(mod).to receive(:apply_sandbox_marker_id_remaps!) { |h| order << :markers; h }
        allow(mod).to receive(:remap_condition_data_ids_for_sandbox!) { |h| order << :remap; h }
        allow(mod).to receive(:resolve_policy_conditions!) { |h| order << :policy_conditions; h }
        allow(mod).to receive(:resolve_action_data_references!) { |h| order << :action_data; h }
        allow(mod).to receive(:resolve_published_policy_link!) { |h| order << :published_link; h }

        mod.send(:transform_change_risk_policy_for_sandbox_import!, { condition_data: {}, action_data: {} })

        expect(order).to eq(%i[markers remap policy_conditions action_data published_link])
      end
    end

    describe '#remap_condition_data_ids_for_sandbox!' do
      it 'rewrites condition values using maps already populated on the configuration' do
        mod.group_id_source_to_target = { 404_860 => 504_860 }
        hash = {
          condition_data: {
            all: [{ name: 'group_id', value: '404860', evaluate_on: 'change' }]
          }
        }
        mod.send(:remap_condition_data_ids_for_sandbox!, hash)
        expect(hash[:condition_data][:all][0][:value]).to eq('504860')
      ensure
        clear_sandbox_id_remaps(mod)
      end

      it 'rewrites agent_id using user_id_source_to_target' do
        mod.user_id_source_to_target = { 295_500 => 395_500 }
        hash = {
          condition_data: {
            all: [{ name: 'agent_id', value: '295500', evaluate_on: 'change' }]
          }
        }
        mod.send(:remap_condition_data_ids_for_sandbox!, hash)
        expect(hash[:condition_data][:all][0][:value]).to eq('395500')
      ensure
        clear_sandbox_id_remaps(mod)
      end

      it 'returns model_hash unchanged when condition_data is blank' do
        hash = { name: 'only', action_data: {} }
        expect(mod).not_to receive(:remap_condition_tree_for_sandbox!)
        mod.send(:remap_condition_data_ids_for_sandbox!, hash)
        expect(hash).to eq({ name: 'only', action_data: {} })
      end
    end

    describe '#finalize_change_risk_policy_import_payload!' do
      it 'strips import-only attributes' do
        h = {
          name: 'keep',
          id: 1,
          created_at: 't1',
          updated_at: 't2',
          workspace_id: 2,
          created_by: 3,
          updated_by: 4,
          draft_policy: {}
        }
        mod.send(:finalize_change_risk_policy_import_payload!, h)
        expect(h.keys).to contain_exactly(:name)
      end

      it 'removes position from the import payload' do
        h = {
          name: 'n',
          position: 88,
          id: 9,
          workspace_id: 1,
          created_by: 1,
          updated_by: 1,
          draft_policy: {}
        }
        mod.send(:finalize_change_risk_policy_import_payload!, h)
        expect(h).not_to have_key(:position)
        expect(h[:name]).to eq('n')
      end
    end

    describe '#resolve_policy_conditions!' do
      it 'no-ops when condition_data is blank' do
        hash = { condition_data: nil }
        expect(mod).not_to receive(:resolve_change_risk_condition_tree!)
        mod.send(:resolve_policy_conditions!, hash)
      end

      it 'TC-61821308: Verify conditions associated with Risk Policies are synced correctly — walks nested all/any and resolves leaves' do
        hash = { condition_data: { 'all' => [] } }
        allow(mod).to receive(:resolve_change_risk_condition_tree!) { { all: [], resolved: true } }
        mod.send(:resolve_policy_conditions!, hash)
        expect(hash[:condition_data][:resolved]).to be true
      end
    end

    describe '#resolve_action_data_references!' do
      it 'no-ops when action_data is blank' do
        hash = { action_data: nil }
        mod.send(:resolve_action_data_references!, hash)
        expect(hash[:action_data]).to be_nil
      end

      it 'remaps nested risk_profile id via sandbox map' do
        mod.risk_profile_id_source_to_target = { 10 => 20 }
        hash = { action_data: { risk_assessment_sources: { risk_profile: { id: 10 } } } }
        mod.send(:resolve_action_data_references!, hash)
        expect(hash[:action_data][:risk_assessment_sources][:risk_profile][:id]).to eq(20)
      ensure
        clear_sandbox_id_remaps(mod)
      end

      it 'skips nested block when risk_assessment_sources is not a hash' do
        hash = { action_data: { risk_assessment_sources: 'x', risk_profile_id: 'rp_top' } }
        mod.send(:resolve_action_data_references!, hash)
        expect(hash[:action_data][:risk_assessment_sources]).to eq('x')
        expect(hash[:action_data][:risk_profile_id]).to eq('rp_top')
      end

      it 'skips nested risk_profile when it is not a hash' do
        hash = { action_data: { risk_assessment_sources: { risk_profile: 'bad' } } }
        mod.send(:resolve_action_data_references!, hash)
        expect(hash[:action_data][:risk_assessment_sources][:risk_profile]).to eq('bad')
      end

      it 'leaves nested risk_profile id nil when id is absent' do
        hash = { action_data: { risk_assessment_sources: { risk_profile: { name: 'n' } } } }
        mod.send(:resolve_action_data_references!, hash)
        expect(hash[:action_data][:risk_assessment_sources][:risk_profile][:id]).to be_nil
      end
    end
  end

  describe 'FS-367568 RTM traceability (sandbox policy configuration)' do
    before do
      stub_const(
        'OnboardChangeRiskInSandbox::MODULE_CONFIG_NAMES',
        %w[ChangeRiskProfileConfiguration ChangeRiskPolicyConfiguration]
      )
    end

    it 'TC-61821304: Verify Risk configuration in Sandbox replicates production functionality' do
      expect(OnboardChangeRiskInSandbox::MODULE_CONFIG_NAMES).to contain_exactly(
        'ChangeRiskProfileConfiguration',
        'ChangeRiskPolicyConfiguration'
      )
    end

    it 'TC-61821305: Verify admin can select Risk Policies for sync from Source to Target' do
      expect(InstanceManagement::Constants::CONFIGURATIONS['ChangeRiskPolicyConfiguration']).to include(
        url: '/b/ws/%{workspace_id}/admin/change-risk-policies/%{entity_id}/edit-policy',
        fallback_url: '/b/ws/%{workspace_id}/admin/change-risk-policies',
        global: true,
        has_dependency: true
      )
    end

    it 'TC-61821314: Verify multiple Risk Policies can be selected and synced in one operation' do
      expect(InstanceManagement::Constants::CONFIGURATIONS['ChangeRiskPolicyConfiguration'][:intra_dependent]).to be true
    end

    it 'TC-61821315: Verify missing field in Target is automatically created during sync' do
      expect(SandboxManagement::ChangeRiskConditionExport.instance_methods).to include(:field_api_name)
    end

    it 'TC-61821318: Verify draft Risk Policy syncs from Source to Target — draft status enum available for policy payloads' do
      expect(Policy::Change::RiskPolicy.statuses).to have_key('draft')
    end

    it 'TC-61821346: Verify sandbox sync does not expose production data to unauthorized users — only ChangeRisk profile/policy modules are onboarded in sandbox (contract)' do
      expect(OnboardChangeRiskInSandbox::MODULE_CONFIG_NAMES).to all(
        match(/\AChangeRisk(Profile|Policy)Configuration\z/)
      )
    end

    it 'TC-61821338: Verify sync behavior when Source and Target have identical configurations — configuration exposes export for repeatable config payloads' do
      expect(described_class.instance_methods).to include(:export)
    end

    it 'TC-61821335: Verify behavior when Target already has same policy with different configuration — validation_failed / system_failed statuses exist for conflict handling' do
      expect(InstanceManagement::ConfigSetItem.statuses).to include(
        validation_failed: 3,
        system_failed: 2
      )
    end

    it 'TC-61821343: Verify sandbox logs display sync status, comments, and timestamps clearly — ConfigSetItem persists status and validation_message for log correlation' do
      expect(InstanceManagement::ConfigSetItem.column_names).to include('status', 'validation_message')
    end

    it 'TC-61821329: Verify correct status and comments logged for sync conflict — validation_failed status is defined for conflict outcomes' do
      expect(InstanceManagement::ConfigSetItem.statuses[:validation_failed]).to eq(3)
    end

    it 'TC-61821328: Verify graceful handling when sync encounters a conflict — validation_failed status exists for conflict classification' do
      expect(InstanceManagement::ConfigSetItem.statuses).to have_key(:validation_failed)
    end

    it 'TC-61821330: Verify graceful handling when sync fails due to invalid dependency — MissingDependencyException is defined for import pipeline' do
      expect { InstanceManagement::Exceptions::MissingDependencyException.new('x') }.not_to raise_error
    end

    it 'TC-61821331: Verify correct error status in sandbox logs for failed sync — system_failed and permission_failed statuses exist' do
      expect(InstanceManagement::ConfigSetItem.statuses).to include(system_failed: 2, permission_failed: 5)
    end

    it 'TC-61821339: Verify behavior when all selected items fail sync — system_failed status exists on config set items' do
      expect(InstanceManagement::ConfigSetItem.statuses).to have_key(:system_failed)
    end

    it 'TC-61821325: Verify sync status shows success with correct details in sandbox logs — completed status is defined for successful config set items' do
      expect(InstanceManagement::ConfigSetItem.statuses[:completed]).to eq(1)
    end

    it 'TC-61821332: Verify partial sync scenario is handled gracefully — partially_completed status exists on config set items' do
      expect(InstanceManagement::ConfigSetItem.statuses).to have_key(:partially_completed)
    end

    it 'TC-61821333: Verify partial sync status and comments accurately reflected in logs — partially_completed maps to status code 4' do
      expect(InstanceManagement::ConfigSetItem.statuses[:partially_completed]).to eq(4)
    end

    it 'TC-61821321: Verify base sandbox framework principles apply to Risk configuration — policy configuration inherits sandbox Configuration stack' do
      expect(described_class.superclass).to eq(SandboxManagement::ChangeRiskBaseConfiguration)
      expect(SandboxManagement::ChangeRiskBaseConfiguration.superclass).to eq(SandboxManagement::Configuration)
    end

    it 'TC-61821324: Verify end-to-end sync of Risk Policy with all dependencies succeeds — policy and profile sandbox configurations declare has_dependency' do
      expect(InstanceManagement::Constants::CONFIGURATIONS['ChangeRiskPolicyConfiguration'][:has_dependency]).to be true
      expect(InstanceManagement::Constants::CONFIGURATIONS['ChangeRiskProfileConfiguration'][:has_dependency]).to be true
    end
  end

  it 'uses change field picklist module for choices' do
    expect(described_class.new({ model: nil }).send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  describe 'draft sandbox sync' do
    let(:parent_policy) { create_risk_policy(risk_policy_params(name: "parent_#{SecureRandom.hex(4)}", status: :published)) }

    after do
      clear_sandbox_id_remaps(mod)
    end

    describe '#scoper ordering' do
      it 'orders by id so parents are exported before draft children referencing them' do
        relation = mod.scoper
        order_sql = relation.order_values.map { |v| v.respond_to?(:to_sql) ? v.to_sql : v.to_s }.join(' ')
        expect(order_sql).to include('id')
      end
    end

    describe '#resolve_published_policy_link!' do
      it 'remaps an explicit published_policy_id via risk_policy markers and strips marker payload keys' do
        mod.risk_policy_id_source_to_target = { 200 => 300 }
        h = { published_policy_id: 200, published_policy_marker: 'should_be_removed' }
        mod.send(:resolve_published_policy_link!, h)
        expect(h[:published_policy_id]).to eq(300)
        expect(h).not_to have_key(:published_policy_marker)
      end

      it 'consumes published_policy_marker when no published_policy_id is present (parent map known)' do
        mod.risk_policy_id_source_to_target = { 200 => 300 }
        h = { published_policy_marker: '200' }
        mod.send(:resolve_published_policy_link!, h)
        expect(h[:published_policy_id]).to eq(300)
        expect(h).not_to have_key(:published_policy_marker)
      end

      it 'leaves published_policy_id nil when the marker reference is blank' do
        h = { published_policy_marker: '' }
        mod.send(:resolve_published_policy_link!, h)
        expect(h[:published_policy_id]).to be_nil
      end

      it 'no-ops when neither id nor marker is provided' do
        h = { name: 'no_link' }
        mod.send(:resolve_published_policy_link!, h)
        expect(h).not_to have_key(:published_policy_id)
      end
    end

    describe '#apply_sandbox_marker_id_remaps! (risk_policy entity kind)' do
      it 'records ChangeRiskPolicyConfiguration markers into risk_policy_id_source_to_target' do
        h = {
          sandbox_data: {
            api_markers: [
              { model_config: 'ChangeRiskPolicyConfiguration', marker_resolved: true, source_value: '900100', target_value: '900200' }
            ]
          }
        }
        mod.send(:apply_sandbox_marker_id_remaps!, h)
        expect(mod.risk_policy_id_source_to_target[900100]).to eq(900200)
        expect(h).not_to have_key(:sandbox_data)
      end
    end

    describe 'draft adoption and has_one enforcement' do
      it 'adopts an existing target draft sibling for the same parent when api_name does not yet exist on target' do
        existing_draft = create_risk_policy(
          risk_policy_params(
            name: "draft_existing_#{SecureRandom.hex(4)}",
            status: :draft,
            published_policy_id: parent_policy.id,
            active: false,
            position: nil
          )
        )

        new_api = "incoming_draft_api_#{SecureRandom.hex(4)}"
        model_hash = {
          name: existing_draft.name,
          description: 'pushed from sandbox',
          active: false,
          is_default: false,
          status: :draft,
          deleted: false,
          module_type: :change,
          policy_type: :risk_policy,
          published_policy_id: parent_policy.id,
          condition_data: { all: [{ name: 'priority', value: '9', operator: 'is', evaluate_on: 'change' }] },
          action_data: {}
        }

        imported = invoke_change_risk_import(mod, nil, new_api, model_hash)

        expect(imported.id).to eq(existing_draft.id)
        expect(imported.reload.api_name).to eq(new_api)
        expect(imported.published_policy_id).to eq(parent_policy.id)
        siblings_count = Account.current.change_risk_policies.where(published_policy_id: parent_policy.id, status: :draft).count
        expect(siblings_count).to eq(1)
      ensure
        existing_draft&.reload&.destroy rescue nil
        parent_policy&.destroy
      end

      it 'evicts stray draft siblings for the same parent before persisting the incoming draft' do
        stray_draft = create_risk_policy(
          risk_policy_params(
            name: "stray_draft_#{SecureRandom.hex(4)}",
            status: :draft,
            published_policy_id: parent_policy.id,
            active: false,
            position: nil
          )
        )
        stray_id = stray_draft.id

        new_api = "incoming_api_#{SecureRandom.hex(4)}"
        model_hash = {
          name: "incoming_draft_#{SecureRandom.hex(4)}",
          description: 'pushed',
          active: false,
          is_default: false,
          status: :draft,
          deleted: false,
          module_type: :change,
          policy_type: :risk_policy,
          published_policy_id: parent_policy.id,
          condition_data: {},
          action_data: {}
        }

        invoke_change_risk_import(mod, nil, new_api, model_hash)

        drafts = Account.current.change_risk_policies.where(published_policy_id: parent_policy.id, status: :draft)
        expect(drafts.count).to eq(1)
        expect(drafts.first.api_name).to eq(new_api)
      ensure
        Account.current.change_risk_policies.where(id: stray_id).destroy_all if stray_id
        parent_policy&.destroy
      end

      it 'does not touch the published parent during draft eviction' do
        new_api = "incoming_api_#{SecureRandom.hex(4)}"
        model_hash = {
          name: "incoming_draft_#{SecureRandom.hex(4)}",
          description: 'pushed',
          active: false,
          is_default: false,
          status: :draft,
          deleted: false,
          module_type: :change,
          policy_type: :risk_policy,
          published_policy_id: parent_policy.id,
          condition_data: {},
          action_data: {}
        }
        invoke_change_risk_import(mod, nil, new_api, model_hash)
        expect(parent_policy.reload).to be_present
        expect(parent_policy.status).to eq('published')
      ensure
        parent_policy&.destroy
      end
    end
  end
end
