# frozen_string_literal: true

require 'spec_helper'

# Targeted line/branch coverage examples for ActivitiesLog::Transformers::Modules::ReaderNodeTransformer.
# Split out of reader_node_transformer_spec.rb to keep individual file runtimes under the slow-spec
# threshold; behavioural and integration-style examples remain in the original spec file.
RSpec.describe ActivitiesLog::Transformers::Modules::ReaderNodeTransformer, type: :unit do
  setup :activate_authlogic
  let(:test_class) do
    Class.new do
      include ActivitiesLog::Transformers::Modules::ReaderNodeTransformer
      include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer

      def node_initialise(changes, operation)
        @humanized_changes = {}
        @changes = changes.dig(:content, :changes)
        @properties = changes.dig(:content, :properties)
        @operation = operation
        module_type = changes.dig(:content, :properties, :module_type)
        @module_type = module_type&.to_sym || :ticket
      end

      def get_linkage_info(_action, _node_type); end
      def get_next_node_linkage_on_create(_node_type); end

      private

      def reader_common_filters
        { 'only_in_common_table' => 'From common table' }
      end
    end
  end

  let(:transformer) { test_class.new }

  def account
    Account.current
  end

  before do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    allow(account).to receive(:features_included?).and_return(false)
    allow(account).to receive(:er_wf_reader_audit_log?).and_return(true)
    allow(account).to receive(:business_objects).and_return(double(find_by: nil))
    allow(account).to receive(:safe_send).and_return(nil)
    allow(account).to receive(:contact_form).and_return(nil)
    allow(account).to receive(:ci_type_fields).and_return(nil)
    allow(account).to receive(:msp_enabled?).and_return(false)
    allow(Workspace).to receive(:current).and_return(nil)
  end

  describe 'targeted line coverage helpers' do
    # Line 92: reader_activity_with_flat_changes returns activity unchanged when content is not a Hash post-unwrap.
    it 'reader_activity_with_flat_changes returns the original activity when content is not a Hash' do
      activity = { content: 'plain string' }
      expect(transformer.send(:reader_activity_with_flat_changes, activity)).to equal(activity)
    end

    # Line 122: reader_activity_merge_or_flatten_changes! merges raw keys without overwriting model_changes keys.
    it 'reader_activity_merge_or_flatten_changes! does not overwrite existing model_changes keys with raw entries' do
      content = {}
      raw = { model_changes: { a: 1 }, b: 2, a: 99 }.with_indifferent_access
      transformer.send(:reader_activity_merge_or_flatten_changes!, content, raw)
      expect(content[:changes][:a]).to eq(1)
      expect(content[:changes][:b]).to eq(2)
    end

    # Line 137: normalize_reader_filter_payloads! skips non-hash row values.
    it 'normalize_reader_filter_payloads! ignores filter rows that are not hashes' do
      transformer.instance_variable_set(:@changes, { '1_priority' => 'plain' }.with_indifferent_access)
      expect { transformer.send(:normalize_reader_filter_payloads!) }.not_to raise_error
    end

    # Line 140: normalize_reader_filter_payloads! normalizes the operator pair when present.
    it 'normalize_reader_filter_payloads! normalizes pair-fields on filter rows' do
      transformer.instance_variable_set(:@changes, { '1_priority' => { operator: { old: 'is', new: 'is_not' }, parent_value: { 0 => 'a', 1 => 'b' }, lookup_type: nil } }.with_indifferent_access)
      transformer.send(:normalize_reader_filter_payloads!)
      h = transformer.instance_variable_get(:@changes)[:'1_priority']
      expect(h[:operator]).to eq(%w[is is_not])
      expect(h[:parent_value]).to eq(%w[a b])
    end

    # Line 232: ev_type collapsed to nil when array of empties; line 240/253: skip when not meaningful.
    it 'append_reader_sort_and_object_lines collapses empty Array evaluate_type and skips non-meaningful order/sort changes' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@changes, {
        order_by: %w[ASC ASC],
        sort_by: %w[bo_updated_at bo_updated_at],
        return_type: nil,
        evaluate_on: nil,
        evaluate_type: [nil, nil]
      })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(:@reader_audit_evaluate_type, nil)
      allow(transformer).to receive(:reader_audit_evaluate_type_from_node_properties).and_return(nil)
      allow(transformer).to receive(:append_read_from_line)
      transformer.send(:append_reader_sort_and_object_lines)
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).to eq([])
    end

    # Line 270: append_return_type_line guards both translated values blank.
    it 'append_return_type_line skips when translated old and new values are blank' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      # Force the non-meaningful guard to pass while still hitting the new_l/old_l blank guard.
      allow(transformer).to receive(:meaningful_change?).and_return(true)
      allow(transformer).to receive(:translate_reader_return_type).and_return('')
      transformer.send(:append_return_type_line, [99, 100])
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).to be_empty
    end

    # Line 299: append_reader_filter_lines skips non-hash rows.
    it 'append_reader_filter_lines skips numbered keys whose payload is not a hash' do
      transformer.instance_variable_set(:@changes, { '1_priority' => 'plain' })
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      expect { transformer.send(:append_reader_filter_lines) }.not_to raise_error
    end

    # Line 315: reader_filter_criteria_for_audit short-circuits when extracted dotted is blank.
    it 'reader_filter_criteria_for_audit returns the line unchanged when there is no dotted segment' do
      expect(transformer.send(:reader_filter_criteria_for_audit, 'is', 'priority')).to eq('is')
    end

    # Line 325: dedupe_reader_field_token_in_dotted_target returns target untouched when field is blank.
    it 'dedupe_reader_field_token_in_dotted_target returns target unchanged when field is blank' do
      expect(transformer.send(:dedupe_reader_field_token_in_dotted_target, 'priority.value', '')).to eq('priority.value')
    end

    # Line 344: append_one_reader_filter early return when nothing actionable is in the row.
    it 'append_one_reader_filter early-returns for an empty row payload' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.send(:append_one_reader_filter, {})
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).to be_empty
    end

    # Line 395: append_reader_filter_update_lines! emits filter_updated when both summaries differ.
    it 'append_reader_filter_update_lines! emits filter_updated for substantive changes on both sides' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.send(:append_reader_filter_update_lines!, 'Priority', {
        old_summary: 'is 1', new_summary: 'is 2',
        old_criteria: 'is 1', new_criteria: 'is 2',
        old_val: '1', new_val: '2', old_nr: nil, new_nr: nil
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).not_to be_empty
    end

    # Line 434: reader_filter_rhs_blank? else-branch (object responds to blank?).
    it 'reader_filter_rhs_blank? returns the result of blank? for arbitrary scalars' do
      expect(transformer.send(:reader_filter_rhs_blank?, '   ')).to be true
      expect(transformer.send(:reader_filter_rhs_blank?, 'value')).to be false
    end

    # Line 464: reader_filter_nested_rules_parallel_snapshots? rejects two rule-row hashes.
    it 'reader_filter_nested_rules_parallel_snapshots? returns false when both elements are rule-row hashes' do
      a = { name: 'lvl', value: 'a' }
      b = { name: 'lvl', value: 'b' }
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [a, b])).to be false
    end

    # Lines 507, 514: build_reader_filter_criteria_line lookup-prefix label and final assembly.
    it 'build_reader_filter_criteria_line prefixes lookup label and assembles operator + target' do
      result = transformer.send(:build_reader_filter_criteria_line, 'is', 'group_value', 'ticket_fields',
        lookup: 'group_id', nested_rules: nil, nested_label: nil, field_type: nil, field_api: 'group_id')
      expect(result).to be_a(String)
      expect(result.start_with?('is ')).to be true
    end

    # Line 524: reader_audit_filter_rhs_base joins array elements as comma-separated path.
    it 'reader_audit_filter_rhs_base formats array values as comma-separated path' do
      out = transformer.send(:reader_audit_filter_rhs_base, %w[Hardware Computer Mac],
        parent_scope_key: nil, nested_rules: nil, nested_label: nil, field_type: nil,
        field_api: 'category', lookup_type: nil)
      expect(out).to eq('Hardware, Computer, Mac')
    end

    # Line 528: reader_audit_filter_rhs_base prefers resolved nested-category label when present.
    it 'reader_audit_filter_rhs_base returns nested-category label when row is a category row' do
      allow(transformer).to receive(:reader_audit_resolve_nested_category_labels).and_return('Hardware, Computer')
      out = transformer.send(:reader_audit_filter_rhs_base, '1',
        parent_scope_key: nil,
        nested_rules: [{ name: 'level2', value: 'computer' }],
        nested_label: nil, field_type: 'nested_field', field_api: 'category', lookup_type: nil)
      expect(out).to eq('Hardware, Computer')
    end

    # Line 564: reader_audit_lookup_datasource_field_type? matches LOOKUP_FIELD_TYPES.
    it 'reader_audit_lookup_datasource_field_type? matches workflow LOOKUP_FIELD_TYPES' do
      ft = Itil::LookupMethods::LOOKUP_FIELD_TYPES.first
      expect(transformer.send(:reader_audit_lookup_datasource_field_type?, ft)).to be true
    end

    # Line 577, 578: reader_audit_resolve_nested_category_labels picks central nested_label first.
    it 'reader_audit_resolve_nested_category_labels prefers central nested_label for lookup datasources' do
      out = transformer.send(:reader_audit_resolve_nested_category_labels,
        'category', '1', [{ name: 'level2', value: 'item' }], 'custom_lookup', 'Hardware,Computer', lookup_type: 'group_id')
      expect(out).to eq('Hardware, Computer')
    end

    # Line 593: reader_audit_try_tpcr_category_labels returns nil for lookup datasource field types.
    it 'reader_audit_try_tpcr_category_labels returns nil for lookup datasource field types' do
      expect(transformer.send(:reader_audit_try_tpcr_category_labels, 'category', '1', nil, 'custom_lookup', 'ticket')).to be_nil
    end

    # Line 615, 619: reader_audit_resolve_co_category_labels guards on missing source mapping / blank fields.
    it 'reader_audit_resolve_co_category_labels returns nil when source mapping is missing' do
      lego = double('lego', field_options: { 'source_id' => '0', 'field_id' => '0' })
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'category').and_return(lego)
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '1')
      out = transformer.send(:reader_audit_resolve_co_category_labels, 'category', '1', [])
      expect(out).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels returns nil when nested field map is empty' do
      lego = double('lego', field_options: { 'source_id' => '1', 'field_id' => '5' })
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'category').and_return(lego)
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '1')
      out = transformer.send(:reader_audit_resolve_co_category_labels, 'category', nil, [])
      expect(out).to be_nil
    end

    # Line 622: reader_audit_resolve_co_category_labels returns nil when dd_value yields no symbol key.
    it 'reader_audit_resolve_co_category_labels returns nil when dd_value returns nil' do
      lego = double('lego', field_options: { 'source_id' => '1', 'field_id' => '5', 'catalog_item_id' => '0' })
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'category').and_return(lego)
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '1')
      nf = { category_value: '1' }
      allow(transformer).to receive(:reader_audit_build_dd_nested_field_map).and_return(nf)
      helper = double('co_dd_helper')
      allow(helper).to receive(:dd_value).and_return(nil)
      allow(transformer).to receive(:co_dd_helper).and_return(helper)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'category', '1', [])).to be_nil
    end

    # Lines 627, 631: reader_audit_resolve_tpcr_category_labels guards on missing category_field / empty fields map.
    it 'reader_audit_resolve_tpcr_category_labels returns nil when module has no category_field' do
      allow(Account.current).to receive(:safe_send).and_return(nil)
      out = transformer.send(:reader_audit_resolve_tpcr_category_labels, 'ticket', '1', [])
      expect(out).to be_nil
    end

    it 'reader_audit_resolve_tpcr_category_labels returns nil when nested field map is empty' do
      cf = double('cf', id: 5)
      allow(Account.current).to receive(:safe_send).and_return(double(category_field: cf))
      out = transformer.send(:reader_audit_resolve_tpcr_category_labels, 'ticket', nil, [])
      expect(out).to be_nil
    end

    # Lines 639, 641, 644, 645: reader_audit_build_dd_nested_field_map skips non-hash and blank entries.
    it 'reader_audit_build_dd_nested_field_map skips non-hash and blank-name nested rules' do
      out = transformer.send(:reader_audit_build_dd_nested_field_map, 'category', 'root',
        ['plain', { value: 'no-name' }, { name: 'level2', value: 'item' }, { name: 'level3', value: nil }])
      expect(out[:category_value]).to eq('root')
      expect(out[:level2_value]).to eq('item')
      expect(out).not_to have_key(:level3_value)
    end

    # Line 652: reader_audit_co_find_root_nested_field also tries default_category alias.
    it 'reader_audit_co_find_root_nested_field falls back to default_category for category api' do
      bo = double('bo', lego_fields: [])
      expect(transformer.send(:reader_audit_co_find_root_nested_field, bo, 'category')).to be_nil
    end

    # Line 675: normalize_reader_filter_parent_string returns '' when no segments.
    it 'normalize_reader_filter_parent_string returns empty string when there are no segments' do
      expect(transformer.send(:normalize_reader_filter_parent_string, '...')).to eq('')
    end

    # Line 675: normalize_reader_filter_parent_string joins Array parents like dotted strings.
    it 'normalize_reader_filter_parent_string joins non-blank array segments with dots' do
      allow(transformer).to receive(:reader_audit_contextual_path_labels).and_return(['Ticket fields', 'Status'])
      expect(transformer.send(:normalize_reader_filter_parent_string, %w[ticket_fields status])).to eq('Ticket fields.Status')
    end

    # Line 706: reader_audit_contextual_path_labels falls back to API token prettification.
    it 'reader_audit_contextual_path_labels prettifies api-token segments without scope context' do
      out = transformer.send(:reader_audit_contextual_path_labels, %w[some_api_token])
      expect(out.first).to be_a(String)
    end

    # Line 716, 718: reader_audit_scope_key_display_label resolves SR / requested_for / fallback titleize.
    it 'reader_audit_scope_key_display_label translates known scopes and titleizes others' do
      expect(transformer.send(:reader_audit_scope_key_display_label, :service_request_fields)).to be_a(String)
      expect(transformer.send(:reader_audit_scope_key_display_label, :requested_for_fields)).to be_a(String)
      expect(transformer.send(:reader_audit_scope_key_display_label, :other_fields)).to eq('Other Fields')
    end

    # Lines 737, 739, 740: reader_audit_field_label_under_parent_scope routes between requester / module / SR scopes.
    it 'reader_audit_field_label_under_parent_scope routes requester scope to contact field lookup' do
      allow(transformer).to receive(:reader_audit_requester_scope_field_label).with('email').and_return('Email Address')
      expect(transformer.send(:reader_audit_field_label_under_parent_scope, 'requester_fields', 'email')).to eq('Email Address')
    end

    it 'reader_audit_field_label_under_parent_scope returns module-scoped label when present' do
      allow(transformer).to receive(:reader_audit_module_scoped_field_label).and_return('Priority')
      expect(transformer.send(:reader_audit_field_label_under_parent_scope, 'ticket_fields', 'priority')).to eq('Priority')
    end

    it 'reader_audit_field_label_under_parent_scope falls back to filter heading + pretty token' do
      allow(transformer).to receive(:reader_audit_module_scoped_field_label).and_return(nil)
      allow(transformer).to receive(:reader_audit_filter_field_heading).and_return('')
      out = transformer.send(:reader_audit_field_label_under_parent_scope, 'foo_fields', 'some_api')
      expect(out).to eq('Some Api')
    end

    # Line 740: reader_audit_field_label_under_parent_scope prefers SR-specific labels after module misses.
    it 'reader_audit_field_label_under_parent_scope delegates to SR token labels for service_request_fields' do
      allow(transformer).to receive(:reader_audit_module_scoped_field_label).and_return(nil)
      allow(transformer).to receive(:reader_audit_service_request_field_token_label).with('requested_catalog_items').and_return('Requested items')
      out = transformer.send(:reader_audit_field_label_under_parent_scope, 'service_request_fields', 'requested_catalog_items')
      expect(out).to eq('Requested items')
    end

    # Lines 748, 756, 759, 761, 762: requester scope and module scope label paths.
    it 'reader_audit_requester_scope_field_label uses contact_form fields when present' do
      cf = double('cf', label: 'Email Address', name: 'email')
      contact_form = double('contact_form', public_contact_fields_from_cache: [cf])
      allow(cf).to receive(:respond_to?).with(:label).and_return(true)
      allow(cf).to receive(:name).and_return('email')
      allow(Account.current).to receive(:contact_form).and_return(contact_form)
      out = transformer.send(:reader_audit_requester_scope_field_label, 'email')
      expect(out).to eq('Email Address')
    end

    it 'reader_audit_module_scoped_field_label returns category field label for category api alias' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).and_return(:ticket)
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('category_field', label: 'Cat')
      allow(cf).to receive(:respond_to?).with(:label).and_return(true)
      allow(Account.current).to receive(:safe_send).with('ticket_fields').and_return(double(category_field: cf))
      out = transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')
      expect(out).to eq('Cat')
    end

    it 'reader_audit_module_scoped_field_label falls back when category_field exists but has no label method' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).and_return(:ticket)
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('category_field')
      allow(cf).to receive(:respond_to?).with(:label).and_return(false)
      allow(Account.current).to receive(:safe_send).with('ticket_fields').and_return(double(category_field: cf))
      allow(transformer).to receive(:reader_audit_common_filter_fallback_label).with('category').and_return('Category fallback')
      out = transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')
      expect(out).to eq('Category fallback')
    end

    # Line 773: reader_audit_service_request_field_token_label fallback to pretty token.
    it 'reader_audit_service_request_field_token_label prettifies api-like tokens' do
      allow(transformer).to receive(:reader_audit_filter_field_heading).and_return('')
      out = transformer.send(:reader_audit_service_request_field_token_label, 'some_token')
      expect(out).to eq('Some Token')
    end

    # Lines 778, 780, 785, 789: reader_audit_filter_field_heading branches and rescue path.
    it 'reader_audit_filter_field_heading returns empty when api is blank' do
      expect(transformer.send(:reader_audit_filter_field_heading, '')).to eq('')
    end

    it 'reader_audit_filter_field_heading prefers a custom-object override when present' do
      allow(transformer).to receive(:reader_audit_custom_object_field_heading_override).and_return('Override')
      expect(transformer.send(:reader_audit_filter_field_heading, 'bo_display_id')).to eq('Override')
    end

    it 'reader_audit_filter_field_heading rescues from helper failures and returns pretty token' do
      allow(transformer).to receive(:reader_audit_custom_object_field_heading_override).and_raise(StandardError, 'boom')
      out = transformer.send(:reader_audit_filter_field_heading, 'agent_id')
      expect(out).to eq('Agent Id')
    end

    # Lines 810, 813: reader_audit_filter_heading_custom_object branches.
    it 'reader_audit_filter_heading_custom_object returns pretty token when business object is missing' do
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(nil)
      expect(transformer.send(:reader_audit_filter_heading_custom_object, '1', 'asset_tag')).to eq('Asset Tag')
    end

    it 'reader_audit_filter_heading_custom_object returns label from CO lookup when present' do
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(double('bo'))
      allow(transformer).to receive(:reader_audit_co_lego_field_label).and_return('Display Label')
      expect(transformer.send(:reader_audit_filter_heading_custom_object, '1', 'fld')).to eq('Display Label')
    end

    # Line 821, 823, 824, 830: reader_audit_filter_heading_tpcr_module + reader_audit_filter_heading_assets.
    it 'reader_audit_filter_heading_tpcr_module returns module field label when present' do
      fd = double('field', label: 'Group')
      allow(fd).to receive(:respond_to?).with(:label).and_return(true)
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(fd)
      expect(transformer.send(:reader_audit_filter_heading_tpcr_module, 'ticket', 'group_id')).to eq('Group')
    end

    it 'reader_audit_filter_heading_tpcr_module returns category_field label for category alias' do
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('cf', label: 'Cat')
      allow(cf).to receive(:respond_to?).with(:label).and_return(true)
      allow(Account.current).to receive(:safe_send).with('ticket_fields').and_return(double(category_field: cf))
      expect(transformer.send(:reader_audit_filter_heading_tpcr_module, 'ticket', 'category')).to eq('Cat')
    end

    it 'reader_audit_filter_heading_assets returns ci_type_fields label when found' do
      fd = double('fd', label: 'Asset Field')
      ci_rel = double('rel', find_by: fd)
      allow(Account.current).to receive(:ci_type_fields).and_return(ci_rel)
      out = transformer.send(:reader_audit_filter_heading_assets, 'asset_field')
      expect(out).to eq('Asset Field')
    end

    # Line 854: reader_audit_resolve_business_object returns nil when account is missing.
    it 'reader_audit_resolve_business_object returns nil when Account.current is missing' do
      allow(Account).to receive(:current).and_return(nil)
      expect(transformer.send(:reader_audit_resolve_business_object, '1')).to be_nil
    end

    # Lines 871, 872: reader_audit_resolve_business_object falls back through Itil::BusinessObject and lego_entity.
    it 'reader_audit_resolve_business_object falls back to Itil::BusinessObject lookup by id' do
      bo = double('bo')
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Account.current).to receive(:business_objects).and_return(double(find_by: nil))
      allow(Itil::BusinessObject).to receive(:find_by).and_return(bo)
      expect(transformer.send(:reader_audit_resolve_business_object, '42')).to be(bo)
    end

    # Line 892: reader_audit_co_lego_field_label walks nested fields to find a label.
    it 'reader_audit_co_lego_field_label descends into nested fields when top fields do not match' do
      child = double('child', name: 'inner', label: 'Inner Label')
      allow(child).to receive(:try).with(:fields).and_return(nil)
      allow(child).to receive(:try).with(:nested_fields).and_return(nil)
      allow(child).to receive(:respond_to?).with(:label).and_return(true)
      allow(child).to receive(:respond_to?).with(:api_name).and_return(false)
      allow(child).to receive(:respond_to?).with(:hint).and_return(false)
      allow(child).to receive(:label).and_return('Inner Label')

      parent = double('parent', name: 'outer')
      allow(parent).to receive(:try).with(:fields).and_return([child])
      allow(parent).to receive(:try).with(:nested_fields).and_return(nil)
      allow(parent).to receive(:respond_to?).with(:api_name).and_return(false)
      allow(parent).to receive(:respond_to?).with(:hint).and_return(false)
      allow(parent).to receive(:respond_to?).with(:label).and_return(false)
      bo = double('bo', lego_fields: [parent])

      out = transformer.send(:reader_audit_co_lego_field_label, bo, 'inner')
      expect(out).to eq('Inner Label')
    end

    # Line 919: reader_audit_find_module_field returns nil when account is missing.
    it 'reader_audit_find_module_field returns nil when Account.current is missing' do
      allow(Account).to receive(:current).and_return(nil)
      expect(transformer.send(:reader_audit_find_module_field, :ticket, 'priority')).to be_nil
    end

    # Lines 935, 941, 944: reader_audit_resolve_module_field_from_list falls through MS column / field_options / suffix-strip retries.
    it 'reader_audit_resolve_module_field_from_list resolves via MS column when name does not match' do
      f1 = double('f1', name: 'other')
      f2 = double('f2', name: 'real_name')
      allow(f2).to receive(:safe_send).with(:column_name).and_return('priority')
      allow(f1).to receive(:safe_send).with(:column_name).and_return('other_col')
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { 'change' => :column_name }.with_indifferent_access)
      out = transformer.send(:reader_audit_resolve_module_field_from_list, [f1, f2], 'priority', :change)
      expect(out).to be(f2)
    end

    it 'reader_audit_resolve_module_field_from_list strips numeric suffix and retries against name' do
      f1 = double('f1', name: 'priority')
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { 'ticket' => :prefered_ff_col }.with_indifferent_access)
      allow(f1).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      allow(transformer).to receive(:reader_audit_module_field_options_api_matches?).and_return(false)
      out = transformer.send(:reader_audit_resolve_module_field_from_list, [f1], 'priority_1776409023', :ticket)
      expect(out).to be(f1)
    end

    # Line 956: reader_audit_module_field_options_api_matches? false when api is blank.
    it 'reader_audit_module_field_options_api_matches? returns false for blank api' do
      f = double('field')
      allow(f).to receive(:try).and_return(nil)
      expect(transformer.send(:reader_audit_module_field_options_api_matches?, f, '')).to be false
    end

    # Line 968: reader_audit_common_filter_fallback_label returns nil when host does not implement reader_common_filters.
    it 'reader_audit_common_filter_fallback_label returns nil when reader_common_filters is undefined on the host' do
      bare = Class.new { include ActivitiesLog::Transformers::Modules::ReaderNodeTransformer }.new
      expect(bare.send(:reader_audit_common_filter_fallback_label, :anything)).to be_nil
    end

    # Line 984: reader_audit_asset_field_fallback_label uses MSP department key when MSP is enabled.
    it 'reader_audit_asset_field_fallback_label uses MSP department key when MSP is enabled' do
      allow(Account.current).to receive(:msp_enabled?).and_return(true)
      out = transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')
      expect(out).to eq(I18n.t('cmdb.items.new.department_msp'))
    end

    # Line 1007: reader_audit_field_like_api_token? rejects strings containing :: separators.
    it 'reader_audit_field_like_api_token? rejects ::-separated tokens' do
      expect(transformer.send(:reader_audit_field_like_api_token?, 'foo::bar')).to be false
    end

    # Line 1040: reader_audit_stringify_scalar_rhs walks dotted scope paths.
    it 'reader_audit_stringify_scalar_rhs walks dotted scope-prefixed paths through contextual labels' do
      allow(transformer).to receive(:reader_audit_contextual_path_labels).with(%w[ticket_fields priority]).and_return(['Ticket Fields', 'Priority'])
      out = transformer.send(:reader_audit_stringify_scalar_rhs, 'ticket_fields.priority')
      expect(out).to eq('Ticket Fields.Priority')
    end

    # Lines 513-516: build_reader_filter_criteria_line omits a blank operator but still emits the target.
    it 'build_reader_filter_criteria_line builds target-only text when operator is blank' do
      allow(transformer).to receive(:reader_audit_filter_rhs_base).and_return('priority')
      allow(transformer).to receive(:normalize_reader_filter_parent_string).and_return('Ticket fields')
      out = transformer.send(:build_reader_filter_criteria_line, '', '1', nil,
        nested_rules: nil,
        nested_label: nil,
        field_type: 'text',
        field_api: 'priority')
      expect(out).to eq('Ticket fields.priority')
    end

    # Line 524: reader_audit_filter_rhs_base falls through when Array branch yields no stringify parts.
    it 'reader_audit_filter_rhs_base falls through when RHS array stringify parts are all blank' do
      allow(transformer).to receive(:reader_audit_stringify_filter_rhs).and_return('')
      allow(transformer).to receive(:reader_audit_nested_category_row?).and_return(false)
      out = transformer.send(:reader_audit_filter_rhs_base, ['leaf'],
        parent_scope_key: nil,
        nested_rules: nil,
        nested_label: nil,
        field_type: 'text',
        field_api: 'plain_field')
      expect(out).to eq('')
    end

    # Line 505-508: build_reader_filter_criteria_line skips lookup join when resolved lookup label is blank.
    it 'build_reader_filter_criteria_line ignores lookup token when RHS resolution is blank' do
      allow(transformer).to receive(:reader_audit_filter_rhs_base).and_return('v')
      allow(transformer).to receive(:normalize_reader_filter_parent_string).and_return('')
      allow(transformer).to receive(:reader_audit_resolve_rhs_token).with('group_id', parent_scope_key: nil).and_return('')
      out = transformer.send(:build_reader_filter_criteria_line, 'is', nil, nil, lookup: 'group_id', field_api: 'x')
      expect(out).to eq('is v')
    end

    # Lines 1048, 1055, 1069: reader_audit_resolve_rhs_token paths.
    it 'reader_audit_resolve_rhs_token returns blank token unchanged' do
      expect(transformer.send(:reader_audit_resolve_rhs_token, '')).to eq('')
    end

    it 'reader_audit_resolve_rhs_token uses scope-aware label when parent scope is provided' do
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).and_return('Group Name')
      out = transformer.send(:reader_audit_resolve_rhs_token, 'group_id', parent_scope_key: 'ticket_fields')
      expect(out).to eq('Group Name')
    end

    it 'reader_audit_resolve_rhs_token prettifies api-like tokens when no other label resolves' do
      allow(transformer).to receive(:reader_audit_filter_field_heading).and_return('')
      out = transformer.send(:reader_audit_resolve_rhs_token, 'some_api_token')
      expect(out).to eq('Some Api Token')
    end

    # Line 1074: extract_reader_filter_criteria_dotted returns '' when input is blank.
    it 'extract_reader_filter_criteria_dotted returns empty string for blank input' do
      expect(transformer.send(:extract_reader_filter_criteria_dotted, '')).to eq('')
    end

    # Lines 1154, 1165: reader_audit_evaluate_type_from_node_properties parses JSON-string data.
    it 'reader_audit_evaluate_type_from_node_properties parses JSON-string :data and returns evaluate_type' do
      transformer.instance_variable_set(:@properties, { data: '{"evaluate_type":"custom_objects"}' })
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('custom_objects')
    end

    it 'reader_audit_evaluate_type_from_node_properties returns nil when properties is not a Hash' do
      transformer.instance_variable_set(:@properties, 'not-a-hash')
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to be_nil
    end

    # Line 1165: JSON-string :data that parses to a non-Hash does not populate parsed evaluate_type.
    it 'reader_audit_evaluate_type_from_node_properties ignores JSON arrays in string :data' do
      transformer.instance_variable_set(:@properties, { data: '[1,2]', evaluate_type: 'ticket' }.with_indifferent_access)
      expect(transformer.send(:reader_audit_evaluate_type_from_node_properties)).to eq('ticket')
    end

    # Lines 1182, 1185: reader_audit_inferred_custom_objects_read_from? blank / non-numeric guards.
    it 'reader_audit_inferred_custom_objects_read_from? returns false for blank or non-numeric inputs' do
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, nil, nil)).to be false
      expect(transformer.send(:reader_audit_inferred_custom_objects_read_from?, 'plain_string', nil)).to be false
    end

    # Lines 1218, 1219: reader_audit_custom_object_read_from_label returns the resolved label / falls back.
    it 'reader_audit_custom_object_read_from_label returns the bo display label when resolved' do
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).and_return(bo)
      allow(transformer).to receive(:co_reader_audit_business_object_display_label).and_return('My CO')
      expect(transformer.send(:reader_audit_custom_object_read_from_label, '7')).to eq('My CO')
    end

    # Line 1225: reader_audit_resolve_business_object_by_lego_entity_id returns nil for non-numeric.
    it 'reader_audit_resolve_business_object_by_lego_entity_id returns nil for non-numeric inputs' do
      expect(transformer.send(:reader_audit_resolve_business_object_by_lego_entity_id, 'abc')).to be_nil
    end

    # Lines 1231, 1235, 1239, 1242, 1247: co_reader_audit_business_object_display_label paths.
    it 'co_reader_audit_business_object_display_label returns the title attribute when present' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('My BO')
      allow(bo).to receive(:respond_to?).and_return(false)
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to eq('My BO')
    end

    it 'co_reader_audit_business_object_display_label falls back to api_name pretty token when title is blank' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:respond_to?).with(:read_attribute).and_return(true)
      allow(bo).to receive(:read_attribute).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('my_api_name')
      out = transformer.send(:co_reader_audit_business_object_display_label, bo)
      expect(out).to eq('My Api Name')
    end

    it 'co_reader_audit_business_object_display_label returns lego entity title when title and api are blank' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('')
      allow(bo).to receive(:respond_to?).with(:read_attribute).and_return(true)
      allow(bo).to receive(:read_attribute).with(:title).and_return('')
      allow(bo).to receive(:read_attribute).with(:api_name).and_return('')
      allow(bo).to receive(:try).with(:lego_entity_id).and_return(99)
      le = double('le', title: 'Entity Title', name: nil)
      allow(le).to receive(:try).with(:title).and_return('Entity Title')
      allow(le).to receive(:try).with(:name).and_return(nil)
      allow(Lego::LegoEntity).to receive(:find).with(99).and_return(le)
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to eq('Entity Title')
    end

    # Line 139: normalize_reader_filter_payloads! sets :name from :field_name when name is absent.
    it 'normalize_reader_filter_payloads! copies field_name onto name when name is blank' do
      transformer.instance_variable_set(
        :@changes,
        { '1_cf' => { field_name: 'custom_field_x', operator: 'is', value: '1' } }.with_indifferent_access
      )
      transformer.send(:normalize_reader_filter_payloads!)
      h = transformer.instance_variable_get(:@changes)[:'1_cf']
      expect(h[:name]).to eq('custom_field_x')
    end

    # Line 181: build_reader_humanized_changes skips filter/strip work when @operation is destroy.
    it 'build_reader_humanized_changes does not consume top-level reader keys when operation is destroy' do
      changes = {
        name: 'Reader Title',
        '1_pri' => { name: 'priority', operator: 'is', value: '1' },
        workflow_changes: 'x'
      }.with_indifferent_access
      transformer.instance_variable_set(:@operation, :destroy)
      transformer.instance_variable_set(:@changes, changes.deep_dup)
      transformer.instance_variable_set(:@humanized_changes, {})
      transformer.instance_variable_set(:@properties, {})

      allow(transformer).to receive(:get_reader_title)
      allow(transformer).to receive(:stash_reader_audit_evaluate_context_for_filters!)
      transformer.send(:build_reader_humanized_changes, :update)

      leftover = transformer.instance_variable_get(:@changes)
      expect(leftover[:name]).to eq('Reader Title')
      expect(leftover[:workflow_changes]).to eq('x')
      expect(transformer).not_to have_received(:stash_reader_audit_evaluate_context_for_filters!)
    end

    # Lines 591-596: reader_audit_try_tpcr_category_labels positive path (non-lookup field type).
    it 'reader_audit_try_tpcr_category_labels delegates to resolver for ticket nested category shapes' do
      allow(transformer).to receive(:reader_audit_resolve_tpcr_category_labels).with('ticket', '1', []).and_return('Cat Path')
      out = transformer.send(
        :reader_audit_try_tpcr_category_labels,
        'category',
        '1',
        [],
        'nested_field',
        'ticket'
      )
      expect(out).to eq('Cat Path')
    end

    # --- SimpleCov branch sweep: parallel-snapshot guard, contextual labels, stash fallbacks, rescues (~38 misses)

    it 'reader_filter_nested_rules_parallel_snapshots? rejects elements that are not arrays or nil' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [1, 2])).to be false
    end

    it 'reader_filter_nested_rules_parallel_snapshots? rejects two hash snapshots before row-hash guard (463)' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [
        { name: 'lvl1', value: '1' },
        { name: 'lvl2', value: '2' }
      ])).to be false
    end

    it 'reader_audit_resolve_nested_category_labels rescues and formats the central nested_label' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      allow(transformer).to receive(:reader_audit_prefer_central_nested_label_for_lookup_datasource?).and_return(false)
      allow(transformer).to receive(:reader_audit_try_co_category_labels).and_raise(StandardError, 'boom')
      out = transformer.send(
        :reader_audit_resolve_nested_category_labels,
        'category',
        '1',
        [],
        'nested_field',
        'Level1 , Level2',
        lookup_type: nil
      )
      expect(out).to eq('Level1, Level2')
    end

    it 'reader_audit_contextual_path_labels preserves node-id-style segments matching R-slot pattern' do
      out = transformer.send(:reader_audit_contextual_path_labels, %w[R12_hyphen_ticket_fields ticket_fields priority])
      expect(out[0]).to eq('R12_hyphen_ticket_fields')
      expect(out[1]).to be_a(String)
    end

    it 'reader_audit_contextual_path_labels resets scope_ctx when a segment includes " - "' do
      out = transformer.send(:reader_audit_contextual_path_labels, ['ticket_fields - noise', 'custom_field'])
      expect(out[0]).to eq('ticket_fields - noise')
      expect(out.size).to be >= 2
    end

    it 'reader_audit_workflow_lookup_datasource_name? is false when name is blank' do
      expect(transformer.send(:reader_audit_workflow_lookup_datasource_name?, '')).to be false
    end

    it 'stash_reader_audit_evaluate_context_for_filters! substitutes properties when evaluate_type array is compact-empty' do
      transformer.instance_variable_set(
        :@changes,
        { evaluate_on: '1', evaluate_type: [nil, nil], name: 'R' }.with_indifferent_access
      )
      transformer.instance_variable_set(:@properties, { evaluate_type: 'change' }.with_indifferent_access)
      transformer.send(:stash_reader_audit_evaluate_context_for_filters!)
      expect(transformer.instance_variable_get(:@reader_audit_evaluate_type)).to eq('change')
    end

    it 'append_reader_sort_and_object_lines uses cached @reader_audit_evaluate_type when deleted evaluate_type empties out' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      transformer.instance_variable_set(
        :@changes,
        { evaluate_on: { old: '1', new: '2' }, evaluate_type: [nil, nil] }.with_indifferent_access
      )
      allow(transformer).to receive(:reader_audit_evaluate_type_from_node_properties).and_return(nil)
      allow(transformer).to receive(:append_read_from_line) do |_on, t|
        expect(t).to eq('ticket')
      end
      transformer.send(:append_reader_sort_and_object_lines)
      expect(transformer).to have_received(:append_read_from_line)
    end

    it 'append_read_from_line skips sub_contents when read-from labels are unchanged on update' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.instance_variable_set(:@operation, :update)
      allow(transformer).to receive(:reader_object_display).and_return('Same Tenant')
      transformer.send(:append_read_from_line, { old: '1', new: '2' }, 'ticket')
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).to eq([])
    end

    it 'reader_audit_find_module_field rescues StandardError from account field cache reads' do
      acc = Account.current
      allow(acc).to receive(:safe_send).with('ticket_fields_from_cache').and_raise(StandardError, 'disk')
      expect(transformer.send(:reader_audit_find_module_field, :ticket, 'priority')).to be_nil
    end

    it 'translate_reader_return_type honors case-insensitive ANY string like ALL' do
      expect(transformer.send(:translate_reader_return_type, 'ANY')).to be_present
    end

    it 'reader_audit_resolve_rhs_token blanks when standalone token repeats parent_scope_key exactly' do
      expect(transformer.send(:reader_audit_resolve_rhs_token, 'change_fields',
        parent_scope_key: 'change_fields')).to eq('')
    end

    it 'reader_audit_filter_heading_for_evaluate_type yields nil when evaluate_type does not match a known bucket' do
      expect(transformer.send(:reader_audit_filter_heading_for_evaluate_type, 'unknown_eval_bucket', 1, 'fld')).to be_nil
    end

    # Pinpoint remaining branch halves SimpleCov keeps red on reader_node_transformer.rb (coverage HTML unavailable in CI/agent).
    it 'reader_filter_criteria_for_audit returns early when extracted dotted RHS is blank (line 315 true branch)' do
      allow(transformer).to receive(:extract_reader_filter_criteria_dotted).and_return('')
      expect(transformer.send(:reader_filter_criteria_for_audit, 'operator tail preserved', 'api_name')).to eq('operator tail preserved')
    end

    it 'append_reader_filter_update_lines! emits filter_updated when both summaries stay present but differ (line 395)' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'Field', {
        old_summary: 'is old_crit', new_summary: 'is new_crit',
        old_criteria: 'OC', new_criteria: 'NC',
        old_val: 'v1', new_val: 'v2', old_nr: [], new_nr: []
      })
      subs = transformer.instance_variable_get(:@humanized_changes)[:sub_contents]
      expect(subs.size).to eq(1)
    end
    it 'reader_filter_rhs_blank? uses val.nil? when respond_to?(:blank?) is false (line 434 else half)' do
      v = Struct.new(:n).new(1)
      allow(v).to receive(:respond_to?).with(:blank?).and_return(false)
      allow(v).to receive(:respond_to?).and_call_original
      expect(transformer.send(:reader_filter_rhs_blank?, v)).to be false
    end

    it 'reader_audit_lookup_datasource_field_type? reaches LOOKUP_FIELD_TYPES arm without lookup substring match (564 second predicate)' do
      stub_const('Itil::LookupMethods::LOOKUP_FIELD_TYPES', %w[standalone_widget_type])
      expect(transformer.send(:reader_audit_lookup_datasource_field_type?, 'standalone_widget_type')).to be true
      expect(transformer.send(:reader_audit_lookup_datasource_field_type?, 'zzz_no_match_here')).to be false
    end

    it 'reader_audit_resolve_nested_category_labels invokes TPCR path when CO labels are blank (577-578)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      allow(transformer).to receive(:reader_audit_prefer_central_nested_label_for_lookup_datasource?).and_return(false)
      allow(transformer).to receive(:reader_audit_try_co_category_labels).and_return('')
      allow(transformer).to receive(:reader_audit_try_tpcr_category_labels).and_return('Lvl1,Lvl2')
      out = transformer.send(
        :reader_audit_resolve_nested_category_labels,
        'category',
        '1',
        [],
        'nested_field',
        '',
        lookup_type: nil
      )
      expect(out).to eq('Lvl1, Lvl2')
    end

    it 'reader_audit_try_tpcr_category_labels returns immediately for lookup datasource field types (591 first line)' do
      expect(
        transformer.send(:reader_audit_try_tpcr_category_labels, 'locations', '1', [], 'custom_lookup', 'ticket')
      ).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels yields nil early when CO business_object is absent (608)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, nil)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'cat', '1', [])).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels yields nil when lego field_options are blank (610)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '7')
      bo = double('bo', lego_fields: [])
      lf = double('lf', field_options: nil)
      allow(bo.lego_fields).to receive(:to_a).and_return([lf])
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('7').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'x').and_return(lf)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'x', '1', [])).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels yields nil when dd_value hash misses dynamic _value presence (627)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '1')
      lego = double('lego', field_options: { 'source_id' => '0', 'field_id' => '3', 'catalog_item_id' => '0' })
      bo = double('bo', lego_fields: [lego])
      allow(bo.lego_fields).to receive(:to_a).and_return([lego])
      nf = { mycf_value: '1' }
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('1').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).and_return(lego)
      allow(transformer).to receive(:reader_audit_build_dd_nested_field_map).and_return(nf)
      helper = double('co_dd_helper')
      allow(helper).to receive(:dd_value).and_return({ unrelated_value: 'x' })
      allow(transformer).to receive(:co_dd_helper).and_return(helper)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'mycf', '1', [])).to be_nil
    end

    it 'reader_audit_contextual_path_labels uses raw segment when label blank and token is human text (706 else half)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).and_return('')
      raw = transformer.send(:reader_audit_contextual_path_labels, ['ticket_fields', 'not an api token'])
      expect(raw.last).to eq('not an api token')
    end

    it 'reader_audit_requester_scope_field_label falls back without rf.label accessor (748 half)' do
      rf = double('contact_row', name: 'email')
      allow(rf).to receive(:respond_to?).with(:label).and_return(false)
      contact_form = double('contact_form', public_contact_fields_from_cache: [rf])
      allow(Account.current).to receive(:contact_form).and_return(contact_form)
      allow(transformer).to receive(:reader_audit_filter_field_heading).with('email').and_return('')
      expect(transformer.send(:reader_audit_requester_scope_field_label, 'email')).to eq('Email')
    end

    it 'reader_audit_module_scoped_field_label returns nil when scope key maps to no module (756)' do
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'unknown_xyz_fields', 'priority')).to be_nil
    end

    it 'reader_audit_module_scoped_field_label skips fd.label when respond_to?(:label) is false (759)' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).with('ticket_fields').and_return(:ticket)
      fd_obj = double('ticket_field_row', name: 'prio')
      allow(fd_obj).to receive(:respond_to?).with(:label).and_return(false)
      allow(transformer).to receive(:reader_audit_find_module_field).with(:ticket, 'prio').and_return(fd_obj)
      allow(transformer).to receive(:reader_audit_common_filter_fallback_label).with('prio').and_return('Prio Fallback')
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'prio')).to eq('Prio Fallback')
    end

    it 'reader_audit_module_scoped_field_label uses cf.label when category_field responds to label (761 true branch)' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).with('ticket_fields').and_return(:ticket)
      allow(transformer).to receive(:reader_audit_find_module_field).and_return(nil)
      cf = double('category_field')
      allow(cf).to receive(:respond_to?).with(:label).and_return(true)
      allow(cf).to receive(:label).and_return('Category Only')
      tfc = double('tfc', category_field: cf)
      allow(Account.current).to receive(:safe_send).with('ticket_fields').and_return(tfc)
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')).to eq('Category Only')
    end

    it 'reader_audit_filter_field_heading returns label from evaluate-type resolver before token fallback (785)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      transformer.instance_variable_set(:@reader_audit_evaluate_on, nil)
      fd = double('fd', label: 'Eval Type Label')
      allow(fd).to receive(:respond_to?).with(:label).and_return(true)
      allow(transformer).to receive(:reader_audit_find_module_field).with(:ticket, 'impact').and_return(fd)
      expect(transformer.send(:reader_audit_filter_field_heading, 'impact')).to eq('Eval Type Label')
    end

    it 'reader_audit_filter_field_heading rescue path restores pretty token fallback (789)' do
      allow(transformer).to receive(:reader_audit_custom_object_field_heading_override).and_raise(StandardError)
      allow(transformer).to receive(:reader_audit_filter_heading_for_evaluate_type).and_return(nil)
      out = transformer.send(:reader_audit_filter_field_heading, 'agent_id_field')
      expect(out).to eq('Agent Id Field')
    end

    it 'reader_audit_filter_heading_custom_object returns raw field_api when BO missing and token is non-api text (810 false half)' do
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('1').and_return(nil)
      expect(transformer.send(:reader_audit_filter_heading_custom_object, '1', 'Not Snake Case')).to eq('Not Snake Case')
    end

    it 'reader_audit_filter_heading_tpcr_module falls back past category_field lacking label accessor (824 half)' do
      allow(transformer).to receive(:reader_audit_find_module_field).with(:ticket, 'category').and_return(nil)
      cf_block = Object.new
      allow(cf_block).to receive(:respond_to?).with(:label).and_return(false)
      tfc = double('tfc', category_field: cf_block)
      allow(Account.current).to receive(:safe_send).with('ticket_fields').and_return(tfc)
      allow(transformer).to receive(:reader_audit_common_filter_fallback_label).with('category').and_return('Common Cat')
      expect(transformer.send(:reader_audit_filter_heading_tpcr_module, 'ticket', 'category')).to eq('Common Cat')
    end

    it 'reader_audit_filter_heading_assets uses fallback when ci_type_fields find_by misses (832-833)' do
      ci = double('ci', find_by: nil)
      allow(Account.current).to receive(:ci_type_fields).and_return(ci)
      allow(transformer).to receive(:reader_audit_asset_field_fallback_label).with('impact').and_return('Impact Lbl')
      expect(transformer.send(:reader_audit_filter_heading_assets, 'impact')).to eq('Impact Lbl')
    end

    it 'reader_audit_resolve_business_object hits Itil fallback then lego_entity_id branch (872 second disjunct)' do
      bo = double('bo')
      acc_rel = double('AR')
      allow(acc_rel).to receive(:find_by) { |h| (h.is_a?(Hash) && h[:lego_entity_id].to_i == 55) ? bo : nil }
      allow(Workspace).to receive(:current).and_return(nil)
      allow(account).to receive(:business_objects).and_return(acc_rel)
      allow(account).to receive(:id).and_return(99)
      allow(Itil::BusinessObject).to receive(:find_by).with(account_id: 99, id: 55).and_return(nil)
      expect(transformer.send(:reader_audit_resolve_business_object, 55)).to be(bo)
    end

    it 'reader_audit_co_lego_field_label yields nested_fields.try when fields.try is blank then nested_fields succeeds (892 || rhs)' do
      child = double('child', name: 'inner_f', label: 'Inner Hit')
      allow(child).to receive(:respond_to?).with(:label).and_return(true)
      outer = double('outer', name: 'outer_blk')
      allow(outer).to receive(:respond_to?).with(:api_name).and_return(false)
      allow(outer).to receive(:respond_to?).with(:hint).and_return(false)
      allow(outer).to receive(:respond_to?).with(:label).and_return(false)
      allow(outer).to receive(:try).with(:fields).and_return(nil)
      allow(outer).to receive(:try).with(:nested_fields).and_return([child])
      bo = double('bo')
      stack = [outer]
      allow(bo).to receive(:lego_fields).and_return(stack)
      allow(stack).to receive(:to_a).and_return(stack)
      expect(transformer.send(:reader_audit_co_lego_field_label, bo, 'inner_f')).to eq('Inner Hit')
    end

    it 'co_reader_audit_business_object_display_label reads lego_entity_id via read_attribute when try is blank (1242)' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('')
      allow(bo).to receive(:try).with(:lego_entity_id).and_return(nil)
      allow(bo).to receive(:respond_to?).with(:read_attribute).and_return(true)
      allow(bo).to receive(:read_attribute).with(:title).and_return('')
      allow(bo).to receive(:read_attribute).with(:api_name).and_return('')
      allow(bo).to receive(:read_attribute).with(:lego_entity_id).and_return(999)
      le = double('le')
      allow(le).to receive(:try).with(:title).and_return('From Lego')
      allow(le).to receive(:try).with(:name).and_return(nil)
      allow(Lego::LegoEntity).to receive(:find).with(999).and_return(le)
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to eq('From Lego')
    end

    it 'reader_audit_co_lego_field_label drills nested_fields when fields is absent (original nested-stack path)' do
      child = double('child', name: 'deep_cf', label: 'Deep')
      allow(child).to receive(:respond_to?).with(:label).and_return(true)
      parent = double('outer', name: 'outer')
      allow(parent).to receive(:respond_to?).with(:api_name).and_return(false)
      allow(parent).to receive(:respond_to?).with(:hint).and_return(false)
      allow(parent).to receive(:respond_to?).with(:label).and_return(false)
      allow(parent).to receive(:try).with(:fields).and_return(nil)
      allow(parent).to receive(:try).with(:nested_fields).and_return([child])
      bo = double('bo', lego_fields: [parent])
      lbl = transformer.send(:reader_audit_co_lego_field_label, bo, 'deep_cf')
      expect(lbl).to eq('Deep')
    end

    it 'reader_audit_resolve_business_object prefers Workspace business_objects find_by(api_name) over account scan (workspace arm before 872)' do
      bo_ws = double('bo_ws')
      ws_rel = double('ws_rel')
      allow(ws_rel).to receive(:find_by).with(hash_including(id: 'my_bo')).and_return(nil)
      allow(ws_rel).to receive(:find_by).with(hash_including(api_name: 'my_bo')).and_return(bo_ws)
      allow(Workspace).to receive(:current).and_return(double(business_objects: ws_rel))
      acc_rel = double('acc_rel')
      allow(acc_rel).to receive(:find_by).and_raise('account rel should not be queried when workspace resolves')
      allow(account).to receive(:business_objects).and_return(acc_rel)
      expect(transformer.send(:reader_audit_resolve_business_object, 'my_bo')).to eq(bo_ws)
    end

    it 'append_reader_filter_update_lines! covers value_cleared when substantive clears from old to blank (387-388)' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'Fld', {
        old_summary: 'is x', new_summary: '',
        old_criteria: 'oc', new_criteria: '',
        old_val: 'prior', new_val: nil,
        old_nr: nil, new_nr: nil
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents].size).to eq(1)
    end

    it 'append_reader_filter_update_lines! covers value_introduced when RHS appears only on new side (389-390)' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'Fld', {
        old_summary: '', new_summary: 'is y',
        old_criteria: '', new_criteria: 'nc',
        old_val: nil, new_val: 'fresh',
        old_nr: nil, new_nr: nil
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents].size).to eq(1)
    end

    it 'reader_filter_rhs_blank? for Hash combines old-branch true with new-branch false without short-circuit hiding (432 RHS)' do
      expect(transformer.send(:reader_filter_rhs_blank?, { old: '', new: 'still' })).to be false
    end

    it 'reader_filter_nested_rules_parallel_snapshots? succeeds for nil/old snapshot arrays (465 true)' do
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [nil, []])).to be true
    end

    it 'reader_audit_resolve_nested_category_labels skips TPCR when CO labels are already present (577 modifier false)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'custom_objects')
      allow(transformer).to receive(:reader_audit_prefer_central_nested_label_for_lookup_datasource?).and_return(false)
      allow(transformer).to receive(:reader_audit_try_co_category_labels).and_return('Lvl1,Lvl2')
      expect(transformer).not_to receive(:reader_audit_try_tpcr_category_labels)
      out = transformer.send(
        :reader_audit_resolve_nested_category_labels,
        'category',
        '1',
        [],
        'nested_field',
        '',
        lookup_type: nil
      )
      expect(out).to eq('Lvl1, Lvl2')
    end

    it 'reader_audit_resolve_co_category_labels exits when field_options is empty-hash blank (610)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '7')
      bo = double('bo', lego_fields: [])
      lf = double('lf', field_options: {})
      allow(bo.lego_fields).to receive(:to_a).and_return([lf])
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('7').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'x').and_return(lf)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'x', '1', [])).to be_nil
    end

    it 'reader_audit_resolve_co_category_labels returns nil when dd_value has key but blank _value string (627 .presence falsy)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '1')
      lego = double('lego', field_options: { 'source_id' => '0', 'field_id' => '3', 'catalog_item_id' => '0' })
      bo = double('bo', lego_fields: [lego])
      allow(bo.lego_fields).to receive(:to_a).and_return([lego])
      nf = { mycf_value: '1' }
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('1').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).and_return(lego)
      allow(transformer).to receive(:reader_audit_build_dd_nested_field_map).and_return(nf)
      helper = double('co_dd_helper')
      allow(helper).to receive(:dd_value).and_return({ mycf_value: '' })
      allow(transformer).to receive(:co_dd_helper).and_return(helper)
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'mycf', '1', [])).to be_nil
    end

    it 'reader_audit_contextual_path_labels short-circuits on present scoped label (706 lbl.presence true)' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).with('ticket_fields', 'impact').and_return('Impact Label')
      out = transformer.send(:reader_audit_contextual_path_labels, %w[ticket_fields impact])
      expect(out.last).to eq('Impact Label')
    end

    it 'reader_audit_requester_scope_field_label returns rf.label when contact row responds_to label (748 true branch)' do
      rf = double('contact_row', name: 'phone')
      allow(rf).to receive(:respond_to?).with(:label).and_return(true)
      allow(rf).to receive(:label).and_return('Phone Number')
      contact_form = double('contact_form', public_contact_fields_from_cache: [rf])
      allow(Account.current).to receive(:contact_form).and_return(contact_form)
      expect(transformer.send(:reader_audit_requester_scope_field_label, 'phone')).to eq('Phone Number')
    end

    it 'reader_audit_module_scoped_field_label prefers ticket field descriptor label via respond_to?(:label) (759 true)' do
      allow(transformer).to receive(:reader_audit_module_for_parent_scope).with('ticket_fields').and_return(:ticket)
      fd_hit = double('fd_hit', label: 'Status Word')
      allow(fd_hit).to receive(:respond_to?).with(:label).and_return(true)
      allow(transformer).to receive(:reader_audit_find_module_field).with(:ticket, 'status').and_return(fd_hit)
      expect(transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'status')).to eq('Status Word')
    end

    it 'reader_audit_filter_field_heading rescue uses raw field_api for non-token text (788-789 alternate branch)' do
      allow(transformer).to receive(:reader_audit_custom_object_field_heading_override).and_raise(StandardError)
      allow(transformer).to receive(:reader_audit_filter_heading_for_evaluate_type).and_return(nil)
      raw = transformer.send(:reader_audit_filter_field_heading, 'Needs No Titleize')
      expect(raw).to eq('Needs No Titleize')
    end

    it 'reader_audit_asset_field_fallback_label uses MSP department translation when msp_enabled? (984 true half)' do
      allow(Account.current).to receive(:msp_enabled?).and_return(true)
      out = transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')
      expect(out).to eq(I18n.t('cmdb.items.new.department_msp'))
    end

    it 'reader_audit_resolve_module_field_from_list returns stub name match before im_api_name retry on suffix strip (946-947)' do
      matched = double('matched', name: 'logical_token')
      allow(matched).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      allow(matched).to receive(:try).with(:field_options).and_return({})
      other = double('other', name: 'different')
      allow(other).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      allow(other).to receive(:try).with(:field_options).and_return({})
      list = [other, matched]
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { 'ticket' => :prefered_ff_col }.with_indifferent_access)
      fd = transformer.send(:reader_audit_resolve_module_field_from_list, list, 'logical_token_1776409024', :ticket)
      expect(fd).to be(matched)
    end

    it 'reader_audit_custom_object_read_from_label assigns resolved label through single-BO lookup (1218 if bo)' do
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('88').and_return(bo)
      allow(transformer).to receive(:reader_audit_resolve_business_object_by_lego_entity_id).and_return(nil)
      allow(transformer).to receive(:co_reader_audit_business_object_display_label).with(bo).and_return('Resolved CO')
      expect(transformer.send(:reader_audit_custom_object_read_from_label, '88')).to eq('Resolved CO')
    end

    it 'co_reader_audit_business_object_display_label fills lego_entity_id from read_attribute when try yields blank (1241-1242)' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('')
      allow(bo).to receive(:try).with(:lego_entity_id).and_return(nil)
      allow(bo).to receive(:respond_to?).with(:read_attribute).and_return(true)
      allow(bo).to receive(:read_attribute).with(:title).and_return('')
      allow(bo).to receive(:read_attribute).with(:api_name).and_return('')
      allow(bo).to receive(:read_attribute).with(:lego_entity_id).and_return(707)
      le = double('le')
      allow(le).to receive(:try).with(:title).and_return('Lego T')
      allow(le).to receive(:try).with(:name).and_return(nil)
      allow(Lego::LegoEntity).to receive(:find).with(707).and_return(le)
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to eq('Lego T')
    end

    it 'reader_audit_resolve_module_field_from_list probes im_api_name against stripped stub on second suffix retry (948)' do
      api = 'logical_token_177640999'
      stub = 'logical_token'
      opts = { im_api_name: stub }.with_indifferent_access
      f = double('f', name: 'still_not_matching_stub_even_after_strip')
      allow(f).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      allow(f).to receive(:try).with(:field_options).and_return(opts)
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL', { 'ticket' => :prefered_ff_col }.with_indifferent_access)
      fd = transformer.send(:reader_audit_resolve_module_field_from_list, [f], api, :ticket)
      expect(fd).to be(f)
    end

    it 'append_reader_filter_update_lines! skips filter_updated when both summaries identical (396 inequality false)' do
      transformer.instance_variable_set(:@humanized_changes, { sub_contents: [] })
      transformer.send(:append_reader_filter_update_lines!, 'Fld', {
        old_summary: 'is same crit', new_summary: 'is same crit',
        old_criteria: 'X', new_criteria: 'Y',
        old_val: 'a', new_val: 'b', old_nr: [], new_nr: []
      })
      expect(transformer.instance_variable_get(:@humanized_changes)[:sub_contents]).to be_empty
    end

    it 'reader_audit_asset_field_fallback_label uses non-MSP department key explicitly (984 false half of inline ternary)' do
      allow(Account.current).to receive(:msp_enabled?).and_return(false)
      out = transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')
      expect(out).to eq(I18n.t('cmdb.items.new.department'))
    end

    it 'reader_audit_stringify_scalar_rhs dotted path skips contextual walk when scope prefix unknown (1040 conditional false)' do
      raw = transformer.send(:reader_audit_stringify_scalar_rhs, 'foo_suffix.bar_rhs', parent_scope_key: nil)
      expect(raw).to be_present
      expect(raw).not_to include('ticket_fields.')
    end

    it 'reader_audit_custom_object_read_from_label yields evaluate_on when BO resolves but label is blank (1221 fallback)' do
      bo = double('bo')
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('9').and_return(bo)
      allow(transformer).to receive(:reader_audit_resolve_business_object_by_lego_entity_id).and_return(nil)
      allow(transformer).to receive(:co_reader_audit_business_object_display_label).with(bo).and_return('')
      expect(transformer.send(:reader_audit_custom_object_read_from_label, '9')).to eq('9')
    end

    it 'co_reader_audit_business_object_display_label returns nil immediately for nil BO (1231)' do
      expect(transformer.send(:co_reader_audit_business_object_display_label, nil)).to be_nil
    end

    it 'co_reader_audit_business_object_display_label rescue path when Lego lookup raises (1242-1249)' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('')
      allow(bo).to receive(:try).with(:lego_entity_id).and_return(404)
      allow(bo).to receive(:respond_to?).and_return(false)
      allow(Lego::LegoEntity).to receive(:find).with(404).and_raise(StandardError, 'lego!')
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to be_nil
    end

    it 'co_reader_audit_business_object_display_label yields nil when lego_entity has blank title/name (1247 nm branch)' do
      bo = double('bo')
      allow(bo).to receive(:try).with(:title).and_return('')
      allow(bo).to receive(:try).with(:api_name).and_return('')
      allow(bo).to receive(:try).with(:lego_entity_id).and_return(606)
      allow(bo).to receive(:respond_to?).and_return(false)
      le = double('le')
      allow(le).to receive(:try).with(:title).and_return('')
      allow(le).to receive(:try).with(:name).and_return(nil)
      allow(Lego::LegoEntity).to receive(:find).with(606).and_return(le)
      expect(transformer.send(:co_reader_audit_business_object_display_label, bo)).to be_nil
    end

    # ── coverage sweep: 8 branches still red in the 18:08 run ──────────────────

    # Line 434 else (ternary else: respond_to?(:blank?) false → val.nil? path)
    it 'reader_filter_rhs_blank? ternary-else on 434: custom class forces respond_to?(:blank?) false' do
      klass = Class.new do
        def respond_to?(sym, include_private = false)
          return false if sym == :blank?
          super
        end
      end
      val = klass.new
      # respond_to?(:blank?) → false → takes ternary ELSE → val.nil? → false
      expect(transformer.send(:reader_filter_rhs_blank?, val)).to be false
    end

    # Line 592 then (&&: eval_type in allowed list → right side evaluated)
    it 'reader_audit_resolve_nested_category_labels exercises 592 &&-then via ticket evaluate_type' do
      transformer.instance_variable_set(:@reader_audit_evaluate_type, 'ticket')
      transformer.instance_variable_set(:@reader_audit_evaluate_on, nil)
      # normalize('ticket') = 'ticket' → in list → THEN branch of && on 592
      # field_type='category' is not a lookup → line 590 false → reaches 592
      # resolve_tpcr: safe_send('ticket_fields') → nil (before block) → return nil
      result = transformer.send(
        :reader_audit_resolve_nested_category_labels,
        'category', nil, [], 'category', nil
      )
      expect(result).to be_nil
    end

    # Line 609 else (lego_field.field_options NOT blank → don't return nil, proceed to line 610)
    it 'reader_audit_resolve_co_category_labels else on 609: non-blank field_options proceeds past guard' do
      lf = Struct.new(:name, :field_options).new('cf_q', { 'source_id' => '0', 'field_id' => '0' })
      bo_obj = double('bo_obj')
      # Stub bo_obj.lego_fields for reader_audit_co_find_root_nested_field
      allow(bo_obj).to receive(:lego_fields).and_return([lf])
      # Route business_objects so find_in lambda returns bo_obj
      bos_dbl = double('bos')
      allow(bos_dbl).to receive(:find_by).and_return(bo_obj)
      allow(account).to receive(:business_objects).and_return(bos_dbl)
      allow(bo_obj).to receive(:present?).and_return(true)
      allow(bo_obj).to receive(:presence).and_return(bo_obj)
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '41')
      # field_options present → blank? false → ELSE BRANCH → opts loaded → source_id=0 → :ticket
      # field_id=0 → not positive → return nil on line 614
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'cf_q', nil, [])).to be_nil
    end

    # Line 626 else (&.category_field when safe_send returns nil — Account.current nil path)
    it 'reader_audit_resolve_tpcr_category_labels &.-else on 626: Account.current nil skips safe_send chain' do
      allow(Account).to receive(:current).and_return(nil)
      # nil&.safe_send(...) → nil → ELSE of &. → cf = nil → return nil unless nil → nil
      expect(transformer.send(:reader_audit_resolve_tpcr_category_labels, 'ticket', '1', [])).to be_nil
    end

    # Line 705 then (lbl.presence || ... — lbl IS present, short-circuit)
    it 'reader_audit_contextual_path_labels ||-then on 705: present label short-circuits token fallback' do
      # With no scope_ctx, lbl = reader_audit_filter_field_heading(seg).
      # reader_common_filters is defined in test_class → 'only_in_common_table' → 'From common table'
      # But filter_field_heading falls back to pretty_token for unknown api tokens which IS non-blank.
      # Use a segment with no scope prefix so scope_ctx stays nil → goes through filter_field_heading path.
      # reader_audit_field_like_api_token? returns true for snake_case → pretty_token → non-blank.
      result = transformer.send(:reader_audit_contextual_path_labels, %w[group_id])
      # group_id: no scope → lbl = reader_audit_filter_field_heading('group_id') → some non-blank string
      # lbl.presence → truthy → THEN BRANCH of ||
      expect(result.last).to be_a(String).and be_present
    end

    # Line 747 else ×3 (&. chain — contact_form nil path)
    it 'reader_audit_requester_scope_field_label &.-else ×3 on 747: contact_form nil falls back to pretty_token' do
      # before block already stubs account.contact_form → nil
      # Account.current not nil → &. THEN on first
      # nil&.public_contact_fields_from_cache → nil → ELSE on second
      # nil&.detect → nil → ELSE on third
      # rf = nil → reader_audit_filter_field_heading.presence || pretty_token
      result = transformer.send(:reader_audit_requester_scope_field_label, 'email')
      expect(result).to be_a(String)
    end

    it 'reader_audit_requester_scope_field_label &.-else on 747: Account.current nil short-circuits chain' do
      allow(Account).to receive(:current).and_return(nil)
      result = transformer.send(:reader_audit_requester_scope_field_label, 'email')
      expect(result).to be_a(String)
    end

    # Line 760 else ×2 (&. on mod_fields → category_field — both &. nils when Account.current nil)
    it 'reader_audit_module_scoped_field_label &.-else ×2 on 760: Account.current nil skips entire chain' do
      allow(Account).to receive(:current).and_return(nil)
      # reader_audit_find_module_field: acc=nil → return nil naturally (no stub needed)
      # field_api 'category' → enters if → Account.current&.safe_send(...)&.category_field → nil (×2 &. else)
      result = transformer.send(:reader_audit_module_scoped_field_label, 'ticket_fields', 'category')
      expect(result).to be_nil
    end

    # Line 822 else (&. on eval_type_fields → category_field — Account.current nil path)
    it 'reader_audit_filter_heading_tpcr_module &.-else on 822: Account.current nil skips category_field chain' do
      allow(Account).to receive(:current).and_return(nil)
      # reader_audit_find_module_field: acc=nil → return nil naturally
      # field_api 'category' → enters if → Account.current&.safe_send(...)&.category_field → nil (else)
      result = transformer.send(:reader_audit_filter_heading_tpcr_module, 'ticket', 'category')
      expect(result).to be_nil
    end

    # Line 829 else ×2 (Account.current&.ci_type_fields&.find_by — both nils when Account.current nil)
    it 'reader_audit_filter_heading_assets &.-else ×2 on 829: Account.current nil short-circuits &. chain' do
      allow(Account).to receive(:current).and_return(nil)
      # nil&.ci_type_fields → nil (ELSE #1) → nil&.find_by → nil (ELSE #2) → fd = nil
      result = transformer.send(:reader_audit_filter_heading_assets, 'impact')
      expect(result).to be_a(String)
    end

    # Line 983 else (&. nil on Account.current&.msp_enabled? — Account.current nil path)
    it 'reader_audit_asset_field_fallback_label &.-else on 983: Account.current nil → falsy msp_enabled' do
      allow(Account).to receive(:current).and_return(nil)
      # nil&.msp_enabled? → nil (ELSE of &.) → nil? → 'department' (else of ternary)
      result = transformer.send(:reader_audit_asset_field_fallback_label, 'department_id')
      expect(result).to eq(I18n.t('cmdb.items.new.department'))
    end

    # Line 1217 else (label = ... if bo — bo is nil → if-modifier false path)
    it 'reader_audit_custom_object_read_from_label if-else on 1217: bo resolves to nil, falls back to evaluate_on' do
      nil_rel = double('nil_rel')
      allow(nil_rel).to receive(:find_by).and_return(nil)
      allow(account).to receive(:business_objects).and_return(nil_rel)
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Itil::BusinessObject).to receive(:find_by).and_return(nil)
      # '99' is numeric → reader_audit_resolve_business_object('99') runs
      # All find_by return nil → bo = nil; by_lego_entity_id also nil → bo stays nil
      # if bo → FALSE → ELSE BRANCH → label never assigned → falls back to '99'
      expect(transformer.send(:reader_audit_custom_object_read_from_label, '99')).to eq('99')
    end

    # Lines 870/871 else (id_val nil → ternary else: (nil ? A : nil) takes the nil path)
    it 'reader_audit_resolve_business_object ternary-else on 870+871: non-numeric eon keeps id_val nil' do
      # before block already stubs account.business_objects → double(find_by: nil)
      # 'pure_text' → bo_id_candidate → nil (id_val=nil) → ternaries on 870/871 take else → nil
      expect(transformer.send(:reader_audit_resolve_business_object, 'pure_text')).to be_nil
    end

    # Line 891 else (nested not present → stack.concat skipped)
    it 'reader_audit_co_lego_field_label else on 891: lego_field with no nested children skips concat' do
      lf = double('lf_no_children')
      allow(lf).to receive(:name).and_return('irrelevant')
      allow(lf).to receive(:respond_to?).with(:api_name).and_return(false)
      allow(lf).to receive(:respond_to?).with(:hint).and_return(false)
      allow(lf).to receive(:try).with(:fields).and_return(nil)
      allow(lf).to receive(:try).with(:nested_fields).and_return(nil)
      bo = double('bo')
      allow(bo).to receive(:lego_fields).and_return([lf])
      allow(bo.lego_fields).to receive(:to_a).and_return([lf])
      # lf doesn't match 'target' → disp=nil; nested=nil → line 891 if false → ELSE BRANCH
      expect(transformer.send(:reader_audit_co_lego_field_label, bo, 'target')).to be_nil
    end

    # Line 943 else (api.match?(_NNNN) false → if block skipped → return nil)
    it 'reader_audit_resolve_module_field_from_list else on 943: api without 4-digit suffix skips retry block' do
      stub_const('Itil::MultiselectMethods::MS_MODULE_COL',
                 { 'ticket' => :prefered_ff_col }.with_indifferent_access)
      f = double('field_no_match')
      allow(f).to receive(:name).and_return('other')
      allow(f).to receive(:safe_send).with(:prefered_ff_col).and_return(nil)
      allow(f).to receive(:try).with(:field_options).and_return({})
      # 'plain_name' has no _NNNN suffix → match? returns false → ELSE BRANCH → return nil
      expect(transformer.send(:reader_audit_resolve_module_field_from_list,
                               [f], 'plain_name', :ticket)).to be_nil
    end

    # --- 4 remaining missed branches (line numbers from coverage report) ---

    # Line 464 then: a.is_a?(Hash) && b.is_a?(Hash) → TRUE → hash-guard fires → return false
    it 'reader_filter_nested_rules_parallel_snapshots? 464 then: dual Array+Hash element triggers hash guard' do
      # Build an object that satisfies line 463 (is_a?(Array)=true) AND triggers line 464 then (is_a?(Hash)=true)
      dual = Object.new
      dual.define_singleton_method(:is_a?) { |klass| klass == Array || klass == Hash }
      dual.define_singleton_method(:nil?) { false }
      dual.define_singleton_method(:symbolize_keys) { { name: 'test', value: 'x' } }
      # line 463: (dual.nil? || dual.is_a?(Array)) = true → passes guard
      # line 464: dual.is_a?(Hash) = true for both → then-branch evaluated
      # reader_filter_nested_rule_row_hash?(dual): is_a?(Hash)=true, symbolize_keys.keys has :name → true
      # whole condition true → return false
      expect(transformer.send(:reader_filter_nested_rules_parallel_snapshots?, [dual, dual])).to be false
    end

    # Line 593 then: eval_type NOT in allowed list → unless-condition false → return nil (then-branch)
    it 'reader_audit_try_tpcr_category_labels 593 then: eval_type absent from allowed list returns nil early' do
      # field_type nil → reader_audit_lookup_datasource_field_type?(nil) → ft blank → false → passes line 591
      # eval_type 'workflow' NOT in %w[ticket problem change release] → COND false → then-branch → return nil
      result = transformer.send(:reader_audit_try_tpcr_category_labels,
                                'category', nil, [], nil, 'workflow')
      expect(result).to be_nil
    end

    # Line 610 missed branch: lego_field nil → safe-nav skips .field_options call (&.-else side)
    # Uses .with() constraint pattern matching existing working stubs at 2799/3018/3024
    it 'reader_audit_resolve_co_category_labels 610 missed branch: nil lego_field triggers safe-nav else' do
      transformer.instance_variable_set(:@reader_audit_evaluate_on, '9')
      bo = double('bo_for_nil_lego')
      allow(transformer).to receive(:reader_audit_resolve_business_object).with('9').and_return(bo)
      allow(transformer).to receive(:reader_audit_co_find_root_nested_field).with(bo, 'cf_n').and_return(nil)
      # bo non-nil → passes 608
      # lego_field = nil → nil&.field_options → nil (safe-nav SKIPS call: &.-else branch)
      # nil.blank? = true → if-then → return nil
      expect(transformer.send(:reader_audit_resolve_co_category_labels, 'cf_n', nil, [])).to be_nil
    end

    # Line 706 missed branch: api-token-like seg with blank scoped label → ternary-then (pretty_token)
    # Existing test 2824 covers ternary-else (non-api-token seg → seg as-is)
    it 'reader_audit_contextual_path_labels 706 missed branch: blank lbl + api-token seg uses pretty_token' do
      allow(transformer).to receive(:reader_audit_field_label_under_parent_scope).with('ticket_fields', 'cf_token').and_return('')
      result = transformer.send(:reader_audit_contextual_path_labels, %w[ticket_fields cf_token])
      # iter1: 'ticket_fields' → scope key, scope_ctx set, returns scope label
      # iter2: 'cf_token' → else branch (700), scope_ctx present → lbl = stub → ''
      # lbl.presence = nil → ||-else → ternary: api_token?('cf_token') = true (snake_case)
      # → ternary-THEN → reader_audit_pretty_token('cf_token') = 'Cf Token'
      expect(result.last).to eq('Cf Token')
    end
  end
end
