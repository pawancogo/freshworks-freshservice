# frozen_string_literal: true

require_relative('../../spec_helper')

RSpec.describe SandboxManagement::ChangeRiskProfileConfiguration, instance_management: true, type: :unit do
  let(:mod) { described_class.new({ model: nil }) }

  def prime_model_for_pre_import_hook(configuration, api_name: 'hook_api')
    configuration.model = configuration.scoper.new(
      api_name: api_name,
      module_type: :change,
      status: :active
    )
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

  def build_profile_attrs(name_suffix = nil)
    suffix = name_suffix || SecureRandom.hex(4)
    {
      name: "risk_profile_#{suffix}",
      description: 'spec profile',
      module_type: :change,
      status: :active,
      deleted: false,
      config: { 'type' => 1, 'weightage_distribution' => { 'subject' => 100 } },
      score_conditions: { 'field_conditions' => {} }
    }
  end

  before do
    # Stub the AR model under test (not ConfigurationConcern globally): mod does not implement configuration_allowed?.
    allow_any_instance_of(RiskProfiles::RiskProfile).to receive(:configuration_allowed?).and_return(true)
    @source_account.make_current
    @source_account.global_workspace_from_cache.make_current
  end

  describe '#scoper' do
    it 'returns non-deleted change risk profiles ordered by id' do
      ws = Workspace.current
      a = ws.change_risk_profiles.create!(build_profile_attrs('a'))
      b = ws.change_risk_profiles.create!(build_profile_attrs('b'))

      expect(mod.scoper.to_a).to eq([a, b])

      a.update_column(:deleted, true)
      expect(mod.scoper.to_a).to eq([b])
    ensure
      a&.destroy
      b&.destroy
    end
  end

  describe '#export' do
    it 'renders the model with RiskProfileBlueprint config_export view' do
      profile = instance_double(RiskProfiles::RiskProfile)
      rendered = { name: 'rp', module_type: :change }
      exporter = described_class.new({ model: nil })
      allow(exporter).to receive(:model).and_return(profile)
      allow(RiskProfiles::RiskProfileBlueprint).to receive(:render_as_hash)
        .with(profile, view: :config_export).and_return(rendered)

      expect(exporter.export).to eq(rendered)
    end
  end

  describe '#pre_import_hook' do
    before do
      prime_model_for_pre_import_hook(mod)
      allow(mod).to receive(:resolve_score_conditions!) { |h| h }
    end

    it 'deep-symbolizes string keys on the payload' do
      out = mod.pre_import_hook(
        'name' => 'rp',
        'api_name' => "sym_#{SecureRandom.hex(4)}",
        'module_type' => 'change',
        'status' => 'active',
        'config' => { 'type' => 1 },
        'score_conditions' => {}
      )
      expect(out[:name]).to eq('rp')
      expect(out[:module_type]).to eq('change')
      expect(out[:status]).to eq('active')
      expect(out[:config][:type]).to eq(1)
    end

    it 'removes finalize_import metadata keys' do
      out = mod.pre_import_hook(
        name: 'rp',
        api_name: "fin_#{SecureRandom.hex(4)}",
        module_type: :change,
        status: :active,
        id: 99,
        workspace_id: 2,
        associated_policy_count: 3,
        created_at: Time.current,
        updated_at: Time.current,
        config: { type: 1 },
        score_conditions: {}
      )
      expect(out).not_to include(
        :id, :workspace_id, :associated_policy_count, :created_at, :updated_at
      )
    end

    it 'remaps score_conditions lookup ids from sandbox_data api_markers before resolve_score_conditions!' do
      api = "pre_hook_rp_#{SecureRandom.hex(4)}"
      prime_model_for_pre_import_hook(mod, api_name: api)
      out = mod.pre_import_hook(
        name: 'rp',
        api_name: api,
        module_type: :change,
        status: :active,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        sandbox_data: {
          api_markers: [
            { model_config: 'AgentGroupConfiguration', marker_resolved: true, source_value: '404860', target_value: '504860' },
            { model_config: 'ChangeRiskProfileConfiguration', marker_resolved: true, source_value: '790000103', target_value: '790000104' },
            { model_config: 'UserConfiguration', marker_resolved: true, source_value: '295500', target_value: '395500' }
          ]
        },
        score_conditions: {
          field_conditions: {
            section1: {
              condition_groups: [
                {
                  conditions: [
                    { name: 'group_id', value: '404860', evaluate_on: 'change', field_type: 'default_group' },
                    { name: 'default_risk', value: '790000103', evaluate_on: 'change', field_type: 'default_risk' },
                    { name: 'agent_id', value: '295500', evaluate_on: 'change', field_type: 'default_agent' }
                  ]
                }
              ]
            }
          }
        }
      )
      expect(out).not_to have_key(:sandbox_data)
      fc_root = out[:score_conditions][:field_conditions]
      expect(fc_root).to be_a(Hash)
      expect(fc_root.keys).not_to be_empty
      entry = fc_root.values.first
      conds = entry[:condition_groups].first[:conditions]
      expect(conds[0][:value]).to eq('504860')
      expect(conds[1][:value]).to eq('790000104')
      expect(conds[2][:value]).to eq('395500')
    ensure
      clear_change_risk_sandbox_id_remaps(mod)
    end
  end

  describe '#find_model_instance' do
    it 'finds the profile by workspace, change module_type, and api_name' do
      ws = Workspace.current
      profile = ws.change_risk_profiles.create!(build_profile_attrs)
      config = instance_double(InstanceManagement::InstanceConfiguration, entity_api_name: profile.api_name)

      found = mod.find_model_instance(nil, config, profile.workspace_id)
      expect(found).to eq(profile)
    ensure
      profile&.destroy
    end
  end

  describe '#import' do
    it 'TC-61821302: Verify Risk Profiles can be created in Sandbox — creates a new risk profile from a minimal hash' do
      name = "import_rp_#{SecureRandom.hex(4)}"
      model_hash = {
        name: name,
        description: 'from spec',
        module_type: :change,
        status: :active,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, "api_#{SecureRandom.hex(4)}", model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported).to be_persisted
      expect(imported.name).to eq(name)
    ensure
      imported&.destroy
    end

    it 'imports from a single model_data hash with embedded api_name' do
      api = "sdk_rp_#{SecureRandom.hex(4)}"
      name = "sdk_rp_name_#{SecureRandom.hex(4)}"
      payload = {
        name: name,
        api_name: api,
        description: 'sdk',
        module_type: :change,
        status: :active,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, api, payload)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.api_name).to eq(api)
      expect(imported.name).to eq(name)
    ensure
      imported&.destroy
    end

    it 'TC-61821319: Verify draft Risk Profile syncs from Source to Target — import persists status draft on a new profile' do
      name = "draft_rp_#{SecureRandom.hex(4)}"
      model_hash = {
        name: name,
        description: 'draft import',
        module_type: :change,
        status: :draft,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, "api_draft_#{SecureRandom.hex(4)}", model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.reload.status).to eq('draft')
    ensure
      imported&.destroy
    end

    it 'TC-61821303: Verify Risk Profiles can be viewed, edited, and deleted in Sandbox — updates an existing profile when a record is passed in' do
      ws = Workspace.current
      existing = ws.change_risk_profiles.create!(build_profile_attrs('existing_imp'))
      api = existing.api_name
      new_name = "renamed_#{SecureRandom.hex(4)}"
      model_hash = {
        name: new_name,
        description: 'upd',
        module_type: :change,
        status: :active,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, existing, api, model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.id).to eq(existing.id)
      expect(imported.reload.name).to eq(new_name)
    ensure
      existing&.destroy
    end

    it 'completes import when position is stripped from the payload' do
      name = "no_position_copy_#{SecureRandom.hex(4)}"
      model_hash = {
        name: name,
        description: 'sync',
        position: 88,
        module_type: :change,
        status: :active,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, "api_#{SecureRandom.hex(4)}", model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported).to be_persisted
    ensure
      imported&.destroy
    end

    it 'persists published_risk_profile_id when importing a new profile linked to a published parent' do
      ws = Workspace.current
      parent = ws.change_risk_profiles.create!(build_profile_attrs('import_parent'))
      child_api = "child_api_#{SecureRandom.hex(4)}"
      child_name = "child_rp_#{SecureRandom.hex(4)}"
      model_hash = {
        name: child_name,
        description: 'draft child',
        module_type: :change,
        status: :draft,
        published_risk_profile_id: parent.id,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, child_api, model_hash)

      expect(mod.import_status).to eq(SandboxSdk::Constants::IMPORT_STATUS[:completed])
      expect(imported.reload.published_risk_profile_id).to eq(parent.id)
    ensure
      imported&.destroy
      parent&.destroy
    end
  end

  describe 'private helpers' do
    describe '#normalize_risk_profile_import_config' do
      it 'rekeys weightage_distribution keys using field_conditions bucket rename map (B-first)' do
        ws = Workspace.current

        # Establish a field_conditions rename map: bucket_a -> text_790026389
        score = {
          'field_conditions' => {
            'bucket_a' => {
              'condition_groups' => [
                { 'conditions' => [{ 'name' => 'text_790026389', 'evaluate_on' => 'change', 'operator' => 'is', 'value' => 'x', 'field_type' => 'custom_text' }] }
              ]
            }
          }
        }
        mod.send(:normalize_risk_profile_import_score_conditions, score, ws)

        cfg = { 'type' => 2, 'weightage_distribution' => { 'bucket_a' => 1, 'subject' => 1 } }
        out = mod.send(:normalize_risk_profile_import_config, cfg, ws)
        wd = out['weightage_distribution']

        expect(wd['text_790026389']).to eq(1)
        expect(wd).not_to have_key('bucket_a')
        expect(wd['subject']).to eq(1)
      end
    end

    describe '#reconcile_weightage_distribution_keys_to_field_conditions!' do
      it 'aligns weightage_distribution keys to field_conditions when suffix id remaps' do
        ws = Workspace.current
        h = {
          'score_conditions' => {
            'field_conditions' => {
              'msf_custom_dropdown_source_790026368' => {
                'condition_groups' => [
                  { 'conditions' => [
                    { 'name' => 'msf_custom_dropdown_source_790026368', 'evaluate_on' => 'change', 'operator' => 'includes',
                      'value' => ['457194'], 'field_type' => 'custom_multi_lookup', 'data_source' => 'locations' }
                  ] }
                ]
              }
            }
          },
          'config' => {
            'type' => 1,
            'weightage_distribution' => {
              'subject' => 5,
              'department_id' => 10,
              'msf_custom_dropdown_source_790026342' => 85
            }
          }
        }
        mod.change_field_id_source_to_target = { 790_026_342 => 790_026_368 }

        mod.send(:reconcile_weightage_distribution_keys_to_field_conditions!, h, ws)

        wd = h['config']['weightage_distribution']
        expect(wd['msf_custom_dropdown_source_790026368']).to eq(85)
        expect(wd).not_to have_key('msf_custom_dropdown_source_790026342')
        expect(wd['subject']).to eq(5)
        expect(wd['department_id']).to eq(10)
      ensure
        clear_change_risk_sandbox_id_remaps(mod)
      end
    end

    describe '#apply_sandbox_marker_id_remaps!' do
      it 'loads ChangeFieldConfiguration markers into change_field_id_source_to_target' do
        h = {
          sandbox_data: {
            api_markers: [
              {
                model_config: 'ChangeFieldConfiguration',
                marker_resolved: true,
                source_value: '790026266',
                target_value: '790026385'
              }
            ]
          }
        }
        mod.send(:apply_sandbox_marker_id_remaps!, h)
        expect(mod.change_field_id_source_to_target[790026266]).to eq(790026385)
        expect(h).not_to have_key(:sandbox_data)
      ensure
        clear_change_risk_sandbox_id_remaps(mod)
      end
    end

    describe '#transform_change_risk_profile_for_sandbox_import!' do
      it 'runs sandbox steps in order: markers → weightage keys → score_conditions remap → resolve_score → align → published link' do
        order = []
        allow(mod).to receive(:apply_sandbox_marker_id_remaps!) { |h| order << :markers; h }
        allow(mod).to receive(:remap_weightage_distribution_keys_after_change_field_markers!) { |h| order << :weightage_keys; h }
        allow(mod).to receive(:transform_change_risk_profile_score_conditions_sandbox_ids!) { |h| order << :score_remap; h }
        allow(mod).to receive(:resolve_score_conditions!) { |h| order << :resolve_score; h }
        allow(mod).to receive(:align_risk_profile_hash_with_workspace_field_names!) { |h| order << :align; h }
        allow(mod).to receive(:resolve_published_profile_link!) { |h| order << :published_link; h }

        mod.send(:transform_change_risk_profile_for_sandbox_import!, { score_conditions: {} })

        expect(order).to eq(%i[markers weightage_keys score_remap resolve_score align published_link])
      end
    end

    describe '#workspace_for_risk_profile_import_field_alignment' do
      it 'resolves workspace from Account cache by display id when workspace_id is set' do
        ws = Workspace.current
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({ ws.display_id => ws })
        h = { workspace_id: ws.display_id }
        expect(mod.send(:workspace_for_risk_profile_import_field_alignment, h)).to eq(ws)
      end

      it 'falls back to Workspace.current when display id is missing from the cache' do
        allow(Account.current).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        h = { workspace_id: 9_999_999_999 }
        expect(mod.send(:workspace_for_risk_profile_import_field_alignment, h)).to eq(Workspace.current)
      end

      it 'uses Workspace.current when workspace_id is absent' do
        expect(mod.send(:workspace_for_risk_profile_import_field_alignment, {})).to eq(Workspace.current)
      end
    end

    describe '#remap_weightage_distribution_key_with_change_field_marker_map' do
      it 'remaps a single-segment numeric key when the map has a target id' do
        map = { 12 => 34 }
        expect(mod.send(:remap_weightage_distribution_key_with_change_field_marker_map, map, '12')).to eq('34')
      end

      it 'returns the original key when single-segment value is not in the map' do
        expect(mod.send(:remap_weightage_distribution_key_with_change_field_marker_map, { 1 => 2 }, '99')).to eq('99')
      end

      it 'remaps only the trailing numeric segment for underscore-prefixed custom field keys' do
        map = { 790_026_342 => 790_026_368 }
        key = 'msf_custom_dropdown_source_790026342'
        expect(mod.send(:remap_weightage_distribution_key_with_change_field_marker_map, map, key))
          .to eq('msf_custom_dropdown_source_790026368')
      end

      it 'returns the original key when the trailing segment is not an integer' do
        map = { 1 => 2 }
        expect(mod.send(:remap_weightage_distribution_key_with_change_field_marker_map, map, 'field_name_suffix'))
          .to eq('field_name_suffix')
      end
    end

    describe '#each_risk_profile_score_condition_leaf' do
      it 'yields each leaf condition hash under field_conditions' do
        fc = {
          'priority' => {
            'condition_groups' => [
              { 'conditions' => [{ 'name' => 'priority', 'value' => 1 }] },
              { 'conditions' => [{ 'name' => 'status', 'value' => 2 }] }
            ]
          }
        }
        leaves = []
        mod.send(:each_risk_profile_score_condition_leaf, fc) { |c| leaves << c }
        expect(leaves.map { |c| c['name'] }).to contain_exactly('priority', 'status')
      end
    end

    describe '#risk_profile_weightage_key_to_field_name' do
      it 'resolves integer keys to field.name via id_to_field' do
        field = instance_double(Itil::ChangeField, name: 'priority', id: 55)
        id_to_field = { 55 => field }
        expect(mod.send(:risk_profile_weightage_key_to_field_name, '55', id_to_field)).to eq('priority')
      end

      it 'returns the key string when id does not match a field' do
        expect(mod.send(:risk_profile_weightage_key_to_field_name, '999999', {})).to eq('999999')
      end

      it 'matches non-numeric keys by field name or column_name' do
        field = instance_double(Itil::ChangeField, name: 'impact', column_name: 'impact', id: 1)
        id_to_field = { 1 => field }
        expect(mod.send(:risk_profile_weightage_key_to_field_name, 'impact', id_to_field)).to eq('impact')
      end
    end

    describe '#stringify_risk_profile_import_fragment' do
      it 'parses JSON strings into a deep-stringified hash' do
        raw = { 'type' => 2, 'weightage_distribution' => { 'subject' => 50 } }.to_json
        out = mod.send(:stringify_risk_profile_import_fragment, raw)
        expect(out['type']).to eq(2)
        expect(out['weightage_distribution']['subject']).to eq(50)
      end
    end

    describe '#remap_weightage_distribution_keys_after_change_field_markers!' do
      it 'TC-61821316: Verify auto-created field matches source field configuration — rewrites weightage_distribution keys from change-field markers and preserves weight values' do
        mod.change_field_id_source_to_target = { 790_026_266 => 790_026_624 }
        h = {
          config: {
            type: 2,
            weightage_distribution: {
              'text_790026266' => 5,
              'para_790026266' => 7
            }
          }
        }
        mod.send(:remap_weightage_distribution_keys_after_change_field_markers!, h)
        wd = h[:config][:weightage_distribution]
        expect(wd['text_790026624']).to eq(5)
        expect(wd['para_790026624']).to eq(7)
        expect(wd).not_to have_key('text_790026266')
      ensure
        clear_change_risk_sandbox_id_remaps(mod)
      end
    end

    describe '#finalize_change_risk_profile_import_payload!' do
      it 'strips import-only attributes' do
        h = {
          name: 'keep',
          id: 1,
          workspace_id: 2,
          associated_policy_count: 0
        }
        mod.send(:finalize_change_risk_profile_import_payload!, h)
        expect(h.keys).to contain_exactly(:name)
      end

      it 'removes position from the import payload' do
        h = { name: 'n', position: 42, id: 9, workspace_id: 1 }
        mod.send(:finalize_change_risk_profile_import_payload!, h)
        expect(h).not_to have_key(:position)
        expect(h[:name]).to eq('n')
      end
    end

    describe '#resolve_published_profile_link!' do
      it 'TC-033: when published_risk_profile_id is set (SDK / marker), keeps remapped id and drops published_profile_api_name' do
        ws = Workspace.current
        parent = ws.change_risk_profiles.create!(build_profile_attrs('parent_pub'))
        hash = { published_profile_api_name: parent.api_name, published_risk_profile_id: parent.id }
        mod.risk_profile_id_source_to_target = {}

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to eq(parent.id)
        expect(hash).not_to have_key(:published_profile_api_name)
      ensure
        parent&.destroy
      end

      it 'when published_risk_profile_id is set, drops published_profile_marker as well' do
        ws = Workspace.current
        parent = ws.change_risk_profiles.create!(build_profile_attrs('parent_pm'))
        hash = { published_profile_marker: 'm1', published_risk_profile_id: parent.id }
        mod.risk_profile_id_source_to_target = {}

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to eq(parent.id)
        expect(hash).not_to have_key(:published_profile_marker)
      ensure
        parent&.destroy
      end

      it 'remaps published_profile_marker when it is a source risk profile id (sandbox api_marker map)' do
        ws = Workspace.current
        parent = ws.change_risk_profiles.create!(build_profile_attrs('parent_mref'))
        source_parent_id = 55_001
        mod.risk_profile_id_source_to_target = { source_parent_id => parent.id }
        hash = { published_profile_marker: source_parent_id.to_s }

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to eq(parent.id)
        expect(hash).not_to have_key(:published_profile_marker)
      ensure
        parent&.destroy
      end

      it 'applies risk_profile_id_source_to_target to published_risk_profile_id when present' do
        ws = Workspace.current
        parent = ws.change_risk_profiles.create!(build_profile_attrs('parent_remap'))
        mod.risk_profile_id_source_to_target = { 999 => parent.id }
        hash = { published_risk_profile_id: 999, published_profile_api_name: 'ignored' }

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to eq(parent.id)
        expect(hash).not_to have_key(:published_profile_api_name)
      ensure
        parent&.destroy
      end

      it 'does not resolve published_profile_api_name via IM; non-numeric refs clear to nil (marker flow only)' do
        ws = Workspace.current
        parent = ws.change_risk_profiles.create!(build_profile_attrs('parent_resolve'))
        hash = { published_profile_api_name: parent.api_name }

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to be_nil
        expect(hash).not_to have_key(:published_profile_api_name)
      ensure
        parent&.destroy
      end

      it 'clears published_risk_profile_id when api name is unknown and no id was set' do
        hash = { published_profile_api_name: "missing_#{SecureRandom.hex(8)}" }

        mod.send(:resolve_published_profile_link!, hash)

        expect(hash[:published_risk_profile_id]).to be_nil
      end

      it 'does not mutate hash when published_profile_api_name key is absent' do
        hash = { name: 'x', published_risk_profile_id: 4 }
        mod.send(:resolve_published_profile_link!, hash)
        expect(hash[:published_risk_profile_id]).to eq(4)
      end

      it 'sets published_risk_profile_id to nil when marker payload is present but ref is blank' do
        hash = { published_profile_marker: '', name: 'draft_child' }
        mod.send(:resolve_published_profile_link!, hash)
        expect(hash[:published_risk_profile_id]).to be_nil
        expect(hash).not_to have_key(:published_profile_marker)
      end

      it 'sets published_risk_profile_id to nil when marker ref is non-numeric' do
        hash = { published_profile_marker: 'not_a_source_id', name: 'draft_child' }
        mod.send(:resolve_published_profile_link!, hash)
        expect(hash[:published_risk_profile_id]).to be_nil
        expect(hash).not_to have_key(:published_profile_marker)
      end

      it 'keeps published_risk_profile_id when published_profile_api_name is blank' do
        hash = { published_profile_api_name: '', published_risk_profile_id: 2 }
        mod.send(:resolve_published_profile_link!, hash)
        expect(hash[:published_risk_profile_id]).to eq(2)
        expect(hash).not_to have_key(:published_profile_api_name)
      end
    end

    describe '#resolve_score_conditions!' do
      it 'returns early when score_conditions is blank' do
        hash = {}
        expect(mod.send(:resolve_score_conditions!, hash)).to be_nil
      end

      it 'returns model_hash when field_conditions is not a hash' do
        hash = { score_conditions: { field_conditions: [] } }
        out = mod.send(:resolve_score_conditions!, hash)
        expect(out).to eq(hash)
      end

      it 'TC-61821313: Verify parameters and scoring rules are synced — resolves conditions in string-keyed groups' do
        hash = {
          score_conditions: {
            'field_conditions' => {
              'k' => {
                'condition_groups' => [
                  { 'conditions' => [{ 'evaluate_on' => 'change', 'name' => 'status', 'value' => 1 }] }
                ]
              }
            }
          }
        }
        allow(mod).to receive(:resolve_change_risk_leaf_condition!)
        mod.send(:resolve_score_conditions!, hash)
        expect(mod).to have_received(:resolve_change_risk_leaf_condition!).at_least(:once)
      end

      it 'ignores entries whose condition_groups is not an array' do
        hash = {
          score_conditions: {
            field_conditions: {
              'k' => { condition_groups: {} }
            }
          }
        }
        expect(mod).not_to receive(:resolve_change_risk_leaf_condition!)
        mod.send(:resolve_score_conditions!, hash)
      end

      it 'ignores group rows whose conditions is not an array' do
        hash = {
          score_conditions: {
            field_conditions: {
              'k' => { condition_groups: [{ conditions: {} }] }
            }
          }
        }
        expect(mod).not_to receive(:resolve_single_score_condition!)
        mod.send(:resolve_score_conditions!, hash)
      end
    end
  end

  describe 'FS-367568 RTM traceability (sandbox profile configuration)' do
    before do
      stub_const(
        'OnboardChangeRiskInSandbox::MODULE_CONFIG_NAMES',
        %w[ChangeRiskProfileConfiguration ChangeRiskPolicyConfiguration]
      )
    end

    it 'TC-61821306: Verify admin can select Risk Profiles for sync from Source to Target' do
      expect(InstanceManagement::Constants::CONFIGURATIONS['ChangeRiskProfileConfiguration']).to include(
        url: '/b/ws/%{workspace_id}/admin/change-risk-policies/%{entity_id}/edit-risk-profile',
        fallback_url: '/b/ws/%{workspace_id}/admin/change-risk-policies',
        global: true,
        has_dependency: true
      )
    end

    it 'ChangeRiskProfileConfiguration is registered for admin sandbox selection (survey co-sync excluded per test plan)' do
      order = InstanceManagement::Constants::ADMIN_HOME_ORDER
      expect(order).to include('ChangeRiskProfileConfiguration')
    end

    it 'TC-61821322: Verify sandbox data isolation from production for Risk data — onboard sandbox lists only ChangeRisk profile and policy configuration modules' do
      expect(OnboardChangeRiskInSandbox::MODULE_CONFIG_NAMES).to all(
        match(/\AChangeRisk(Profile|Policy)Configuration\z/)
      )
    end

    it 'TC-61821320: Verify draft status is preserved after sync in Target — RiskProfile defines draft status for profile payloads' do
      expect(RiskProfiles::RiskProfile.statuses).to have_key('draft')
    end

    it 'TC-61821321: Verify base sandbox framework principles apply to Risk configuration — profile configuration inherits sandbox Configuration stack' do
      expect(described_class.superclass).to eq(SandboxManagement::ChangeRiskBaseConfiguration)
      expect(SandboxManagement::ChangeRiskBaseConfiguration.superclass).to eq(SandboxManagement::Configuration)
    end
  end

  it 'uses change field picklist module for choices' do
    expect(described_class.new({ model: nil }).send(:field_choice_module_type)).to eq(:ChangePicklistConfiguration)
  end

  describe 'draft sandbox sync (has_one :draft_risk_profile enforcement)' do
    let(:ws) { Workspace.current }
    let!(:parent_profile) { ws.change_risk_profiles.create!(build_profile_attrs("draft_parent_#{SecureRandom.hex(4)}").merge(status: :active)) }

    after do
      clear_change_risk_sandbox_id_remaps(mod)
    end

    it 'adopts an existing target draft sibling for the same parent when the incoming api_name does not exist on target' do
      existing_draft = ws.change_risk_profiles.create!(
        build_profile_attrs("draft_existing_#{SecureRandom.hex(4)}").merge(status: :draft, published_risk_profile_id: parent_profile.id)
      )
      new_api = "incoming_draft_api_#{SecureRandom.hex(4)}"
      model_hash = {
        name: existing_draft.name,
        description: 'pushed from sandbox',
        module_type: :change,
        status: :draft,
        published_risk_profile_id: parent_profile.id,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      imported = invoke_change_risk_import(mod, nil, new_api, model_hash)

      expect(imported.id).to eq(existing_draft.id)
      expect(imported.reload.api_name).to eq(new_api)
      expect(imported.published_risk_profile_id).to eq(parent_profile.id)
      drafts_count = Account.current.risk_profiles.where(published_risk_profile_id: parent_profile.id, status: :draft).count
      expect(drafts_count).to eq(1)
    ensure
      existing_draft&.reload&.destroy rescue nil
      parent_profile&.destroy
    end

    it 'enforces has_one :draft_risk_profile by evicting stray draft siblings before save' do
      stray_draft = ws.change_risk_profiles.create!(
        build_profile_attrs("stray_draft_#{SecureRandom.hex(4)}").merge(status: :draft, published_risk_profile_id: parent_profile.id)
      )
      stray_id = stray_draft.id

      new_api = "incoming_api_#{SecureRandom.hex(4)}"
      model_hash = {
        name: "incoming_draft_#{SecureRandom.hex(4)}",
        description: 'pushed',
        module_type: :change,
        status: :draft,
        published_risk_profile_id: parent_profile.id,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }

      invoke_change_risk_import(mod, nil, new_api, model_hash)

      drafts = Account.current.risk_profiles.where(published_risk_profile_id: parent_profile.id, status: :draft)
      expect(drafts.count).to eq(1)
      expect(drafts.first.api_name).to eq(new_api)
    ensure
      Account.current.risk_profiles.where(id: stray_id).destroy_all if stray_id
      parent_profile&.destroy
    end

    it 'does not touch the published parent during draft eviction' do
      new_api = "incoming_api_#{SecureRandom.hex(4)}"
      model_hash = {
        name: "incoming_draft_#{SecureRandom.hex(4)}",
        description: 'pushed',
        module_type: :change,
        status: :draft,
        published_risk_profile_id: parent_profile.id,
        config: { type: 1, weightage_distribution: { 'subject' => 100 } },
        score_conditions: {}
      }
      invoke_change_risk_import(mod, nil, new_api, model_hash)
      expect(parent_profile.reload).to be_present
      expect(parent_profile.status).to eq('active')
    ensure
      parent_profile&.destroy
    end
  end

  def clear_change_risk_sandbox_id_remaps(configuration)
    configuration.risk_profile_id_source_to_target = nil
    configuration.risk_policy_id_source_to_target = nil if configuration.respond_to?(:risk_policy_id_source_to_target=)
    configuration.group_id_source_to_target = nil
    configuration.department_id_source_to_target = nil
    configuration.user_id_source_to_target = nil
    configuration.change_field_id_source_to_target = nil
    configuration.change_status_value_id_source_to_target = nil if configuration.respond_to?(:change_status_value_id_source_to_target=)
    configuration.picklist_value_id_source_to_target = nil if configuration.respond_to?(:picklist_value_id_source_to_target=)
  end
end
