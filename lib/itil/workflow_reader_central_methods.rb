# frozen_string_literal: true
module Itil
  module WorkflowReaderCentralMethods
    include Itil::WorkflowNodeCentralMethods
    include Itil::WorkflowConditionCentralMethods
    include Itil::BusinessObject::BoConstants
    EVALUATE_READER_ATTRIBUTES = [:evaluate_on, :evaluate_type, :order_by, :sort_by, :label_id, :return_type].freeze

    # get_operator_changes slice drops these; reader audit / Hypertrail need them for nested paths and leaf diffs.
    READER_AUDIT_FILTER_MERGE_KEYS = %i[
      nested_rules nested_label field_type rule_type lookup_type parent_value type
    ].freeze
    READER_AUDIT_NESTED_CATEGORY_NAME_KEYS = %w[category default_category].freeze
    # Reader lookup RHS: digits-only strings resolve via id lookup; anything else is an FS field token.
    READER_AUDIT_NUMERIC_ID_STRING_PATTERN = /\A\d+\z/.freeze

    # Rows with these parent_value scopes carry nested FS tokens in `value`; CO lego dropdown
    # resolution targets the wrong shape and can raise or yield empty Hypertrail diffs — UI then
    # shows no filter lines. Skip resolve_dropdown_field and use generic row diff; parent_value is
    # still merged (including when unchanged) so the activity transformer can label RHS tokens.
    READER_AUDIT_FS_PARENT_SCOPE_KEYS = %w[
      ticket_fields change_fields problem_fields release_fields
      requester_fields requested_for_fields service_request_fields
    ].freeze

    def build_reader_changes(node_changes)
      return {} unless Account.current.er_wf_reader_audit_log?
      @old_changes = (node_changes.dig(0) || {}).with_indifferent_access
      @new_changes = (node_changes.dig(1) || {}).with_indifferent_access
      @old_all = reader_audit_normalize_all(@old_changes[:all])
      @new_all = reader_audit_normalize_all(@new_changes[:all])

      changes = {}
      old_type = @old_changes[:evaluate_type].to_s
      new_type = @new_changes[:evaluate_type].to_s
      old_on = @old_changes[:evaluate_on]
      new_on = @new_changes[:evaluate_on]

      # Do not blend evaluate_type when it changes (e.g. custom_objects → assets). Using the old type
      # runs CO dropdown resolution on asset filters; lego_field can be nil and raise — empty audit logs.
      if old_type != new_type
        removals = get_reader_changes(@old_all.dup, [], 1, old_on, old_type)
        changes.merge!(removals) if removals.present?
        addition_start = @old_all.size + 1
        additions = get_reader_changes([], @new_all.dup, addition_start, new_on, new_type)
        changes.merge!(additions) if additions.present?
      else
        evaluate_on = old_on || new_on
        changes.merge!(get_reader_changes(@old_all, @new_all, 1, evaluate_on, old_type))
      end
      EVALUATE_READER_ATTRIBUTES.each do |attribute|
        if attribute == :return_type
          old_cmp, new_cmp = reader_return_types_for_compare(@old_changes[:return_type], @new_changes[:return_type])
          next if old_cmp == new_cmp

          changes[:return_type] = [@old_changes[:return_type], @new_changes[:return_type]]
        elsif @old_changes[attribute] != @new_changes[attribute]
          changes[attribute] = [@old_changes[attribute], @new_changes[attribute]]
        end
      end
      changes
    end

    # Positional diff for reader `all` rows. Mirrors WorkflowNodeCentralMethods#compare_fields_by_position
    # and #get_remaining_fields (action node): zip while both sides exist, then deletions are
    # get_reader_value_changes(row, {}), tail additions are get_reader_value_changes({}, row).
    def get_reader_changes(old_reader, new_reader, position, evaluate_on, evaluate_type)
      # update
      changes_hash = {}
      @business_object = Account.current.business_objects.find_by(id: evaluate_on.to_i) if evaluate_type.eql?('custom_objects')
      while old_reader.present? && new_reader.present? do
        position, changes = get_update_changes(old_reader, new_reader, position, evaluate_type)
        changes_hash.merge!(changes) if changes
      end
      # new
      changes = get_new_or_delete_changes(old_reader, new_reader, position, evaluate_type) if old_reader.present? || new_reader.present?
      changes_hash.merge!(changes) if changes
      changes_hash
    end

    def get_update_changes(old_reader, new_reader, position, evaluate_type)
      if old_reader.dig(0, :name) != new_reader.dig(0, :name)
        changes = get_reader_value_changes(old_reader.shift, {}, position, evaluate_type)
      else
        changes = get_reader_value_changes(old_reader.shift, new_reader.shift, position, evaluate_type)
      end
      position += 1
      [position, changes]
    end

    def get_new_or_delete_changes(old_reader, new_reader, position, evaluate_type)
      changes_hash = {}
      # Leftover rows after zipping: remaining `old` = deletions (old vs {}), remaining `new` = additions ({} vs new).
      if old_reader.present?
        old_reader.each do |value|
          reader_hash = get_reader_value_changes(value, {}, position, evaluate_type)
          position += 1
          next unless reader_hash
          changes_hash.merge!(reader_hash)
        end
      elsif new_reader.present?
        new_reader.each do |value|
          reader_hash = get_reader_value_changes({}, value, position, evaluate_type)
          position += 1
          next unless reader_hash
          changes_hash.merge!(reader_hash)
        end
      end
      changes_hash
    end
    def get_reader_value_changes(old_reader, new_reader, position, evaluate_type)
      reader_value_changes = {}
      reader_name, target_reader_name = determine_reader_name(old_reader, new_reader)
      title = "#{position}_#{reader_name}".to_sym
      reader_changes = get_specific_reader_changes(old_reader, new_reader, target_reader_name.to_sym, evaluate_type)
      reader_changes.merge!(get_parent_value_changes(old_reader, new_reader)) if old_reader.key?(:parent_value) || new_reader.key?(:parent_value)
      return if reader_changes.blank?
      # LHS is always the field on the object being read (`name`). `reader_name` may be `parent_type`
      # (parser, webrequest, reader, …) for dispatch keys — using that as field_name made audits show
      # the node type instead of the actual filter field (e.g. Lobby "Priority" vs "Parser").
      #
      # `get_operator_changes` slices `field_name` from the row; for lookup filters that can be the FS
      # token on the RHS (e.g. responder_id) rather than the CO field (`locations`). Set audit LHS from
      # `name` so activity rows show the correct custom object filter field. End-of-life rows keep the
      # I18n label from `handle_end_of_life_changes`.
      lhs_field_api = old_reader[:name].presence || new_reader[:name].presence
      if target_reader_name.to_sym == :end_of_life
        reader_changes[:field_name] ||= lhs_field_api.presence || reader_name.to_s
      else
        reader_changes[:field_name] = lhs_field_api.presence || reader_name.to_s
      end
      reader_value_changes[title] = reader_changes.deep_symbolize_keys
      reader_value_changes
    end

    private

    def reader_audit_normalize_all(all_val)
      return [] if all_val.nil?
      return [] unless all_val.is_a?(Array)

      # Hypertrail / JSON often yields string keys per row. Positional diff uses dig(0, :name);
      # get_changes uses :value / :operator — without symbol keys every row looks unchanged.
      all_val.map do |row|
        row.is_a?(Hash) ? row.deep_symbolize_keys : row
      end
    end

    # Coerce reader return_type for equality (DB/JSON may use string keys or "1"/1; missing key vs default ANY).
    def reader_return_types_for_compare(old_val, new_val)
      norm = lambda do |v|
        next nil if v.nil? || v == ''

        s = v.to_s.upcase
        next Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL'] if s == 'ALL'
        next Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY'] if s == 'ANY'
        next v.to_i if v.respond_to?(:to_i) && v.to_s.match?(READER_AUDIT_NUMERIC_ID_STRING_PATTERN)

        v
      end
      [norm.call(old_val), norm.call(new_val)]
    end

    def determine_reader_name(old_reader, new_reader)
      reader_name = old_reader[:name] || new_reader[:name]
      reader_name = old_reader[:parent_type] || new_reader[:parent_type] if WORKFLOW_NODES.include?(old_reader.dig(:parent_type)) || WORKFLOW_NODES.include?(new_reader.dig(:parent_type))
      target_reader_name = reader_name
      if old_reader.key?(:lookup_type) || new_reader.key?(:lookup_type)
        lookup_type = old_reader[:lookup_type] || new_reader[:lookup_type]
        target_reader_name = lookup_type if LOOKUP_FIELDS.include?(target_reader_name.to_sym) || ID_CHANGES.include?(lookup_type.to_sym)
      end
      [reader_name, target_reader_name]
    end

    def get_specific_reader_changes(old_value, new_value, target_reader_name, evaluate_type)
      return {} if get_changes(old_value, new_value).nil?
      if evaluate_type.eql?('custom_objects') && !reader_audit_row_fs_parent_scoped?(old_value, new_value) # dropdown fields
        # Dup so resolution mutates copies only; a blank dropdown diff must not win over a real
        # row change (e.g. new filter row, TPCR/custom lookup value stored as API name).
        is_dropdown, changes =
          begin
            resolve_dropdown_field(old_value.deep_dup, new_value.deep_dup)
          rescue StandardError
            [false, nil]
          end
        if is_dropdown && changes.present?
          # Lookup-backed CO fields (e.g. priority from ticket_fields) can resolve both sides to the
          # same label while raw storage differs (numeric id vs field api_name), or drop the value
          # diff entirely — then activity logs show nothing. Prefer generic row diff when the
          # dropdown payload no longer reflects a real change on the row.
          return reader_audit_fallback_reader_changes(old_value, new_value, target_reader_name) if
            reader_audit_dropdown_obscures_reader_row_diff?(changes, old_value, new_value)
          return changes
        end
      end
      reader_audit_fallback_reader_changes(old_value, new_value, target_reader_name)
    end

    def reader_audit_fallback_reader_changes(old_value, new_value, target_reader_name)
      Account.current.itam_powered_from_device42? ? handle_itam_reader_changes(old_value, new_value, target_reader_name) : handle_reader_changes(old_value, new_value, target_reader_name)
    end

    def reader_audit_reader_filter_row_dimensionally_changed?(old_row, new_row)
      old_row = (old_row || {}).to_h.deep_symbolize_keys
      new_row = (new_row || {}).to_h.deep_symbolize_keys
      return false if old_row.blank? && new_row.blank?

      %i[value operator parent_value lookup_type type].any? do |k|
        old_row[k].to_s != new_row[k].to_s
      end
    end

    def reader_audit_dropdown_obscures_reader_row_diff?(dropdown_changes, old_row, new_row)
      return false unless reader_audit_reader_filter_row_dimensionally_changed?(old_row, new_row)
      return true if dropdown_changes.blank?

      v = dropdown_changes[:value]
      return true if v.blank?

      return true unless v.is_a?(Hash)

      h = v.with_indifferent_access
      h[:old].eql?(h[:new])
    end

    def reader_audit_row_fs_parent_scoped?(old_row, new_row)
      [old_row, new_row].compact.any? do |row|
        next false unless row.is_a?(Hash)
        pv = row.with_indifferent_access[:parent_value]
        next false if pv.blank?

        head = pv.to_s.split('.').first.to_s
        READER_AUDIT_FS_PARENT_SCOPE_KEYS.include?(head)
      end
    end

    # Lookup-backed location/department rows often mix numeric ids (resolve to names) with FS field
    # references in `value` (e.g. "location", "group_id"). `field_changes` assumes ids only;
    # `"token".to_i` becomes 0 and breaks resolution, which yields spurious "filter removed" and
    # truncated RHS text in reader audit UI.
    #
    # Note: reader rows use `name: :departments` with `lookup_type: :department_id` — dispatch uses
    # +department_id+ (+LOOKUP_FIELDS+ lists +:departments+, not +:department_id+).
    READER_AUDIT_LOOKUP_MIXED_ID_AND_FS_VALUE_TARGETS = (
      LOOKUP_FIELDS + %i[department_id location_id department location]
    ).freeze

    def reader_audit_reader_lookup_use_display_pair?(target_reader_name, old_value, new_value)
      return false unless READER_AUDIT_LOOKUP_MIXED_ID_AND_FS_VALUE_TARGETS.include?(target_reader_name.to_sym)

      reader_audit_reader_lookup_rhs_has_non_id_token?(old_value, new_value)
    end

    def reader_audit_reader_lookup_rhs_has_non_id_token?(old_value, new_value)
      [old_value, new_value].compact.any? do |row|
        v = row.is_a?(Hash) ? row[:value] : nil
        next false if v.nil? || v == ''

        v.to_s !~ READER_AUDIT_NUMERIC_ID_STRING_PATTERN
      end
    end

    def reader_audit_reader_lookup_value_display_change(old_value, new_value, target_reader_name)
      table_name = get_table_name_for_field(target_reader_name)
      field_hash = get_hash_based_on_field(target_reader_name)
      old_disp = reader_audit_resolve_reader_lookup_rhs_for_audit(old_value[:value], table_name, field_hash)
      new_disp = reader_audit_resolve_reader_lookup_rhs_for_audit(new_value[:value], table_name, field_hash)
      { name: [old_disp, new_disp] }
    end

    def reader_audit_resolve_reader_lookup_rhs_for_audit(val, table_name, field_hash)
      return nil if val.nil? || val == ''

      s = val.to_s
      return fetch_field_name_for_ids(s, s, table_name, field_hash)[0] if s.match?(READER_AUDIT_NUMERIC_ID_STRING_PATTERN)

      val
    end

    def handle_reader_changes(old_value, new_value, target_reader_name)
      case target_reader_name
      when :impact
        changes = handle_impact_changes(old_value, new_value)
      when *NORMAL_CHANGES
        changes = get_changes(old_value, new_value)
      when *ID_CHANGES
        changes =
          if reader_audit_reader_lookup_use_display_pair?(target_reader_name, old_value, new_value)
            get_changes(
              old_value,
              new_value,
              reader_audit_reader_lookup_value_display_change(old_value, new_value, target_reader_name)
            )
          else
            get_changes(old_value, new_value, field_changes(old_value, new_value, target_reader_name))
          end
      when :end_of_life
        changes = handle_end_of_life_changes(old_value, new_value, target_reader_name)
      else
        changes = get_changes(old_value, new_value)
      end
      changes
    end

    def handle_itam_reader_changes(old_value, new_value, target_reader_name)
      case target_reader_name
      when *ITAM_DROPDOWN_CHANGES
        changes = handle_itam_dropdown_changes(old_value, new_value, target_reader_name)
      when *ITAM_ID_CHANGES
        changes = get_changes(old_value, new_value, field_changes_from_inventory(old_value, new_value, target_reader_name))
      when *ID_CHANGES
        changes =
          if reader_audit_reader_lookup_use_display_pair?(target_reader_name, old_value, new_value)
            get_changes(
              old_value,
              new_value,
              reader_audit_reader_lookup_value_display_change(old_value, new_value, target_reader_name)
            )
          else
            get_changes(old_value, new_value, field_changes(old_value, new_value, target_reader_name))
          end
      else
        changes = get_changes(old_value, new_value)
      end
      changes
    end

    def handle_end_of_life_changes(old_value, new_value, target_reader_name)
      changes = get_nested_changes(old_value, new_value, target_reader_name)
      changes[:field_name] = I18n.t('ci_type_fields.default_end_of_life')
      changes
    end

    def handle_impact_changes(old_value, new_value)
      impact_value_map = Cmdb::CmdbHelper::BUSINESS_IMPACT_ID_VALUE.map { |item| [item[:id], item[:value]] }.to_h
      old_value[:value] = impact_value_map.dig(old_value[:value].to_i) || old_value[:value] if old_value[:value]
      new_value[:value] = impact_value_map.dig(new_value[:value].to_i) || new_value[:value] if new_value[:value]
      get_changes(old_value, new_value)
    end

    def handle_itam_dropdown_changes(old_value, new_value, target_reader_name)
      id_value_map = fetch_dropdown_choices(target_reader_name).map { |item| [item[:id], item[:value]] }.to_h
      if parse_values_to_int?(target_reader_name)
        old_value[:value] = old_value[:value].to_i if old_value[:value]
        new_value[:value] = new_value[:value].to_i if new_value[:value]
      end
      old_value[:value] = id_value_map.dig(old_value[:value]) || old_value[:value] if old_value[:value]
      new_value[:value] = id_value_map.dig(new_value[:value]) || new_value[:value] if new_value[:value]
      get_changes(old_value, new_value)
    end

    def fetch_dropdown_choices(target_reader_name)
      case target_reader_name
      when :impact
        Itam::Constants::IMPACT_FIELD_CHOICES.map(&:with_indifferent_access)
      when :device_type_id
        Itam::Constants::DEVICE_TYPES.map(&:with_indifferent_access)
      when :virtualsubtype_id
        Itam::Constants::DEVICE_VIRTUAL_SUBTYPES.map(&:with_indifferent_access)
      end
    end

    def parse_values_to_int?(target_reader_name)
      [:device_type_id, :virtualsubtype_id].include?(target_reader_name)
    end

    def get_parent_value_changes(old_reader, new_reader)
      changes = {}
      old_value = old_reader.dig(:parent_value)
      new_value = new_reader.dig(:parent_value)
      return changes if old_value.blank? && new_value.blank?

      # When parent_value is unchanged (e.g. both ticket_fields), still emit it on the audit payload.
      # Otherwise the activity transformer never gets a scope for RHS tokens and falls back to
      # pretty-printing api names ("Major Incident Type 1776409023" instead of the ticket field label).
      if old_value == new_value
        changes[:parent_value] = old_value.presence || new_value
      else
        changes[:parent_value] = build_value_hash(old_value, new_value)
      end
      changes
    end

    def resolve_dropdown_field(old_changes, new_changes)
      name = old_changes[:name] || new_changes[:name]
      lego_field = @business_object.lego_fields.find { |field| field.name.eql?(name) }
      field_options = lego_field.field_options.stringify_keys
      changes = reader_audit_resolve_co_dropdown_pair(field_options, old_changes, new_changes)
      return false, {} if changes.nil?

      [true, changes]
    end

    def reader_audit_resolve_co_dropdown_pair(field_options, old_changes, new_changes)
      case field_options['field_type'].to_i
      when FIELD_OPTIONS_FIELD_TYPE[:drop_down], FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd], FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
        reader_audit_standard_dropdown_transform(field_options, old_changes, new_changes)
      when FIELD_OPTIONS_FIELD_TYPE[:auto_complete]
        reader_audit_autocomplete_dropdown_transform(field_options, old_changes, new_changes)
      end
    end

    def reader_audit_standard_dropdown_transform(field_options, old_changes, new_changes)
      old_filter = resolve_dropdown_values(old_changes, field_options) if old_changes.present?
      new_filter = resolve_dropdown_values(new_changes, field_options) if new_changes.present?
      transform_changes(old_filter, new_filter)
    end

    def reader_audit_autocomplete_dropdown_transform(field_options, old_changes, new_changes)
      # source_id -1: CO record id (identity lookup). Other sources use TPCR / catalog like drop_down.
      if field_options['source_id'].to_i == -1
        old_filter = resolve_custom_object_dropdown_values(old_changes, field_options) if old_changes.present?
        new_filter = resolve_custom_object_dropdown_values(new_changes, field_options) if new_changes.present?
      else
        old_filter = resolve_dropdown_values(old_changes, field_options) if old_changes.present?
        new_filter = resolve_dropdown_values(new_changes, field_options) if new_changes.present?
      end
      transform_changes(old_filter, new_filter)
    end

    def resolve_dropdown_values(changes, field_options)
      field_id = field_options['field_id']
      source = DD_SOURCE_NAME_BY_ID[field_options['source_id'].to_i]
      case source
      when :ticket, :change, :problem, :release
        resolve_tcpr_dropdown_values(changes, field_id, field_options, source)
      when :service_item
        resolve_service_item_dropdown_values(changes, field_id, field_options, source)
      when :requester
        resolve_requester_dropdown_values(changes, field_id, field_options, source)
      else
        return {}
      end
    end

    def resolve_tcpr_dropdown_values(changes, field_id, field_options, source)
      field = workspace.safe_send("#{source}_fields_from_cache").detect { |f| f.id == field_id.to_i }
      if field.field_type.eql?('default_ticket_type')
        ticket_types = workspace.ticket_types_from_cache.collect { |c| [c.id, c.value] }.to_h
        changes[:value] = ticket_types.dig(changes[:value].to_i)
      elsif field.choices_hash.dig(changes[:value].to_i)
        changes[:value] = field.choices_hash.dig(changes[:value].to_i)
      else
        resolve_dependent_dropdown_values(changes, field_options, field, source)
      end
      changes
    end

    def resolve_dependent_dropdown_values(changes, field_options, field, source)
      transformer_meta = {
        attr_key: :display_id,
        data_id: changes[:value],
        field_type: :custom_dropdown,
        source: source
      }
      if field_options['field_type'].to_i == FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
        transformer_meta.merge!({ mod_name: 'Itil::SharedPicklistValue', fetch_by: :display_id })
        transformer_meta[:cat_dd_dropdowm] = true
      else # FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]
        transformer_meta[:dd_dropdown] = true
        mod = DD_CHOICE_MOD_BY_ID[field_options.dig('source_id').to_i]
        transformer_meta.merge!({ mod_name: mod, fetch_by: :display_id })
      end
      changes[:resolver_meta] = Itil::BusinessObject::ImLegoFieldsHelper.read_and_convert_trans_meta(transformer_meta.deep_dup, changes.stringify_keys, []).symbolize_keys
      changes
    end

    def resolve_service_item_dropdown_values(changes, field_id, field_options, source)
      transformer_meta = {
        catalog_mod_name: 'Catalog::Item',
        catalog_data_id: field_options['catalog_item_id'],
        item_field_id: field_id,
        data_id: changes[:value],
        source: source
      }
      changes[:resolver_meta] = Itil::BusinessObject::ImLegoFieldsHelper.read_and_convert_trans_meta(transformer_meta.deep_dup, changes.stringify_keys, []).symbolize_keys
      changes
    end

    def resolve_requester_dropdown_values(changes, field_id, field_options, source)
      field = DD_FIELD_MOD_BY_ID[field_options['source_id'].to_i].constantize.find_by(id: field_options["field_id"])
      transformer_meta = {
        mod_name: DD_FIELD_MOD_BY_ID[field_options['source_id'].to_i],
        mod_api_name: field.api_name,
        data_id: changes[:value],
        source: source
      }
      field = Object.const_get(transformer_meta[:mod_name]).find_by(api_name: transformer_meta[:mod_api_name])
      changes[:value] = (field.choices.find { |lang| lang[:value] == changes[:value] } || {})[:name]
      changes
    end

    def resolve_custom_object_dropdown_values(changes, field_options)
      bo = Account.current.business_objects.find_by(id: field_options['custom_object_id'])
      identity_field = Lego::LegoEntity.find(bo.lego_entity_id).form_options.stringify_keys["fs_identity_fields"]
      records = Lego::LegoRecord.where(bo.lego_entity_id, {'bo_display_id':changes[:value].to_i}).data
      changes[:value] = (records.present? && records[0].data[identity_field.to_sym].present?) ? records[0].data[identity_field.to_sym] : changes[:value]
      changes
    end

    def transform_changes(old_filter, new_filter)
      old_filter = old_filter || {}
      new_filter = new_filter || {}
      resolver_meta = old_filter.dig(:resolver_meta) || new_filter.dig(:resolver_meta)
      has_nested_rules = old_filter.dig(:nested_rules) || new_filter.dig(:nested_rules)

      if resolver_meta.present? && has_nested_rules
        handle_nested_rules(old_filter, new_filter)
      elsif has_nested_rules && old_filter[:value].present? && old_filter[:value] == new_filter[:value]
        handle_nested_rules(old_filter, new_filter)
      else
        handle_simple_rules(old_filter, new_filter)
      end

      get_changes(old_filter || {}, new_filter || {})
    end

    def handle_nested_rules(old_filter, new_filter)
      old_filter[:value] = extract_nested_rules_values(old_filter) if old_filter.dig(:nested_rules)
      new_filter[:value] = extract_nested_rules_values(new_filter) if new_filter.dig(:nested_rules)
    end

    def handle_simple_rules(old_filter, new_filter)
      old_filter[:value] = old_filter.dig(:resolver_meta, :data_id) || old_filter.stringify_keys["value"] if old_filter.present?
      new_filter[:value] = new_filter.dig(:resolver_meta, :data_id) || new_filter.stringify_keys["value"] if new_filter.present?
    end

    def extract_nested_rules_values(filter)
      Array(filter.dig(:nested_rules)).filter_map do |rule|
        next unless rule.is_a?(Hash)
        val = rule.with_indifferent_access[:value].to_s
        next if val.blank?
        val.split("::").map(&:capitalize)
      end.flatten.uniq
    end

    def check_changes(old_value, new_value)
      return true if super

      old_value = old_value.presence || {}
      new_value = new_value.presence || {}
      return false if old_value.blank? && new_value.blank?

      %i[nested_rules nested_label field_type rule_type lookup_type parent_value type].any? { |key| old_value[key] != new_value[key] }
    end

    def get_operator_changes(old_value, new_value)
      changes = super(old_value, new_value)
      return changes unless reader_audit_nested_reader_filter_row?(old_value, new_value)

      READER_AUDIT_FILTER_MERGE_KEYS.each do |key|
        old_v = old_value.is_a?(Hash) ? old_value[key] : nil
        new_v = new_value.is_a?(Hash) ? new_value[key] : nil
        next if old_v.blank? && new_v.blank?
        changes[key] =
          if old_v == new_v
            old_v.presence || new_v
          else
            build_value_hash(old_v, new_v)
          end
      end
      changes
    end

    def reader_audit_nested_reader_filter_row?(old_row, new_row)
      [old_row, new_row].compact.any? do |h|
        next false unless h.is_a?(Hash)
        h[:nested_rules].present? || h[:nested_label].present? ||
          h[:rule_type].to_s == 'nested_rule' ||
          h[:field_type].to_s.match?(/nested|category|default_category/i) ||
          READER_AUDIT_NESTED_CATEGORY_NAME_KEYS.include?(h[:name].to_s) ||
          READER_AUDIT_NESTED_CATEGORY_NAME_KEYS.include?(h[:field_name].to_s)
      end
    end
  end
end
