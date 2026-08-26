# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLog::Transformers::Portal, type: :unit do
  let(:klass) { described_class }
  let(:account) { Account.first.tap(&:make_current) }
  let(:base_actor) { { id: 1, name: 'Test Agent', type: 1 } }

  def portal_entry(action:, name: 'Portal A', changes: {}, properties: {})
    {
      action: action,
      actor: base_actor,
      account_id: account.id.to_s,
      content: {
        type: 'portal',
        properties: { id: 99, name: name }.merge(properties),
        changes: changes
      }
    }
  end

  before { account }

  describe '#transform_description' do
    it 'returns creation lines including name, url, workspace mapping, and IP ranges on create' do
      entry = portal_entry(
        action: 'create',
        changes: {
          name: [nil, 'New Portal'],
          portal_url: [nil, 'portal.example.com'],
          workspace_display_ids: [nil, [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]],
          whitelisted_ip_ranges: [nil, [{ start_ip: '10.0.0.1', end_ip: '10.0.0.2' }]]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('New Portal')
      expect(lines).to include('https://portal.example.com')
      expect(lines).to include(I18n.t('audit_log.portal.workspace_mapping.all_workspaces'))
      expect(lines).to include('10.0.0.1-10.0.0.2')
    end

    it 'omits optional create fragments when values are blank' do
      entry = portal_entry(
        action: 'create',
        changes: {
          name: [nil, ''],
          portal_url: [nil, '   '],
          workspace_display_ids: [nil, []],
          whitelisted_ip_ranges: [nil, nil]
        }
      )
      lines = klass.new(entry).transform_description
      expect(lines.flatten.join).to include('Portal A')
      expect(lines.flatten.join).not_to include('https://')
    end

    it 'formats non-global workspace mapping using DB names when available' do
      ws = account.workspaces.active_workspaces.where.not(display_id: Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID).first
      skip 'no secondary workspace in fixture' if ws.blank?

      entry = portal_entry(
        action: 'create',
        changes: { workspace_display_ids: [nil, [ws.display_id]] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(ws.name)
    end

    it 'falls back to display ids when workspace name resolution raises' do
      entry = portal_entry(
        action: 'create',
        changes: { workspace_display_ids: [nil, [9_999_001, 9_999_002]] }
      )
      allow(Workspace).to receive(:unscoped).and_raise(StandardError.new('db'))
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('9999001')
    end

    it 'covers destroy action' do
      entry = portal_entry(action: 'destroy', changes: {})
      lines = klass.new(entry).transform_description
      expect(lines.flatten.join).to include('Deleted')
    end
  end

  describe 'update: core portal fields' do
    it 'humanizes ssl_enabled via base update path and portal attribute_translation' do
      entry = portal_entry(
        action: 'update',
        changes: { ssl_enabled: [false, true] }
      )
      lines = klass.new(entry).transform_description
      expect(lines.any? { |x| Array(x).join.include?('SSL') }).to be true
    end

    it 'processes language change with known and fallback codes' do
      allow(Language).to receive(:by_code).and_call_original
      entry = portal_entry(
        action: 'update',
        changes: { language: %w[xx-unknown en] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('Language')
    end

    it 'processes description truncation and blank segments' do
      long = 'a' * 150
      entry = portal_entry(
        action: 'update',
        changes: { description: ['', long] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('a' * 101)
    end

    it 'adds logo-only and favicon-only large-field lines' do
      logo_only = portal_entry(action: 'update', changes: { logo: true })
      expect(klass.new(logo_only).transform_description.flatten.join).to include(I18n.t('audit_log.portal.labels.logo'))

      fav_only = portal_entry(action: 'update', changes: { fav_icon: true })
      expect(klass.new(fav_only).transform_description.flatten.join).to include(I18n.t('audit_log.portal.labels.favicon'))

      both = portal_entry(action: 'update', changes: { logo: true, fav_icon: true })
      out = klass.new(both).transform_description.flatten.join
      expect(out).to include(I18n.t('audit_log.portal.labels.logo'))
      expect(out).to include(I18n.t('audit_log.portal.labels.favicon'))
    end

    it 'processes workspace mapping transition with empty prior list' do
      entry = portal_entry(
        action: 'update',
        changes: { workspace_display_ids: [nil, [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID]] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.workspace_mapping.all_workspaces'))
    end

    it 'falls back to workspace id list when get_workspace_names returns empty' do
      entry = portal_entry(
        action: 'create',
        changes: { workspace_display_ids: [nil, [2, 3]] }
      )
      t = klass.new(entry)
      allow(t).to receive(:get_workspace_names).with([2, 3]).and_return([])
      lines = t.transform_description.flatten.join(' ')
      expect(lines).to include('2').and include('3')
    end

    it 'resolves language code via CASE_INSENSITIVE_MAP when exact by_code misses' do
      sample = Language::LANGUAGES.find { |l| l.code != l.code.downcase && Language.by_code(l.code.downcase).nil? }
      skip 'no mixed-case locale in Language::LANGUAGES' if sample.blank?

      entry = portal_entry(
        action: 'update',
        changes: { language: ['xx-unknown', sample.code.downcase] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(sample.name)
    end

    it 'skips base humanization for skipped portal attributes' do
      transformer = klass.new(portal_entry(action: 'update', changes: {}))
      expect(transformer.send(:should_process?, 'preferences', [1, 2])).to be false
      expect(transformer.send(:should_process?, 'ssl_enabled', [false, true])).to be true
    end

    it 'uses portal I18n for attribute_translation when key exists' do
      transformer = klass.new(portal_entry(action: 'update', changes: {}))
      expect(transformer.send(:attribute_translation, 'language')).to eq(I18n.t('audit_log.portal.attributes.language'))
    end

    it 'returns indifferent content_changes including string keys' do
      entry = portal_entry(
        action: 'update',
        changes: {}
      )
      entry[:content][:changes] = { 'language' => %w[en fr] }
      ch = klass.new(entry).send(:content_changes)
      expect(ch[:language]).to eq(%w[en fr])
    end
  end

  describe 'update: PortalPreferences' do
    it 'returns early when preference keys are unchanged' do
      entry = portal_entry(
        action: 'update',
        changes: { preferences: [{ tab_color: '#2362D9' }, { tab_color: '#2362D9' }] }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include('Tropical Mint')
    end

    it 'collapses dual theme keys into one theme_modified line when both change' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [
            { 'tab_color' => '#2362D9', 'modern_tab_color' => nil },
            { 'tab_color' => nil, 'modern_tab_color' => '#11B981' }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to(satisfy { |s| s.include?('Tropical Mint') || s.include?('Modified theme') })
    end

    it 'does not emit theme_modified when resolved theme names match' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [
            { 'tab_color' => '#2362D9', 'modern_tab_color' => nil },
            { 'tab_color' => nil, 'modern_tab_color' => '#2362D9' }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include('Modified theme from')
    end

    it 'humanizes audit display preference keys with boolean and blank formatting' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [
            { 'logo_link' => '', 'contact_info' => true },
            { 'logo_link' => 'https://x.test', 'contact_info' => false }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('https://x.test')
      expect(lines).to include(I18n.t('audit_log.portal.boolean.affirmative'))
      expect(lines).to include(I18n.t('audit_log.portal.boolean.negative'))
    end

    it 'skips preference update when formatted previous and new values are equal' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [{ 'logo_link' => '' }, { 'logo_link' => '   ' }]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include(I18n.t('audit_log.portal.preference_fields.logo_link'))
    end

    it 'humanizes a single tab_color change through the per-key preference loop' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [{ 'tab_color' => '#2362D9' }, { 'tab_color' => '#11B981' }]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.preference_fields.tab_color'))
    end

    it 'ignores preference keys outside AUDIT_DISPLAY_PREFERENCE_KEYS' do
      entry = portal_entry(
        action: 'update',
        changes: {
          preferences: [{ 'classic_ui_enabled' => false }, { 'classic_ui_enabled' => true }]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include('Classic Ui Enabled')
    end

    it 'get_theme_name_from_hex covers blank, palette match, and raw fallback' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:get_theme_name_from_hex, nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:get_theme_name_from_hex, ' #2362D9 ')).to eq('Default')
      expect(t.send(:get_theme_name_from_hex, '#ABCDEF')).to eq('#ABCDEF')
    end

    it 'format_preference_value covers nil, true, false, blank string, and other' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_preference_value, nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:format_preference_value, true)).to eq(I18n.t('audit_log.portal.boolean.affirmative'))
      expect(t.send(:format_preference_value, false)).to eq(I18n.t('audit_log.portal.boolean.negative'))
      expect(t.send(:format_preference_value, '  ')).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:format_preference_value, 42)).to eq('42')
    end
  end

  describe 'update: PortalLoginConditions' do
    let(:leaf_lang) { { 'name' => 'language', 'operator' => 'includes', 'value' => %w[en fr] } }
    let(:leaf_email) { { 'name' => 'email', 'operator' => 'is', 'value' => 'a@b.com' } }

    it 'emits login type change when condition trees are both empty' do
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'all', login_configs: {} },
            { login_type: 'specific', login_configs: {} }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.login_type.specific_users'))
    end

    it 'emits login type change and added condition' do
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'all', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [leaf_email] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.login_type.all_users'))
      expect(lines).to include(I18n.t('audit_log.portal.login_type.specific_users'))
      expect(lines).to include('a@b.com')
    end

    it 'handles nested all/any trees and leaf detection' do
      nested_old = { 'all' => [{ 'any' => [leaf_lang] }] }
      nested_new = { 'all' => [{ 'any' => [leaf_lang, leaf_email] }] }
      entry = portal_entry(
        action: 'update',
        changes: { login_config: [{ login_type: 'specific', login_configs: nested_old }, { login_type: 'specific', login_configs: nested_new }] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('Added portal access')
    end

    it 'formats is_empty and is_not_empty without value segment' do
      empty_op = { 'name' => 'email', 'operator' => 'is_empty', 'value' => nil }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: { 'all' => [leaf_email] } },
            { login_type: 'specific', login_configs: { 'all' => [empty_op] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.login_operators.is_empty'))
    end

    it 'covers value fingerprint for array, nil, and scalar' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      j = AuditLog::Transformers::PortalLoginConditions::PORTAL_LOGIN_CONDITION_ARRAY_FP_JOINER
      expect(t.send(:portal_login_condition_value_fingerprint, %w[b a])).to eq(%w[a b].join(j))
      expect(t.send(:portal_login_condition_value_fingerprint, nil)).to eq('')
      expect(t.send(:portal_login_condition_value_fingerprint, 12)).to eq('12')
    end

    it 'detects modification vs add/remove partitions' do
      old_c = { 'name' => 'email', 'operator' => 'is', 'value' => 'old@x.com' }
      new_c = { 'name' => 'email', 'operator' => 'is', 'value' => 'new@x.com' }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: { 'all' => [old_c, leaf_lang] } },
            { login_type: 'specific', login_configs: { 'all' => [new_c, leaf_lang] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('Modified portal access')
    end

    it 'returns early when leaf multiset unchanged' do
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: { 'all' => [leaf_email] } },
            { login_type: 'specific', login_configs: { 'all' => [leaf_email] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description
      expect(lines.flatten.join).not_to include('Added portal access condition')
    end

    it 'formats is_not_empty operator without value tail' do
      ne = { 'name' => 'email', 'operator' => 'is_not_empty', 'value' => nil }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [ne] } }
          ]
        }
      )
      expect(klass.new(entry).transform_description.flatten.join).to include(I18n.t('audit_log.portal.login_operators.is_not_empty'))
    end

    it 'formats vip not_selected and helpdesk_agent requester' do
      vip = { 'name' => 'vip_user', 'operator' => 'not_selected', 'value' => nil }
      agent = { 'name' => 'helpdesk_agent', 'operator' => 'is', 'value' => 'false' }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [vip, agent] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.login_condition_values.not_selected'))
      expect(lines).to include(I18n.t('audit_log.portal.login_condition_values.helpdesk_agent_requester'))
    end

    it 'formats vip_user and helpdesk_agent branches' do
      vip = { 'name' => 'vip_user', 'operator' => 'selected', 'value' => nil }
      agent = { 'name' => 'helpdesk_agent', 'operator' => 'is', 'value' => 'true' }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [vip, agent] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.login_condition_values.selected'))
      expect(lines).to include(I18n.t('audit_log.portal.login_condition_values.helpdesk_agent_agent'))
    end

    it 'formats language condition values via get_language_name' do
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [{ 'name' => 'language', 'operator' => 'includes', 'value' => ['en'] }] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).not_to be_blank
    end

    it 'resolve lookup uses location_id via account.cmdb_locations' do
      row = instance_double(Cmdb::Location, id: 99, name: 'Lab Site')
      rel = instance_double(ActiveRecord::Relation)
      loc_chain = double('cmdb_locations_chain')
      allow(loc_chain).to receive(:where).with(id: [99]).and_return(rel)
      allow(rel).to receive(:index_by).and_return({ 99 => row })
      allow(account).to receive(:cmdb_locations).and_return(loc_chain)

      line = { 'name' => 'location_id', 'operator' => 'is', 'value' => [99] }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [line] } }
          ]
        }
      )
      expect(klass.new(entry).transform_description.flatten.join).to include('Lab Site')
    end

    it 'resolve lookup uses reporting_manager_id via all_users' do
      mgr = instance_double(User, id: 7, name: 'Boss')
      rel = instance_double(ActiveRecord::Relation)
      users_chain = double('all_users_chain')
      allow(users_chain).to receive(:where).with(id: [7]).and_return(rel)
      allow(rel).to receive(:index_by).and_return({ 7 => mgr })
      allow(account).to receive(:all_users).and_return(users_chain)

      line = { 'name' => 'reporting_manager_id', 'operator' => 'is', 'value' => [7] }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [line] } }
          ]
        }
      )
      expect(klass.new(entry).transform_description.flatten.join).to include('Boss')
    end

    it 'flatten_portal_login_conditions returns [] for nil' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:flatten_portal_login_conditions, nil)).to eq([])
      expect(t.send(:flatten_portal_login_conditions, {})).to eq([])
    end

    it 'collect_portal_login_condition_nodes returns [] for nil node' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:collect_portal_login_condition_nodes, nil)).to eq([])
    end

    it 'same_portal_login_field_and_operator? compares name and operator' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      a = { name: 'email', operator: 'is', value: 'x' }
      b = { name: 'email', operator: 'is', value: 'y' }
      c = { name: 'email', operator: 'is_not', value: 'x' }
      expect(t.send(:same_portal_login_field_and_operator?, a, b)).to be true
      expect(t.send(:same_portal_login_field_and_operator?, a, c)).to be false
    end

    it 'resolve_portal_login_condition_lookup_display covers departments and rescue path' do
      dept = account.departments.first
      skip 'no department' if dept.blank?

      dept_line = { 'name' => 'department_ids', 'operator' => 'includes', 'value' => [dept.id] }
      entry = portal_entry(
        action: 'update',
        changes: {
          login_config: [
            { login_type: 'specific', login_configs: {} },
            { login_type: 'specific', login_configs: { 'all' => [dept_line] } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(dept.name)

      allow(account).to receive(:departments).and_raise(StandardError.new('x'))
      lines_rescue = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines_rescue).to include(dept.id.to_s)
    end

    it 'get_login_type_name covers blank, all, specific, and else humanize' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:get_login_type_name, nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:get_login_type_name, 'all')).to eq(I18n.t('audit_log.portal.login_type.all_users'))
      expect(t.send(:get_login_type_name, 'specific')).to eq(I18n.t('audit_log.portal.login_type.specific_users'))
      expect(t.send(:get_login_type_name, 'custom_type')).to eq('Custom type')
    end

    it 'portal_login_operator_phrase uses I18n default for unknown operator' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:portal_login_operator_phrase, 'unknown_op')).to eq('unknown op')
    end

    it 'format_portal_login_language_values returns none for empty codes' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_portal_login_language_values, [])).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'format_portal_login_array_value handles empty list' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_portal_login_array_value, [])).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'get_language_name returns none for blank code' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:get_language_name, nil)).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:get_language_name, '   ')).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'normalize_portal_login_config_snapshot handles nil raw' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:normalize_portal_login_config_snapshot, nil)).to eq({ login_type: nil, login_configs: {} })
    end

    it 'resolve_portal_login_condition_lookup_display returns nil for blank value and hits case else' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:resolve_portal_login_condition_lookup_display, 'department_ids', [])).to be_nil
      expect(t.send(:resolve_portal_login_condition_lookup_display, 'unknown_lookup', [1])).to eq('1')
    end

    it 'covers vip/helpdesk case fallthroughs, nil scalar value, array email, language scalar, and non-empty array join' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_portal_vip_user_condition_display, 'unknown_op')).to be_nil
      expect(t.send(:format_portal_helpdesk_agent_condition_display, 'maybe')).to be_nil
      expect(t.send(:format_portal_login_condition_value, nil, 'email', 'is')).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:format_portal_login_condition_value, %w[foo bar], 'email', 'includes')).to eq('foo, bar')
      expect(t.send(:format_portal_login_array_value, %w[a b])).to eq('a, b')
      en = Language.by_code('en')
      skip 'no en locale' if en.blank?

      expect(t.send(:format_portal_login_language_values, 'en')).to eq(en.name)
    end

    it 'falls through when lookup resolve is blank so array branch still runs' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_portal_login_condition_value, [], 'department_ids', 'includes')).to eq(
        AuditLog::Transformers::TransformerConstants::NONE
      )
    end
  end

  describe 'update: PortalIpRestriction' do
    it 'skips enabled change when values equal or missing' do
      no_op = portal_entry(action: 'update', changes: { whitelisted_ip_enabled: [true, true] })
      expect(klass.new(no_op).transform_description.flatten.join).not_to include(I18n.t('audit_log.jolt_common.description.ip_restriction_enabled'))

      off_same = portal_entry(action: 'update', changes: {})
      expect(klass.new(off_same).transform_description.flatten.join).not_to include('IP range restriction')
    end

    it 'skips applies_to line when normalized labels match' do
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_applies_to_agents: [true, true] })
      expect(klass.new(entry).transform_description.flatten.join).not_to include('IP restriction applies to')
    end

    it 'emits enabled and disabled for IP restriction flag' do
      on = portal_entry(action: 'update', changes: { whitelisted_ip_enabled: [false, true] })
      expect(klass.new(on).transform_description.flatten.join).to include(I18n.t('audit_log.jolt_common.description.ip_restriction_enabled'))

      off = portal_entry(action: 'update', changes: { whitelisted_ip_enabled: [true, false] })
      expect(klass.new(off).transform_description.flatten.join).to include(I18n.t('audit_log.jolt_common.description.ip_restriction_disabled'))
    end

    it 'emits applies_to change only when label differs' do
      entry = portal_entry(
        action: 'update',
        changes: { whitelisted_ip_applies_to_agents: [false, true] }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('IP restriction applies to')
    end

    it 'skips range processing when normalized ranges match' do
      r = [{ start_ip: '1.1.1.1', end_ip: '1.1.1.2' }]
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_ranges: [r, r] })
      lines = klass.new(entry).transform_description
      expect(lines.flatten.join).not_to include('Added IP range')
    end

    it 'adds ip restriction enabled from range delta when IP flag change is absent' do
      added = [{ start_ip: '8.8.8.1', end_ip: '8.8.8.2' }]
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_ranges: [[], added] })
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).to include(I18n.t('audit_log.jolt_common.description.ip_restriction_enabled'))
    end

    it 'when enabling from empty ranges, duplicates enabled line unless flag turned on together' do
      added = [{ start_ip: '9.9.9.1', end_ip: '9.9.9.2' }]
      entry = portal_entry(
        action: 'update',
        changes: {
          whitelisted_ip_ranges: [[], added],
          whitelisted_ip_enabled: [false, true]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      enabled_count = lines.scan(I18n.t('audit_log.jolt_common.description.ip_restriction_enabled')).size
      expect(enabled_count).to eq(1)
    end

    it 'when clearing all ranges emits disabled message' do
      r = [{ start_ip: '2.2.2.2', end_ip: '2.2.2.3' }]
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_ranges: [r, []] })
      expect(klass.new(entry).transform_description.flatten.join).to include(I18n.t('audit_log.jolt_common.description.ip_restriction_disabled'))
    end

    it 'uses single modify line when one added and one removed' do
      old_r = [{ start_ip: '1.1.1.1', end_ip: '1.1.1.1' }]
      new_r = [{ start_ip: '2.2.2.2', end_ip: '2.2.2.2' }]
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_ranges: [old_r, new_r] })
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include('1.1.1.1').and include('2.2.2.2')
    end

    it 'emits separate add/remove lines for multi delta' do
      old_r = [{ start_ip: '1.1.1.1', end_ip: '1.1.1.1' }, { start_ip: '2.2.2.2', end_ip: '2.2.2.2' }]
      new_r = [{ start_ip: '3.3.3.3', end_ip: '3.3.3.3' }, { start_ip: '4.4.4.4', end_ip: '4.4.4.4' }]
      entry = portal_entry(action: 'update', changes: { whitelisted_ip_ranges: [old_r, new_r] })
      out = klass.new(entry).transform_description.flatten.join(' ')
      expect(out).to include('3.3.3.3')
      expect(out).to include('1.1.1.1')
    end

    it 'format_single_ip_range and fingerprints omit incomplete hashes' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_single_ip_range, '10-20')).to eq('10 - 20')
      expect(t.send(:format_single_ip_range, 'solo')).to eq('solo')
      expect(t.send(:ip_range_fingerprints, [{ start_ip: '', end_ip: '1.1.1.1' }])).to eq([])
      expect(t.send(:format_ip_ranges_for_display, [])).to eq(AuditLog::Transformers::TransformerConstants::NONE)
      expect(t.send(:format_ip_ranges_for_display, [{ start_ip: '1.1.1.1', end_ip: '1.1.1.1' }])).to eq('1.1.1.1-1.1.1.1')
    end
  end

  describe 'update: PortalConfigs' do
    it 'formats boolean config and logged-in vs everyone for special keys' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'anonymous_tickets' => false, 'signup_link' => true, 'open_solutions' => false },
            { 'anonymous_tickets' => true, 'signup_link' => false, 'open_solutions' => true }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.audience.everyone'))
      expect(lines).to include(I18n.t('audit_log.portal.audience.logged_in_users'))
      expect(lines).to include(I18n.t('audit_log.portal.boolean.negative'))
    end

    it 'skips config update when formatted previous and new match but raw values differ' do
      same = portal_entry(
        action: 'update',
        changes: { configs: [{ 'signup_link' => :x }, { 'signup_link' => :x }] }
      )
      diff_type = portal_entry(
        action: 'update',
        changes: { configs: [{ 'signup_link' => :x }, { 'signup_link' => 'x' }] }
      )
      expect(klass.new(diff_type).transform_description.flatten).to eq(klass.new(same).transform_description.flatten)
    end

    it 'formats change_request_group_ids with names and rescue fallback' do
      rg = Itil::RequesterGroup.unscoped.find_by(account_id: account.id)
      skip 'no requester group' if rg.blank?

      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [{}, { 'change_request_group_ids' => [rg.id] }]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(rg.name)

      allow(Itil::RequesterGroup).to receive(:unscoped).and_raise(StandardError.new('x'))
      lines2 = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines2).to include(rg.id.to_s)
    end

    it 'process_virtual_agent_change early return when both sides lack enabled' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [{ 'virtual_agent' => {} }, { 'virtual_agent' => {} }]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include('Freddy')
    end

    it 'skips Freddy enabled line when virtual_agent was absent and Hypertrail injects enabled false' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            {
              'signup_link' => true,
              'open_solutions' => true,
              'anonymous_tickets' => true,
              'request_for_change' => true,
              'portal_requester_search' => false,
              'auto_suggest_solutions' => true,
              'change_request_group_ids' => [2891]
            },
            {
              'signup_link' => true,
              'open_solutions' => true,
              'anonymous_tickets' => true,
              'request_for_change' => true,
              'portal_requester_search' => false,
              'auto_suggest_solutions' => true,
              'change_request_group_ids' => [2891],
              'virtual_agent' => {
                'enabled' => false,
                'testing_mode' => false,
                'testing_group' => { 'users' => [] }
              }
            }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include('Freddy')
    end

    it 'process_virtual_agent_change returns early when enabled absent on both sides but nested keys differ' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'testing_mode' => false } },
            { 'virtual_agent' => { 'testing_mode' => true } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include(I18n.t('audit_log.portal.state.enabled'))
      expect(lines).not_to include(I18n.t('audit_log.portal.freddy_access.specific_users'))
    end

    it 'emits only virtual_agent enabled line when testing_mode unchanged' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'enabled' => false, 'testing_mode' => false, 'testing_group' => {} } },
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => false, 'testing_group' => {} } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.state.enabled'))
      expect(lines).not_to include(I18n.t('audit_log.portal.freddy_access.specific_users'))
    end

    it 'skips virtual_agent access line when testing_mode is nil vs false but access label unchanged' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => nil, 'testing_group' => {} } },
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => false, 'testing_group' => {} } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include(I18n.t('audit_log.portal.freddy.who_can_access_field'))
    end

    it 'skips virtual_agent testing users line when user lists match' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [1, 2] } } },
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [2, 1] } } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join
      expect(lines).not_to include(I18n.t('audit_log.portal.freddy.agent_testing_users_field'))
    end

    it 'emits virtual_agent enabled and testing access and user list changes' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'enabled' => false, 'testing_mode' => false, 'testing_group' => {} } },
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [1, 2] } } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.state.enabled'))
      expect(lines).to include(I18n.t('audit_log.portal.freddy_access.specific_users'))
      expect(lines).to include(I18n.t('audit_log.portal.freddy.agent_testing_users_field'))
    end

    it 'virtual_agent testing users line uses NONE when new user list is empty' do
      entry = portal_entry(
        action: 'update',
        changes: {
          configs: [
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [1, 2] } } },
            { 'virtual_agent' => { 'enabled' => true, 'testing_mode' => true, 'testing_group' => { 'users' => [] } } }
          ]
        }
      )
      lines = klass.new(entry).transform_description.flatten.join(' ')
      expect(lines).to include(I18n.t('audit_log.portal.freddy.agent_testing_users_field'))
      expect(lines).to include(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'get_user_names rescues and falls back to ids' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      allow(User).to receive(:where).and_raise(StandardError.new('x'))
      expect(t.send(:get_user_names, [1, 2])).to eq('1, 2')
    end

    it 'get_user_names returns none for blank ids' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:get_user_names, [])).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'format_config_value string branch' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_config_value, 'plain', 'signup_link')).to eq('plain')
    end

    it 'format_requester_group_ids returns none when blank' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:format_requester_group_ids, [])).to eq(AuditLog::Transformers::TransformerConstants::NONE)
    end

    it 'get_requester_group_names rescues to string ids' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      allow(Itil::RequesterGroup).to receive(:unscoped).and_raise(StandardError.new('x'))
      expect(t.send(:get_requester_group_names, [5, 6])).to eq(%w[5 6])
    end

    it 'format_requester_group_ids falls back to id list when resolved names array is empty' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      allow(t).to receive(:get_requester_group_names).with([42]).and_return([])
      expect(t.send(:format_requester_group_ids, [42])).to eq('42')
    end
  end

  describe 'private helpers on Portal' do
    it 'coerce_to_indifferent_hash and i18n_under_prefix_if_exists' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:coerce_to_indifferent_hash, nil).to_h).to eq({})
      allow(I18n).to receive(:exists?).with('audit_log.portal.attributes.nonexistent_key').and_return(false)
      expect(t.send(:i18n_under_prefix_if_exists, 'audit_log.portal.attributes', 'nonexistent_key')).to be_nil
    end

    it 'portal_field_label_i18n_or_humanize falls back to humanize' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      allow(I18n).to receive(:exists?).and_return(false)
      expect(t.send(:portal_field_label_i18n_or_humanize, 'nope.prefix', 'foo_bar')).to eq('Foo bar')
    end

    it 'get_workspace_names returns [] when workspace_ids is blank' do
      t = klass.new(portal_entry(action: 'update', changes: {}))
      expect(t.send(:get_workspace_names, [])).to eq([])
      expect(t.send(:get_workspace_names, nil)).to eq([])
    end
  end
end
