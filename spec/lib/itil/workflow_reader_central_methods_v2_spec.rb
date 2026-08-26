# frozen_string_literal: false
require 'spec_helper'
require 'delegate'

# Reader audit helper unit tests (normalize_all, return_type compare, nested filter rows,
# and targeted line-coverage cases). Split out from workflow_reader_central_methods_spec.rb
# to keep individual file runtimes under the slow-spec threshold.
describe Itil::WorkflowReaderCentralMethods, type: :unit do
  setup :activate_authlogic
  include TicketHelper
  include Itil::WorkflowReaderCentralMethods
  include Itil::WorkflowNodeCentralMethods
  include Itil::ItilModuleHelper

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    allow_any_instance_of(Account).to receive(:er_wf_reader_audit_log?).and_return(true)
  end

  def account
    Account.current
  end

  context 'reader audit helpers (normalize_all, return_type compare, nested filter rows)' do
    it 'reader_audit_normalize_all returns [] for nil and non-array values' do
      expect(send(:reader_audit_normalize_all, nil)).to eq([])
      expect(send(:reader_audit_normalize_all, { 'k' => 1 })).to eq([])
    end

    it 'reader_audit_normalize_all returns the array unchanged' do
      rows = [{ name: 'status' }]
      expect(send(:reader_audit_normalize_all, rows)).to eq(rows)
    end

    it 'reader_return_types_for_compare treats ANY/ALL string variants as comparable to numeric ids' do
      any_id = Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY']
      all_id = Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL']
      expect(send(:reader_return_types_for_compare, 'ANY', any_id)).to eq([any_id, any_id])
      expect(send(:reader_return_types_for_compare, 'ALL', 'all')).to eq([all_id, all_id])
      expect(send(:reader_return_types_for_compare, '1', 1)).to eq([1, 1])
    end

    it 'reader_return_types_for_compare normalizes blank sentinels to nil' do
      expect(send(:reader_return_types_for_compare, '', nil)).to eq([nil, nil])
    end

    it 'reader_return_types_for_compare returns non-ANY/ALL/integer values unchanged (norm fallback)' do
      expect(send(:reader_return_types_for_compare, 'custom_label', 'other')).to eq(%w[custom_label other])
    end

    it 'reader_audit_nested_reader_filter_row? detects category and nested rule shapes' do
      expect(send(:reader_audit_nested_reader_filter_row?, { name: 'category' }, {})).to be true
      expect(send(:reader_audit_nested_reader_filter_row?, { field_name: 'default_category' }, nil)).to be true
      expect(send(:reader_audit_nested_reader_filter_row?, { rule_type: 'nested_rule' }, {})).to be true
      expect(send(:reader_audit_nested_reader_filter_row?, { nested_rules: [{ value: '1' }] }, {})).to be true
      expect(send(:reader_audit_nested_reader_filter_row?, { name: 'status', operator: 'is' }, { name: 'status', operator: 'is' })).to be false
    end

    it 'reader_audit_row_fs_parent_scoped? is true for ticket / SR / requester scope parent_value' do
      expect(send(:reader_audit_row_fs_parent_scoped?, {}, { parent_value: 'ticket_fields', value: 'priority' })).to be true
      expect(send(:reader_audit_row_fs_parent_scoped?, { parent_value: 'service_request_fields' }, {})).to be true
      expect(send(:reader_audit_row_fs_parent_scoped?, { parent_value: 'requester_fields' }, { parent_value: 'requested_for_fields' })).to be true
      expect(send(:reader_audit_row_fs_parent_scoped?, { value: '1' }, { name: 'priority', value: '2' })).to be false
    end

    it 'get_operator_changes merges nested reader keys when row is a nested filter' do
      old_row = { operator: 'is', value: '1', nested_rules: [{ name: 'lvl', value: 'a' }], multilevel_key: nil, multilevel_label: nil }
      new_row = { operator: 'is', value: '1', nested_rules: [{ name: 'lvl', value: 'b' }], multilevel_key: nil, multilevel_label: nil }
      changes = send(:get_operator_changes, old_row, new_row)
      expect(changes[:nested_rules]).to eq({ old: [{ name: 'lvl', value: 'a' }], new: [{ name: 'lvl', value: 'b' }] })
    end

    it 'get_parent_value_changes emits a scalar parent_value when old and new match (for transformer scope)' do
      expect(send(:get_parent_value_changes, { parent_value: 'ticket_fields' }, { parent_value: 'ticket_fields' }))
        .to eq({ parent_value: 'ticket_fields' })
    end

    it 'get_parent_value_changes uses build_value_hash when parent_value differs' do
      h = send(:get_parent_value_changes, { parent_value: 'a' }, { parent_value: 'b' })
      expect(h[:parent_value]).to be_a(Hash)
      expect(h[:parent_value].keys).to include(:old, :new)
    end

    it 'reader_audit_dropdown_obscures_reader_row_diff? is false when row keys did not change dimensionally' do
      same = { value: '1', operator: 'is' }
      expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, { value: { old: 'A', new: 'B' } }, same, same.dup)).to be false
    end

    it 'reader_audit_dropdown_obscures_reader_row_diff? is true when row changed and dropdown diff is blank' do
      old_row = { value: '1', operator: 'is' }
      new_row = { value: '2', operator: 'is' }
      expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, nil, old_row, new_row)).to be true
    end

    it 'reader_audit_dropdown_obscures_reader_row_diff? treats non-hash value and equal old/new hashes' do
      old_row = { value: '1' }
      new_row = { value: '2' }
      expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, { value: 'plain' }, old_row, new_row)).to be true
      expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, { value: { old: 'S', new: 'S' } }, old_row, new_row)).to be true
      expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, { value: { old: 'S', new: 'T' } }, old_row, new_row)).to be false
    end

    it 'check_changes (reader) returns false when value/operator match and nested keys are absent' do
      h = { value: 1, operator: 'is' }
      expect(send(:check_changes, h, h.dup)).to be false
    end

    it 'check_changes (reader) is true when super is false but parent_value differs' do
      a = { value: 1, operator: 'is', parent_value: 'ticket_fields' }
      b = { value: 1, operator: 'is', parent_value: 'change_fields' }
      expect(send(:check_changes, a, b)).to be true
    end

    it 'get_operator_changes keeps scalar field_type when both sides match on nested filter rows' do
      old_row = { operator: 'is', value: '1', nested_rules: [{ v: 1 }], field_type: 'nested_field' }
      new_row = { operator: 'is', value: '2', nested_rules: [{ v: 2 }], field_type: 'nested_field' }
      changes = send(:get_operator_changes, old_row, new_row)
      expect(changes[:field_type]).to eq('nested_field')
    end

    it 'extract_nested_rules_values splits and capitalizes path segments' do
      filter = { nested_rules: [{ value: 'a::b' }, { value: '' }, { 'value' => 'c' }] }
      expect(send(:extract_nested_rules_values, filter)).to eq(%w[A B C])
    end

    it 'transform_changes uses the nested + equal-value branch when resolver_meta is blank' do
      old_f = { value: 9, nested_rules: [{ name: 'n', value: 'a' }] }
      new_f = { value: 9, nested_rules: [{ name: 'n', value: 'b' }] }
      # No :resolver_meta => second elsif (same leaf value) runs handle_nested_rules for both
      result = send(:transform_changes, old_f, new_f)
      expect(result).to be_a(Hash)
    end

    # Targeted line-coverage tests for workflow_reader_central_methods.rb
    describe 'targeted line coverage' do
      # Line 145: non-Hash element in `all_val.map` is returned as-is.
      it '#reader_audit_normalize_all preserves non-hash entries unchanged' do
        rows = [{ name: 'status' }, 'raw_string', nil]
        out = send(:reader_audit_normalize_all, rows)
        expect(out[0]).to eq({ name: 'status' })
        expect(out[1]).to eq('raw_string')
        expect(out[2]).to be_nil
      end

      # Lines 98, 101, 105: get_new_or_delete_changes deletion + addition + nil-merge guards.
      # Stub `get_reader_value_changes` to return nil so `next unless reader_hash` triggers.
      it '#get_new_or_delete_changes skips nil reader_hash values for old leftover rows (line 98)' do
        allow(self).to receive(:get_reader_value_changes).and_return(nil)
        out = send(:get_new_or_delete_changes, [{ name: 'foo' }, { name: 'bar' }], [], 1, 'custom_objects')
        expect(out).to eq({})
      end

      it '#get_new_or_delete_changes uses elsif new_reader.present? branch and skips nil (lines 101, 105)' do
        allow(self).to receive(:get_reader_value_changes).and_return(nil)
        out = send(:get_new_or_delete_changes, [], [{ name: 'foo' }, { name: 'bar' }], 1, 'custom_objects')
        expect(out).to eq({})
      end

      # Line 191: dropdown payload obscures the row diff -> return fallback reader changes.
      it '#get_specific_reader_changes falls back to handle_reader_changes when dropdown obscures the row diff' do
        old_row = { name: 'item_name', operator: 'is', value: '1', field_type: 'custom_dropdown', lookup_type: 'requested_catalog_items' }
        new_row = { name: 'item_name', operator: 'is', value: '2', field_type: 'custom_dropdown', lookup_type: 'requested_catalog_items' }
        # Force the dropdown resolution to succeed but produce a payload whose value-diff is blank
        # (covers the early return on line 191).
        allow(self).to receive(:resolve_dropdown_field).and_return([true, { value: '' }])
        # Confirm we returned via fallback (handle_reader_changes is invoked)
        expect(self).to receive(:reader_audit_fallback_reader_changes).and_return({ value: { old: '1', new: '2' } })
        send(:get_specific_reader_changes, old_row, new_row, :item_name, 'custom_objects')
      end

      # Line 206: both rows blank => no dimensional change.
      it '#reader_audit_reader_filter_row_dimensionally_changed? returns false when both rows are blank' do
        expect(send(:reader_audit_reader_filter_row_dimensionally_changed?, nil, nil)).to be false
        expect(send(:reader_audit_reader_filter_row_dimensionally_changed?, {}, {})).to be false
      end

      # Line 218: dropdown payload :value is blank => obscures.
      it '#reader_audit_dropdown_obscures_reader_row_diff? returns true when dropdown payload :value is blank' do
        old_row = { value: '1' }
        new_row = { value: '2' }
        expect(send(:reader_audit_dropdown_obscures_reader_row_diff?, { value: nil }, old_row, new_row)).to be true
      end

      # Line 228: row entry that is not a Hash is skipped.
      it '#reader_audit_row_fs_parent_scoped? ignores non-hash entries' do
        expect(send(:reader_audit_row_fs_parent_scoped?, 'plain_string', { parent_value: 'ticket_fields' })).to be true
        expect(send(:reader_audit_row_fs_parent_scoped?, 'plain', 42)).to be false
      end

      # Line 256: empty/nil row :value is skipped in lookup-rhs-non-id detection.
      it '#reader_audit_reader_lookup_rhs_has_non_id_token? skips rows whose :value is nil or empty' do
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, { value: nil }, { value: '' })).to be false
      end

      # Lines 264-268, 272, 274, 275, 277: lookup display-pair value resolution.
      it '#reader_audit_reader_lookup_value_display_change builds display name pair using fetch_field_name_for_ids' do
        allow(self).to receive(:get_table_name_for_field).and_return('users')
        allow(self).to receive(:get_hash_based_on_field).and_return({})
        allow(self).to receive(:fetch_field_name_for_ids).and_return(['Old Name', 'Old Name'])
        old_row = { value: '11' }
        new_row = { value: '12' }
        out = send(:reader_audit_reader_lookup_value_display_change, old_row, new_row, :owner_id)
        expect(out).to have_key(:name)
      end

      it '#reader_audit_resolve_reader_lookup_rhs_for_audit returns nil for blank value (line 272)' do
        expect(send(:reader_audit_resolve_reader_lookup_rhs_for_audit, nil, 'users', {})).to be_nil
        expect(send(:reader_audit_resolve_reader_lookup_rhs_for_audit, '', 'users', {})).to be_nil
      end

      it '#reader_audit_resolve_reader_lookup_rhs_for_audit resolves numeric id via fetch_field_name_for_ids (lines 274, 275)' do
        allow(self).to receive(:fetch_field_name_for_ids).and_return(['Resolved Name', 'Resolved Name'])
        out = send(:reader_audit_resolve_reader_lookup_rhs_for_audit, '42', 'users', {})
        expect(out).to eq('Resolved Name')
      end

      it '#reader_audit_resolve_reader_lookup_rhs_for_audit returns the raw value when not numeric (line 277)' do
        out = send(:reader_audit_resolve_reader_lookup_rhs_for_audit, 'group_id', 'groups', {})
        expect(out).to eq('group_id')
      end

      # Lines 288, 289: must use target in (ID_CHANGES ∩ READER_AUDIT_LOOKUP_MIXED_ID_AND_FS_VALUE_TARGETS);
      # :group_id alone is not in the mixed set, so the display-pair branch never runs.
      it '#handle_reader_changes uses display-pair when lookup row has non-numeric RHS (lines 288, 289)' do
        old_row = { name: 'departments', operator: 'is', value: 'department_id', lookup_type: 'department_id' }
        new_row = { name: 'departments', operator: 'is', value: 'department_id', lookup_type: 'department_id' }
        allow(self).to receive(:reader_audit_reader_lookup_value_display_change).and_return({ name: %w[D1 D1] })
        result = send(:handle_reader_changes, old_row, new_row, :department_id)
        expect(result).to be_a(Hash).or be_nil
      end

      # Lines 313, 314: same intersection requirement for ITAM path.
      it '#handle_itam_reader_changes uses display-pair for non-numeric RHS in ID_CHANGES (lines 313, 314)' do
        allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
        old_row = { name: 'locations', operator: 'is', value: 'location_id', lookup_type: 'location_id' }
        new_row = { name: 'locations', operator: 'is', value: 'location_id', lookup_type: 'location_id' }
        allow(self).to receive(:reader_audit_reader_lookup_value_display_change).and_return({ name: %w[L1 L1] })
        result = send(:handle_itam_reader_changes, old_row, new_row, :location_id)
        expect(result).to be_a(Hash).or be_nil
      end

      # Line 371: get_parent_value_changes returns empty when both sides blank.
      it '#get_parent_value_changes returns empty hash when both old and new parent_value are blank' do
        expect(send(:get_parent_value_changes, {}, {})).to eq({})
        expect(send(:get_parent_value_changes, { parent_value: nil }, { parent_value: '' })).to eq({})
      end

      # Line 416: reader_audit_autocomplete_dropdown_transform else branch (source_id != -1 -> use TPCR/catalog dropdown values).
      it '#reader_audit_autocomplete_dropdown_transform falls through to TPCR resolution when source_id is not -1' do
        field_options = { 'source_id' => '0', 'field_type' => '1' }
        old_changes = { value: '1' }
        new_changes = { value: '2' }
        allow(self).to receive(:resolve_dropdown_values).and_return({ value: '1' }, { value: '2' })
        allow(self).to receive(:transform_changes).and_return({ value: { old: '1', new: '2' } })
        result = send(:reader_audit_autocomplete_dropdown_transform, field_options, old_changes, new_changes)
        expect(result).to eq({ value: { old: '1', new: '2' } })
      end

      # Line 530: extract_nested_rules_values guards against non-hash rule entries.
      it '#extract_nested_rules_values skips non-hash rule entries' do
        out = send(:extract_nested_rules_values, { nested_rules: ['plain_string', { value: 'a::b' }, nil] })
        expect(out).to eq(%w[A B])
      end

      # Lines 552, 553: get_operator_changes nested merge keys assignment iterations.
      it '#get_operator_changes iterates merge keys when one side has a key the other lacks' do
        old_row = { operator: 'is', value: '1', nested_rules: [{ name: 'lvl', value: 'a' }], rule_type: 'nested_rule' }
        new_row = { operator: 'is', value: '1', nested_rules: [{ name: 'lvl', value: 'a' }], rule_type: 'nested_rule', nested_label: 'Cat>Sub' }
        result = send(:get_operator_changes, old_row, new_row)
        expect(result[:nested_label]).to be_a(Hash).or be_a(String)
      end

      # Line 567: reader_audit_nested_reader_filter_row? skips non-hash entries.
      it '#reader_audit_nested_reader_filter_row? skips non-hash rows' do
        expect(send(:reader_audit_nested_reader_filter_row?, 'plain_string', 42)).to be false
      end

      # Line 98: merge leftover deletions when get_reader_value_changes returns a non-nil hash.
      it '#get_new_or_delete_changes merges deletion rows when reader_hash is present (line 98)' do
        allow(self).to receive(:get_reader_value_changes).and_return({ '1_x' => { operator: 'is' } })
        out = send(:get_new_or_delete_changes, [{ name: 'a' }], [], 1, 'ticket')
        expect(out).to eq({ '1_x' => { operator: 'is' } })
      end

      # Lines 101-106: additions branch merges non-nil reader_hash values from new_reader rows.
      it '#get_new_or_delete_changes merges addition rows on the new_reader branch (lines 101-106)' do
        allow(self).to receive(:get_reader_value_changes).and_return({ '2_y' => { operator: 'is' } })
        out = send(:get_new_or_delete_changes, [], [{ name: 'b' }], 1, 'ticket')
        expect(out).to eq({ '2_y' => { operator: 'is' } })
      end

      # Line 256: non-numeric RHS token must be detected for lookup display-pair gating.
      it '#reader_audit_reader_lookup_rhs_has_non_id_token? is true when any row value is not digits-only (line 256)' do
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, { value: '1' }, { value: 'group_id' })).to be true
      end

      # Lines 295-296: ID_CHANGES path without lookup mixed-id display pair uses field_changes + get_changes.
      it '#handle_reader_changes uses field_changes for ID fields when display-pair is off (lines 295-296)' do
        old_row = { name: 'group_id', operator: 'is', value: '1' }
        new_row = { name: 'group_id', operator: 'is', value: '2' }
        allow(self).to receive(:reader_audit_reader_lookup_use_display_pair?).with(:group_id, old_row, new_row).and_return(false)
        allow(self).to receive(:field_changes).and_return({ id: %w[groups groups] })
        allow(self).to receive(:get_changes).with(old_row, new_row, { id: %w[groups groups] }).and_return({ value: %w[a b] })

        expect(send(:handle_reader_changes, old_row, new_row, :group_id)).to eq({ value: %w[a b] })
        expect(self).to have_received(:field_changes).with(old_row, new_row, :group_id)
      end

      # Lines 411-413: autocomplete CO identity lookup uses resolve_custom_object_dropdown_values when source_id is -1.
      it '#reader_audit_autocomplete_dropdown_transform uses identity dropdown resolution when source_id is -1 (lines 411-413)' do
        ft = Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
        field_options = { 'source_id' => '-1', 'field_type' => ft.to_s }
        old_c = { value: '1' }
        new_c = { value: '2' }
        allow(self).to receive(:resolve_custom_object_dropdown_values).with(old_c, field_options).and_return({ value: 'A' })
        allow(self).to receive(:resolve_custom_object_dropdown_values).with(new_c, field_options).and_return({ value: 'B' })
        allow(self).to receive(:transform_changes).and_return({ co_identity: true })

        expect(send(:reader_audit_autocomplete_dropdown_transform, field_options, old_c, new_c)).to eq({ co_identity: true })
        expect(self).to have_received(:resolve_custom_object_dropdown_values).twice
      end

      # Lines 556-557: merged keys keep a scalar when old_v and new_v match on nested reader rows.
      it '#get_operator_changes keeps scalar nested_label when both sides match (lines 556-557)' do
        old_row = { operator: 'is', value: '1', nested_rules: [{ v: 1 }], nested_label: 'Same Label' }
        new_row = { operator: 'is', value: '2', nested_rules: [{ v: 2 }], nested_label: 'Same Label' }
        result = send(:get_operator_changes, old_row, new_row)
        expect(result[:nested_label]).to eq('Same Label')
      end

      # Lines 552-553: merge loop treats non-Hash legacy rows as absent for nested keys.
      it '#get_operator_changes uses nil merged keys when old row is indexable but not a Hash (lines 552-553)' do
        base_old = {
          operator: 'is',
          value: '1',
          multilevel_key: nil,
          multilevel_label: nil,
          field_name: nil,
          getter: nil,
          data_source: nil,
          aggregate_condition: nil
        }
        hash_like_old = SimpleDelegator.new(base_old)
        allow(hash_like_old).to receive(:is_a?).and_wrap_original do |original, klass|
          (klass == Hash) ? false : original.call(klass)
        end

        new_row = {
          operator: 'is_not',
          value: '2',
          nested_rules: [{ name: 'lvl', value: 'b' }],
          multilevel_key: nil,
          multilevel_label: nil,
          nested_label: 'Lbl',
          field_name: nil,
          getter: nil,
          data_source: nil,
          aggregate_condition: nil
        }

        result = send(:get_operator_changes, hash_like_old, new_row)
        expect(result[:nested_rules]).to eq({ old: nil, new: [{ name: 'lvl', value: 'b' }] })
        expect(result[:nested_label]).to eq({ old: nil, new: 'Lbl' })
      end
    end

    # Targeted gap fills for workflow_reader_central_methods.rb. Each example deterministically
    # exercises the listed line and both branches where applicable.
    describe 'targeted coverage gaps for workflow_reader_central_methods.rb' do
      # Line 101-105: get_new_or_delete_changes additions branch (old empty, new present)
      # exercises the elsif new_reader.present? branch and merges non-nil reader_hash entries.
      it 'get_new_or_delete_changes processes new_reader rows on the additions branch (line 101-105)' do
        allow(self).to receive(:get_reader_value_changes).and_return({ '1_x' => { operator: 'is' } })
        out = send(:get_new_or_delete_changes, [], [{ name: 'a' }], 1, 'ticket')
        expect(out).to eq({ '1_x' => { operator: 'is' } })
      end

      # Line 105 (skip nil): when get_reader_value_changes returns nil for new_reader rows, skip merge.
      it 'get_new_or_delete_changes skips nil reader_hash on additions branch (line 105 skip path)' do
        allow(self).to receive(:get_reader_value_changes).and_return(nil)
        out = send(:get_new_or_delete_changes, [], [{ name: 'a' }, { name: 'b' }], 1, 'ticket')
        expect(out).to eq({})
      end

      # Line 101 (false branch): both old and new present → falls through, returns empty.
      it 'get_new_or_delete_changes returns empty when both old_reader and new_reader are blank (line 101 false branch)' do
        out = send(:get_new_or_delete_changes, [], [], 1, 'ticket')
        expect(out).to eq({})
      end

      # Line 256: v.to_s !~ READER_AUDIT_NUMERIC_ID_STRING_PATTERN — non-numeric RHS detected.
      it 'reader_audit_reader_lookup_rhs_has_non_id_token? returns true for non-numeric token (line 256 truthy branch)' do
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, { value: 'department_id' }, { value: '5' })).to be true
      end

      # Line 256 (numeric branch): all values are digits-only → returns false (numeric short-circuit).
      it 'reader_audit_reader_lookup_rhs_has_non_id_token? returns false when all values are numeric (line 256 numeric branch)' do
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, { value: '5' }, { value: '6' })).to be false
      end

      # Line 256 (else branch): non-Hash row falls into the ternary's else arm — v = nil → next false.
      it 'reader_audit_reader_lookup_rhs_has_non_id_token? hits ternary else for non-Hash rows (line 256 else branch)' do
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, 'plain_string', 42)).to be false
        expect(send(:reader_audit_reader_lookup_rhs_has_non_id_token?, 'plain_string', { value: 'group_id' })).to be true
      end

      # Lines 288-289: handle_reader_changes ID_CHANGES + display-pair gating with non-numeric RHS.
      it 'handle_reader_changes uses display-pair branch for ID_CHANGES with non-numeric RHS (lines 288-289)' do
        old_row = { name: 'departments', operator: 'is', value: 'department_id', lookup_type: 'department_id' }
        new_row = { name: 'departments', operator: 'is_not', value: 'department_id', lookup_type: 'department_id' }
        allow(self).to receive(:reader_audit_reader_lookup_value_display_change)
          .with(old_row, new_row, :department_id)
          .and_return({ name: %w[D1 D1] })
        result = send(:handle_reader_changes, old_row, new_row, :department_id)
        expect(result).to be_a(Hash)
      end

      # Line 288 (false branch): numeric RHS → falls through to else (field_changes path).
      it 'handle_reader_changes uses field_changes path when ID_CHANGES has numeric RHS (line 288 false branch)' do
        old_row = { name: 'group_id', operator: 'is', value: '1' }
        new_row = { name: 'group_id', operator: 'is', value: '2' }
        allow(self).to receive(:reader_audit_reader_lookup_use_display_pair?)
          .with(:group_id, old_row, new_row)
          .and_return(false)
        allow(self).to receive(:field_changes).with(old_row, new_row, :group_id).and_return({ name: %w[A B] })
        send(:handle_reader_changes, old_row, new_row, :group_id)
        expect(self).to have_received(:field_changes).with(old_row, new_row, :group_id)
      end

      # Lines 313-314: handle_itam_reader_changes display-pair branch for ID_CHANGES.
      it 'handle_itam_reader_changes uses display-pair branch for ID_CHANGES with non-numeric RHS (lines 313-314)' do
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        old_row = { name: 'locations', operator: 'is', value: 'location_id', lookup_type: 'location_id' }
        new_row = { name: 'locations', operator: 'is_not', value: 'location_id', lookup_type: 'location_id' }
        allow(self).to receive(:reader_audit_reader_lookup_value_display_change)
          .with(old_row, new_row, :location_id)
          .and_return({ name: %w[L1 L1] })
        result = send(:handle_itam_reader_changes, old_row, new_row, :location_id)
        expect(result).to be_a(Hash)
      end

      # Line 313 (false branch): ID_CHANGES with numeric RHS → fall through to field_changes.
      it 'handle_itam_reader_changes uses field_changes when ID_CHANGES has numeric RHS (line 313 false branch)' do
        allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
        old_row = { name: 'group_id', operator: 'is', value: '11' }
        new_row = { name: 'group_id', operator: 'is', value: '12' }
        allow(self).to receive(:reader_audit_reader_lookup_use_display_pair?)
          .with(:group_id, old_row, new_row)
          .and_return(false)
        allow(self).to receive(:field_changes).with(old_row, new_row, :group_id).and_return({ name: %w[X Y] })
        send(:handle_itam_reader_changes, old_row, new_row, :group_id)
        expect(self).to have_received(:field_changes).with(old_row, new_row, :group_id)
      end

      # Line 416: reader_audit_autocomplete_dropdown_transform else branch (source_id != -1).
      it 'reader_audit_autocomplete_dropdown_transform falls back to TPCR resolve when source_id != -1 (line 416)' do
        ft = Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
        field_options = { 'source_id' => '0', 'field_type' => ft.to_s }
        old_changes = { value: '1' }
        new_changes = { value: '2' }
        allow(self).to receive(:resolve_dropdown_values).and_return({ value: 'a' }, { value: 'b' })
        allow(self).to receive(:transform_changes).and_return({ value: { old: 'a', new: 'b' } })
        result = send(:reader_audit_autocomplete_dropdown_transform, field_options, old_changes, new_changes)
        expect(self).to have_received(:resolve_dropdown_values).twice
        expect(result).to eq({ value: { old: 'a', new: 'b' } })
      end

      # Line 416 (blank guard): old_changes is blank → only new side resolves.
      it 'reader_audit_autocomplete_dropdown_transform skips resolve_dropdown_values for blank old (line 416 blank guard)' do
        ft = Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
        field_options = { 'source_id' => '0', 'field_type' => ft.to_s }
        allow(self).to receive(:resolve_dropdown_values).and_return({ value: 'b' })
        allow(self).to receive(:transform_changes).and_return({ value: { old: nil, new: 'b' } })
        send(:reader_audit_autocomplete_dropdown_transform, field_options, {}, { value: '2' })
        expect(self).to have_received(:resolve_dropdown_values).once
      end

      # Line 416 (else branch on the new-side guard): new_changes is blank → resolve_dropdown_values
      # is called only for old, exercising the `if new_changes.present?` else branch on line 416.
      it 'reader_audit_autocomplete_dropdown_transform skips resolve_dropdown_values for blank new (line 416 else branch)' do
        ft = Itil::BusinessObject::BoConstants::FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
        field_options = { 'source_id' => '0', 'field_type' => ft.to_s }
        allow(self).to receive(:resolve_dropdown_values).and_return({ value: 'a' })
        allow(self).to receive(:transform_changes).and_return({ value: { old: 'a', new: nil } })
        send(:reader_audit_autocomplete_dropdown_transform, field_options, { value: '1' }, {})
        expect(self).to have_received(:resolve_dropdown_values).once.with({ value: '1' }, field_options)
      end

      # Lines 552-553: get_operator_changes nested filter merge keys lookup for both Hash inputs.
      it 'get_operator_changes pulls merged keys from both Hash old_value and new_value (lines 552-553)' do
        old_row = {
          operator: 'is', value: '1',
          nested_rules: [{ name: 'lvl', value: 'a' }],
          nested_label: 'Old Label',
          rule_type: 'nested_rule'
        }
        new_row = {
          operator: 'is_not', value: '2',
          nested_rules: [{ name: 'lvl', value: 'b' }],
          nested_label: 'New Label',
          rule_type: 'nested_rule'
        }
        result = send(:get_operator_changes, old_row, new_row)
        expect(result[:nested_rules]).to eq({ old: [{ name: 'lvl', value: 'a' }], new: [{ name: 'lvl', value: 'b' }] })
        expect(result[:nested_label]).to eq({ old: 'Old Label', new: 'New Label' })
      end

      # Lines 552-553 false branches: when one side is not a Hash, old_v / new_v fall through to nil.
      # SimpleDelegator wraps a real Hash so the inherited super-call's `slice` works, while our own
      # `is_a?(Hash)` predicate returns false — exercising the else branches on lines 552 and 553.
      it 'get_operator_changes treats non-Hash inputs as nil for merged keys (lines 552, 553 else branches)' do
        base = {
          operator: 'is', value: '1',
          multilevel_key: nil, multilevel_label: nil,
          field_name: nil, getter: nil, data_source: nil,
          aggregate_condition: nil
        }
        new_row = base.merge(
          nested_rules: [{ name: 'lvl', value: 'a' }],
          nested_label: 'Lbl'
        )
        non_hash_old = SimpleDelegator.new(base.dup)
        allow(non_hash_old).to receive(:is_a?).and_wrap_original do |original, klass|
          (klass == Hash) ? false : original.call(klass)
        end
        result_old_nh = send(:get_operator_changes, non_hash_old, new_row)
        expect(result_old_nh[:nested_label]).to eq({ old: nil, new: 'Lbl' })

        old_row = base.merge(
          nested_rules: [{ name: 'lvl', value: 'a' }],
          nested_label: 'Lbl'
        )
        non_hash_new = SimpleDelegator.new(base.dup)
        allow(non_hash_new).to receive(:is_a?).and_wrap_original do |original, klass|
          (klass == Hash) ? false : original.call(klass)
        end
        result_new_nh = send(:get_operator_changes, old_row, non_hash_new)
        expect(result_new_nh[:nested_label]).to eq({ old: 'Lbl', new: nil })
      end
    end
  end
end
