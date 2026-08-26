# frozen_string_literal: true

module ActivitiesLog
  module Transformers
    module Modules
      module ReaderNodeTransformer
        # Domain-heavy reader audit: many explicit branches (evaluate type, parent scope, field shape).
        # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
        # Itil::BusinessObject::Helpers#dd_value expects #custom_field_name (category → :category_value).
        # rubocop:disable Zeitwerk/Naming -- nested helper; not a Zeitwerk-autoloaded path constant
        class CoDdLabelHelper
          include Itil::BusinessObject::Helpers

          def custom_field_name(field_name)
            "#{field_name}_value".to_sym
          end
        end
        # rubocop:enable Zeitwerk/Naming

        # Maps storage/API sort_by values to keys under audit_log.workflow.reader.sort_by in en.yml.
        READER_SORT_BY_I18N_KEY = {
          'bo_updated_at' => 'bo_updated_at',
          'updated_at' => 'bo_updated_at',
          'bo_created_at' => 'bo_created_at',
          'created_at' => 'created_at',
          'bo_display_id' => 'bo_display_id'
        }.freeze

        # Hypertrail nests reader diffs under content.changes.model_changes; other nodes keep flat changes.
        READER_CHANGES_WRAPPER_KEYS = %i[model_changes system_changes misc_changes].freeze

        # Raw parent scope keys as stored on reader filters (order matters for longest match if we add multi-part keys later).
        READER_FILTER_PARENT_SCOPE_KEYS = %w[
          ticket_fields change_fields problem_fields release_fields requester_fields requested_for_fields
          service_request_fields
        ].freeze

        READER_RETURN_TYPE_NAMES = { 1 => 'any', 2 => 'all' }.freeze
        # Sonar S1192: whole-string numeric id check (bo id, RHS tokens, etc.)
        READ_AUDIT_DIGITS_ONLY_STRING_PATTERN = /\A\d+\z/.freeze

        def workflow_reader_create(activity)
          reader_run_pipeline(activity, :create)
        end

        def workflow_reader_update(activity)
          op = reader_operation_from_action(activity[:action])
          reader_run_pipeline(activity, op)
        end

        def workflow_reader_destroy(activity)
          reader_run_pipeline(activity, :destroy)
        end

        def reader_trans(key, options = {})
          I18n.t("audit_log.workflow.reader.#{key}", **options)
        end

        private

        def reader_run_pipeline(activity, operation)
          return {} unless Account.current.er_wf_reader_audit_log?
          flat = reader_activity_with_flat_changes(activity)
          node_initialise(flat, operation)
          safeguard_reader_activity_state!
          normalize_reader_changes!
          normalize_reader_filter_payloads!
          case operation
          when :destroy
            workflow_reader_run_destroy
          else
            build_reader_humanized_changes(operation)
          end
        rescue StandardError
          {}
        end

        def reader_operation_from_action(action)
          s = action.to_s
          return :create if s.end_with?('reader_create') || s == 'create'
          return :destroy if s.end_with?('reader_destroy') || s == 'destroy'
          :update
        end

        # Returns a copy of the activity with content.changes flattened from Hypertrail's model_changes wrapper,
        # or leaves a flat changes hash in place when model_changes is absent (event/action payloads are already flat).
        def reader_activity_with_flat_changes(activity)
          return activity if activity.blank?
          act = activity.deep_dup
          content = act[:content] || act['content']
          content = unwrap_reader_activity_content_array!(act, content)
          return activity unless content.is_a?(Hash)
          raw = content[:changes] || content['changes']
          early_act = reader_activity_apply_model_changes_only!(act, content, raw)
          return early_act if early_act
          return activity unless raw.is_a?(Hash)
          raw = raw.with_indifferent_access
          reader_activity_merge_or_flatten_changes!(content, raw)
          act
        end

        def unwrap_reader_activity_content_array!(act, content)
          return content unless content.is_a?(Array) && content.length == 1 && content.first.is_a?(Hash)

          c = content.first
          act[:content] = c
          c
        end

        def reader_activity_apply_model_changes_only!(act, content, raw)
          return nil if raw.is_a?(Hash) || !(content[:model_changes] || content['model_changes']).is_a?(Hash)

          mc = (content[:model_changes] || content['model_changes']).with_indifferent_access.dup
          content[:changes] = mc
          act
        end

        def reader_activity_merge_or_flatten_changes!(content, raw)
          if raw[:model_changes].is_a?(Hash)
            merged = raw[:model_changes].with_indifferent_access.dup
            raw.except(*READER_CHANGES_WRAPPER_KEYS).each do |k, v|
              merged[k] = v unless merged.key?(k)
            end
            content[:changes] = merged.with_indifferent_access
          else
            flat = raw.except(*READER_CHANGES_WRAPPER_KEYS)
            content[:changes] = flat.with_indifferent_access if flat.present?
          end
        end

        # Normalize per-filter rows from Hypertrail / central payloads (field_name, operator shapes) without
        # changing workflow_reader_central_methods.rb output format for in-app diffs.
        def normalize_reader_filter_payloads!
          @changes.each_key do |k|
            next unless k.to_s.match?(/\A\d+_/)
            v = @changes[k]
            next unless v.is_a?(Hash)
            h = v.deep_symbolize_keys
            h[:name] = h[:field_name] if h[:name].blank? && h[:field_name].present?
            h[:operator] = reader_audit_normalize_pair_field(h[:operator]) if h.key?(:operator)
            h[:parent_value] = reader_audit_normalize_pair_field(h[:parent_value]) if h.key?(:parent_value)
            h[:lookup_type] = reader_audit_normalize_pair_field(h[:lookup_type]) if h.key?(:lookup_type)
            @changes[k] = h
          end
        end

        # Coerce {old:, new:}, {0=>x,1=>y}, or leave scalars/arrays (except turn old/new hash into [old,new] for operators).
        def reader_audit_normalize_pair_field(field)
          case field
          when Hash
            fh = field.with_indifferent_access
            if fh.key?(:old) || fh.key?(:new)
              [fh[:old], fh[:new]]
            elsif fh.key?('0') || fh.key?(:'0') || fh.key?(0)
              [fh[0] || fh['0'], fh[1] || fh['1']]
            else
              field
            end
          else
            field
          end
        end

        # Hypertrail payloads may omit content.changes or properties; nil @changes breaks the transformer and the
        # activity row is dropped (WorkflowTransformer rescues and skips). Event/action paths rarely hit this.
        def safeguard_reader_activity_state!
          @changes = (@changes || {}).with_indifferent_access
          @properties = (@properties || {}).with_indifferent_access
        end

        def normalize_reader_changes!
          @changes = @changes.deep_symbolize_keys
        end

        def build_reader_humanized_changes(operation)
          # Always set title so workflow activity rows are not dropped when Hypertrail sends an update
          # with an empty or unrecognized diff wrapper (WorkflowTransformer skips blank :content).
          get_reader_title
          @humanized_changes[:sub_contents] ||= []
          return @humanized_changes if operation == :update && @changes.blank?
          if @operation != :destroy
            get_linkage_info(:create, :reader) if @operation == :create
            stash_reader_audit_evaluate_context_for_filters!
            reader_name = @changes.delete(:name)
            @changes.delete(:workflow_changes)
            append_reader_sort_and_object_lines
            append_reader_filter_lines
            @changes.delete(:label_id)
            get_node_name(reader_name, 'reader')
            get_next_node_linkage_on_create(:reader) if @operation == :create
          end
          @humanized_changes
        end

        def get_reader_title
          reader_title = (@properties[:node_name].presence || @properties[:name]).to_s.strip
          @humanized_changes[:content] = reader_trans("#{@operation}.reader_title", reader_title: reader_title)
        end

        def workflow_reader_run_destroy
          @properties[:node_name] = @properties[:name] if @properties.present? && @properties[:node_name].blank?
          @humanized_changes[:sub_contents] ||= []
          get_linkage_info(:delete, :reader)
          @humanized_changes[:sub_contents] = @humanized_changes[:content] + @humanized_changes[:sub_contents] if @humanized_changes[:content].is_a?(Array)
          reader_title = (@properties[:node_name].presence || @properties[:name]).to_s.strip
          @humanized_changes[:content] = reader_trans('destroy.reader_title', reader_title: reader_title.presence || I18n.t('none'))
          @humanized_changes
        end

        # Used when rendering filter lines so field headings and dotted paths can resolve labels (CO / TPCR / assets).
        def stash_reader_audit_evaluate_context_for_filters!
          ev_t = @changes[:evaluate_type]
          ev_t = nil if ev_t.is_a?(Array) && ev_t.compact.empty?
          ev_t = ev_t.presence || reader_audit_evaluate_type_from_node_properties
          ev_on = @changes[:evaluate_on]
          raw_type = ev_t.is_a?(Array) ? (ev_t[1] || ev_t[0]) : ev_t
          @reader_audit_evaluate_type = reader_audit_normalize_evaluate_type_str(raw_type)
          @reader_audit_evaluate_on = ev_on.is_a?(Array) ? (ev_on[1] || ev_on[0]) : ev_on
        end

        def append_reader_sort_and_object_lines
          ord = @changes.delete(:order_by)
          append_order_by_line(ord) if ord.present?
          srt = @changes.delete(:sort_by)
          append_sort_by_line(srt) if srt.present?
          rt = @changes.delete(:return_type)
          append_return_type_line(rt) if rt.present?
          return unless @changes.key?(:evaluate_on) || @changes.key?(:evaluate_type)

          ev_on = @changes.delete(:evaluate_on)
          ev_type = @changes.delete(:evaluate_type)
          ev_type = nil if ev_type.is_a?(Array) && ev_type.compact.empty?
          ev_type = ev_type.presence || reader_audit_evaluate_type_from_node_properties
          ev_type = ev_type.presence || @reader_audit_evaluate_type
          append_read_from_line(ev_on, ev_type)
        end

        def append_order_by_line(value)
          old_val, new_val = pair_values(value)
          return unless meaningful_change?(old_val, new_val) || (@operation == :create && new_val.present?)

          old_l = translate_reader_order(old_val)
          new_l = translate_reader_order(new_val)
          @humanized_changes[:sub_contents] << if @operation == :create
            reader_trans('node.sort_direction.create', value: new_l)
          else
            reader_trans('node.sort_direction.update', old_value: old_l.presence || I18n.t('none'), new_value: new_l)
          end
        end

        def append_sort_by_line(value)
          old_val, new_val = pair_values(value)
          return unless meaningful_change?(old_val, new_val) || (@operation == :create && new_val.present?)

          old_l = translate_reader_sort_by(old_val)
          new_l = translate_reader_sort_by(new_val)
          @humanized_changes[:sub_contents] << if @operation == :create
            reader_trans('node.sort_field.create', value: new_l)
          else
            reader_trans('node.sort_field.update', old_value: old_l.presence || I18n.t('none'), new_value: new_l)
          end
        end

        def append_return_type_line(value)
          old_val, new_val = pair_values(value)
          return unless meaningful_change?(old_val, new_val) || (@operation == :create && new_val.present?)

          old_l = translate_reader_return_type(old_val)
          new_l = translate_reader_return_type(new_val)
          return if new_l.blank? && old_l.blank?

          @humanized_changes[:sub_contents] << if @operation == :create
            reader_trans('node.return_type.create', value: new_l)
          else
            reader_trans('node.return_type.update', old_value: old_l.presence || I18n.t('none'), new_value: new_l)
          end
        end

        def append_read_from_line(evaluate_on, evaluate_type)
          evaluate_type = evaluate_type.presence || @reader_audit_evaluate_type
          old_on, new_on = pair_values(evaluate_on)
          old_type, new_type = reader_audit_pair_evaluate_types(evaluate_type)
          old_type = new_type = 'custom_objects' if old_type.blank? && new_type.blank? && reader_audit_inferred_custom_objects_read_from?(old_on, new_on)
          old_name = reader_object_display(old_on, old_type)
          new_name = reader_object_display(new_on, new_type)
          return unless meaningful_change?(old_name, new_name) || @operation == :create

          @humanized_changes[:sub_contents] << if @operation == :create
            reader_trans('node.object.create', object_name: new_name)
          else
            reader_trans('node.object.update', old_value: old_name.presence || I18n.t('none'), new_value: new_name)
          end
        end

        def append_reader_filter_lines
          filter_keys = @changes.keys.select { |k| k.to_s.match?(/\A\d+_/) }
          filter_keys.sort_by { |k| k.to_s.split('_', 2).first.to_i }.each do |key|
            data = @changes.delete(key)
            next unless data.is_a?(Hash)
            append_one_reader_filter(data.deep_symbolize_keys)
          end
        end

        def reader_filter_display_field_heading(field_name)
          field_name.to_s.strip
        end

        # Criteria (RHS): remove redundant "field." / ".field." in the dotted target when parent path repeats the field.
        # +field_name+ should be the filter API name (e.g. +locations+), not the humanized heading, so
        # lookup datasource labels on the RHS are not stripped.
        def reader_filter_criteria_for_audit(criteria_line, field_name)
          return criteria_line if criteria_line.blank? || field_name.blank?

          dotted = extract_reader_filter_criteria_dotted(criteria_line)
          return criteria_line if dotted.blank?

          cleaned = dedupe_reader_field_token_in_dotted_target(dotted, field_name)
          return criteria_line if cleaned == dotted

          criteria_line.to_s.sub(dotted, cleaned)
        end

        def dedupe_reader_field_token_in_dotted_target(target, field)
          fn = field.to_s.strip
          return target if fn.blank?

          t = target.to_s.dup
          t.sub!(/\A#{Regexp.escape(fn)}\./, '')
          t.gsub!(/\.#{Regexp.escape(fn)}\./, '.')
          t.squeeze('.').gsub(/\A\.+|\.+\z/, '')
        end

        def append_one_reader_filter(data)
          field_api = (data[:name] || data[:field_name]).to_s
          field = field_api
          field = reader_audit_filter_field_heading(field).presence || field
          old_op, new_op = reader_filter_extract_old_new(data[:operator])
          old_val, new_val = reader_filter_value_old_new_pair(data[:value])
          old_parent, new_parent = reader_filter_extract_old_new(data[:parent_value])
          old_lk, new_lk = reader_filter_extract_old_new(data[:lookup_type])
          old_nr, new_nr = reader_filter_dimension_pair(data[:nested_rules])
          old_nl, new_nl = reader_filter_dimension_pair(data[:nested_label])
          old_ft, new_ft = reader_filter_dimension_pair(data[:field_type])
          return if field.blank? && old_val.nil? && new_val.nil? && old_lk.nil? && new_lk.nil? &&
            reader_filter_nested_rules_blank?(old_nr) && reader_filter_nested_rules_blank?(new_nr)

          crit_opts_old = { lookup: old_lk, nested_rules: old_nr, nested_label: old_nl, field_type: old_ft, field_api: field_api }
          crit_opts_new = { lookup: new_lk, nested_rules: new_nr, nested_label: new_nl, field_type: new_ft, field_api: field_api }
          old_summary = build_reader_filter_criteria_line(old_op, old_val, old_parent, **crit_opts_old)
          new_summary = build_reader_filter_criteria_line(new_op, new_val, new_parent, **crit_opts_new)
          heading = reader_filter_display_field_heading(field)
          # Dedupe uses the API field name so lookup RHS segments (e.g. Title Case "Locations" from
          # lookup_type) are not mistaken for a redundant repeat of the LHS heading.
          new_criteria = reader_filter_criteria_for_audit(new_summary, field_api)
          old_criteria = reader_filter_criteria_for_audit(old_summary, field_api)

          if @operation == :create
            return if new_summary.blank?
            @humanized_changes[:sub_contents] << reader_trans('node.create.filter_added', field: heading, criteria: new_criteria)
            return
          end

          append_reader_filter_update_lines!(heading, {
            old_summary: old_summary, new_summary: new_summary, old_criteria: old_criteria, new_criteria: new_criteria,
            old_val: old_val, new_val: new_val, old_nr: old_nr, new_nr: new_nr
          })
        end

        def reader_filter_value_old_new_pair(val_field)
          if val_field.is_a?(Hash) && (val_field.with_indifferent_access.key?(:old) || val_field.with_indifferent_access.key?(:new))
            vh = val_field.with_indifferent_access
            [vh[:old], vh[:new]]
          elsif val_field.is_a?(Array)
            [val_field[0], val_field[1]]
          else
            [val_field, val_field]
          end
        end

        def append_reader_filter_update_lines!(heading, ctx)
          # Substantive RHS = value and/or nested rules only (not lookup_type alone — it often survives row clears).
          substantive_old = reader_filter_substantive_rhs?(ctx[:old_val], ctx[:old_nr])
          substantive_new = reader_filter_substantive_rhs?(ctx[:new_val], ctx[:new_nr])
          value_cleared = substantive_old && !substantive_new
          value_introduced = !substantive_old && substantive_new

          if value_cleared
            @humanized_changes[:sub_contents] << reader_trans('node.update.filter_removed', field: heading, criteria: ctx[:old_criteria])
          elsif value_introduced
            @humanized_changes[:sub_contents] << reader_trans('node.update.filter_added', field: heading, criteria: ctx[:new_criteria])
          elsif ctx[:old_summary].present? && ctx[:new_summary].blank?
            @humanized_changes[:sub_contents] << reader_trans('node.update.filter_removed', field: heading, criteria: ctx[:old_criteria])
          elsif ctx[:old_summary].blank? && ctx[:new_summary].present? && substantive_new
            @humanized_changes[:sub_contents] << reader_trans('node.update.filter_added', field: heading, criteria: ctx[:new_criteria])
          elsif ctx[:old_summary].present? && ctx[:new_summary].present? && ctx[:old_summary] != ctx[:new_summary]
            @humanized_changes[:sub_contents] << reader_trans('node.update.filter_updated', field: heading, old_criteria: ctx[:old_criteria], new_criteria: ctx[:new_criteria])
          end
        end

        # Old/new pair for operator, parent_value, lookup_type (array, {old/new}, or scalar duplicated).
        def reader_filter_extract_old_new(field)
          case field
          when nil
            [nil, nil]
          when Array
            [field[0], field[1]]
          when Hash
            reader_filter_extract_old_new_from_hash(field)
          else
            [field, field]
          end
        end

        def reader_filter_extract_old_new_from_hash(field)
          h = field.with_indifferent_access
          if h.key?(:old) || h.key?(:new)
            [h[:old], h[:new]]
          elsif h.key?('0') || h.key?(0) || h.key?(:'0')
            [h[0] || h['0'], h[1] || h['1']]
          else
            [field, field]
          end
        end

        def reader_filter_rhs_blank?(val)
          case val
          when nil
            true
          when Array
            val.flatten.compact.all? { |v| reader_filter_rhs_blank?(v) }
          when Hash
            reader_filter_rhs_blank?(val[:old]) && reader_filter_rhs_blank?(val[:new])
          else
            val.respond_to?(:blank?) ? val.blank? : val.nil?
          end
        end

        def reader_filter_substantive_rhs?(val, nested_rules = nil)
          !reader_filter_rhs_blank?(val) || !reader_filter_nested_rules_blank?(nested_rules)
        end

        def reader_filter_dimension_pair(raw)
          return [nil, nil] if raw.nil?
          if raw.is_a?(Hash) && (raw.key?(:old) || raw.key?(:new))
            h = raw.symbolize_keys
            return [h[:old], h[:new]]
          end
          if raw.is_a?(Array)
            # Hypertrail / reader payloads usually store nested_rules as one array of rule rows
            # (one hash per level). Do not treat that as [old, new] = [row0, row1] or we drop
            # deeper levels and never emit filter_updated for leaf-only changes.
            return [raw[0], raw[1]] if raw.size == 2 && reader_filter_nested_rules_parallel_snapshots?(raw)
            return [raw[0], raw[1]] if raw.size == 2 && reader_filter_scalar_dimension_pair?(raw)
            return [raw, raw]
          end
          [raw, raw]
        end

        # True when +ary+ is [old_snapshot, new_snapshot] and each snapshot is nil or an Array of rules.
        # False when both elements are single rule Hashes (two levels in one filter), etc.
        def reader_filter_nested_rules_parallel_snapshots?(ary)
          a, b = ary
          return false unless (a.nil? || a.is_a?(Array)) && (b.nil? || b.is_a?(Array))
          return false if a.is_a?(Hash) && b.is_a?(Hash) &&
            reader_filter_nested_rule_row_hash?(a) && reader_filter_nested_rule_row_hash?(b)
          true
        end

        def reader_filter_nested_rule_row_hash?(obj)
          return false unless obj.is_a?(Hash)
          k = obj.symbolize_keys.keys
          (k & %i[name column_name value]).any?
        end

        # Old/new pair encoded as two scalars (e.g. nested_label), not rule rows or snapshots.
        def reader_filter_scalar_dimension_pair?(ary)
          a, b = ary
          return false if a.is_a?(Hash) || b.is_a?(Hash) || a.is_a?(Array) || b.is_a?(Array)
          true
        end

        def reader_filter_nested_rules_blank?(nested_rules)
          return true if nested_rules.blank?
          Array(nested_rules).all? do |r|
            r.blank? || (r.is_a?(Hash) && r.symbolize_keys[:value].blank?)
          end
        end

        def co_dd_helper
          @co_dd_helper ||= CoDdLabelHelper.new
        end

        # Human-readable one-line criteria, e.g. "is service_request_fields.delivery_time" (dot path, no R-slot prefix).
        # Returns '' when there is no value/parent context so operator-only tails do not look like a real filter.
        def build_reader_filter_criteria_line(operator, value, parent, **criteria_opts)
          lookup = criteria_opts[:lookup]
          nested_rules = criteria_opts[:nested_rules]
          nested_label = criteria_opts[:nested_label]
          field_type = criteria_opts[:field_type]
          field_api = criteria_opts[:field_api]
          op = operator.to_s.tr('_', ' ').strip.presence
          parent_scope_key = extract_reader_filter_parent_scope_key(parent)
          base = reader_audit_filter_rhs_base(value, parent_scope_key: parent_scope_key, nested_rules: nested_rules,
            nested_label: nested_label, field_type: field_type, field_api: field_api, lookup_type: criteria_opts[:lookup])
          if lookup.present?
            lk_lbl = reader_audit_resolve_rhs_token(lookup.to_s, parent_scope_key: parent_scope_key)
            base = [lk_lbl, base].filter_map(&:presence).join('.') if lk_lbl.present?
          end
          parent_str = normalize_reader_filter_parent_string(parent)
          target = [parent_str, base].filter_map(&:presence).join('.')
          return '' if target.blank?

          parts = []
          parts << op if op.present?
          parts << target
          parts.join(' ').strip
        end

        def reader_audit_filter_rhs_base(value, parent_scope_key:, nested_rules:, nested_label:, field_type:, field_api:, lookup_type: nil)
          # Central / Hypertrail often sends pre-resolved nested labels as an array (e.g. Hardware, Computer, Mac).
          # Run this before dd_value: category rows hit nested_category_row? and Array#to_s would break picklist resolution.
          if value.is_a?(Array)
            parts = value.flatten.compact.map { |v| reader_audit_stringify_filter_rhs(v, parent_scope_key: parent_scope_key) }.reject(&:blank?)
            return reader_audit_format_nested_path_labels(parts.join(', ')) if parts.any?
          end
          if reader_audit_nested_category_row?(field_type, field_api, nested_rules)
            lbl = reader_audit_resolve_nested_category_labels(field_api, value, nested_rules, field_type, nested_label, lookup_type: lookup_type)
            return lbl if lbl.present?
          end
          reader_audit_stringify_filter_rhs(value, parent_scope_key: parent_scope_key)
        end

        def reader_audit_nested_category_row?(field_type, field_api, nested_rules)
          return true if nested_rules.present? && !reader_filter_nested_rules_blank?(nested_rules)
          ft = field_type.to_s
          return true if ft.include?('nested') || ft.include?('category') || ft == 'default_category'
          field_api.to_s == 'category'
        end

        # Datasource read-from rows (user/group/location/… lookup) also carry nested_rules for multilevel
        # path; that must not use TPCR *category* dd_value. Prefer the pre-resolved path from central.
        def reader_audit_prefer_central_nested_label_for_lookup_datasource?(
          field_type, field_api, nested_label, lookup_type
        )
          return false if nested_label.blank?

          lk = lookup_type.to_s.strip
          return true if lk.present? && reader_audit_workflow_lookup_datasource_name?(lk)

          reader_audit_lookup_datasource_field_type?(field_type) && !field_api.to_s.in?(%w[category default_category])
        end

        def reader_audit_workflow_lookup_datasource_name?(name)
          return false if name.blank?

          Itil::WorkflowConditionCentralMethods::LOOKUP_FIELDS.include?(name.to_sym)
        end

        def reader_audit_lookup_datasource_field_type?(field_type)
          ft = field_type.to_s
          return false if ft.blank?

          return true if ft.include?('lookup') # e.g. custom_lookup, custom_multi_lookup, custom_lookup_bigint
          return true if Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(ft)

          false
        end

        def reader_audit_resolve_nested_category_labels(field_api, root_value, nested_rules, field_type, nested_label, lookup_type: nil)
          if reader_audit_prefer_central_nested_label_for_lookup_datasource?(
            field_type, field_api, nested_label, lookup_type
          )
            return reader_audit_format_nested_path_labels(nested_label)
          end
          eval_type = reader_audit_normalize_evaluate_type_str(@reader_audit_evaluate_type)
          out = reader_audit_try_co_category_labels(field_api, root_value, nested_rules, eval_type)
          out = reader_audit_try_tpcr_category_labels(field_api, root_value, nested_rules, field_type, eval_type) if out.blank?
          out = nested_label if out.blank?
          reader_audit_format_nested_path_labels(out)
        rescue StandardError
          reader_audit_format_nested_path_labels(nested_label)
        end

        def reader_audit_try_co_category_labels(field_api, root_value, nested_rules, eval_type)
          return nil unless eval_type == 'custom_objects' && field_api.present?

          reader_audit_resolve_co_category_labels(field_api, root_value, nested_rules)
        end

        def reader_audit_try_tpcr_category_labels(field_api, root_value, nested_rules, field_type, eval_type)
          return nil if reader_audit_lookup_datasource_field_type?(field_type)

          return nil unless %w[ticket problem change release].include?(eval_type) &&
            (field_api.to_s == 'category' || reader_audit_nested_category_row?(field_type, field_api, nested_rules))

          reader_audit_resolve_tpcr_category_labels(eval_type, root_value, nested_rules)
        end

        # dd_value joins nested levels with ',' (no space); central payloads may use the same. Normalize to "a, b, c".
        def reader_audit_format_nested_path_labels(str)
          s = str.to_s.strip
          return nil if s.empty?
          s.split(/\s*,\s*/).map(&:strip).reject(&:blank?).join(', ')
        end

        def reader_audit_resolve_co_category_labels(field_api, root_value, nested_rules)
          bo = reader_audit_resolve_business_object(@reader_audit_evaluate_on)
          return nil unless bo
          lego_field = reader_audit_co_find_root_nested_field(bo, field_api)
          return nil if lego_field&.field_options.blank?
          opts = lego_field.field_options
          source_id = opts['source_id'].to_i
          field_id = opts['field_id'].to_i
          mod = Itil::BusinessObject::BoConstants::DD_SOURCE_NAME_BY_ID[source_id]
          return nil unless mod && field_id.positive?
          catalog_item_id = opts['catalog_item_id']&.to_i
          catalog_item_id = nil unless catalog_item_id&.positive?
          new_fields = reader_audit_build_dd_nested_field_map(field_api, root_value, nested_rules)
          return nil if new_fields.empty?
          fn = field_api.to_s
          h = co_dd_helper.dd_value(mod, field_id, new_fields, fn, 0, catalog_item_id)
          h && h[:"#{fn}_value"].presence
        end

        def reader_audit_resolve_tpcr_category_labels(mod_str, root_value, nested_rules)
          mod_sym = mod_str.to_sym
          cf = Account.current&.safe_send("#{mod_sym}_fields")&.category_field
          return nil unless cf
          field_id = cf.id
          new_fields = reader_audit_build_dd_nested_field_map('category', root_value, nested_rules)
          return nil if new_fields.empty?
          h = co_dd_helper.dd_value(mod_sym, field_id, new_fields, 'category', 0, nil)
          h && h[:category_value].presence
        end

        def reader_audit_build_dd_nested_field_map(field_api, root_value, nested_rules)
          new_fields = {}
          fn = field_api.to_s
          new_fields[:"#{fn}_value"] = root_value.to_s if root_value.present?
          Array(nested_rules).each do |rule|
            next unless rule.is_a?(Hash)
            r = rule.symbolize_keys
            nm = (r[:name] || r[:column_name]).to_s
            next if nm.blank?
            new_fields[:"#{nm}_value"] = r[:value].to_s if r[:value].present?
          end
          new_fields
        end

        def reader_audit_co_find_root_nested_field(business_object, field_api)
          names = [field_api.to_s]
          names << 'default_category' if field_api.to_s == 'category'
          names.uniq.lazy.filter_map do |name|
            top = business_object.lego_fields.to_a.find { |fld| fld.name.to_s == name }
            next top if top

            business_object.lego_fields.to_a.find do |fld|
              Array(fld.try(:fields)).any? { |c| c.name.to_s == name }
            end
          end.first
        end

        # First segment when it is a known FS scope (ticket_fields, service_request_fields, …).
        def extract_reader_filter_parent_scope_key(parent)
          raw = parent.is_a?(Array) ? parent.compact.first : parent
          return nil if raw.blank?

          first = raw.to_s.split('.').first.to_s.strip
          return first if READER_FILTER_PARENT_SCOPE_KEYS.include?(first)

          nil
        end

        def normalize_reader_filter_parent_string(parent)
          raw = parent.is_a?(Array) ? parent.compact.map(&:to_s).reject(&:blank?).join('.') : parent.to_s
          s = raw.gsub(/\s*›\s*/, '.').squeeze('.')
          segments = s.split('.').reject(&:blank?)
          return '' if segments.empty?

          reader_audit_contextual_path_labels(segments).join('.')
        end

        # Walks dotted parent paths: scope keys → module labels; following segments → field labels for that module.
        def reader_audit_contextual_path_labels(segments)
          scope_ctx = nil
          idx = -1
          segments.filter_map do |raw_seg|
            idx += 1
            seg = raw_seg.to_s.strip
            if seg.blank? || seg.match?(/\A\s*R\d+/i) || seg.include?(' - ')
              scope_ctx = nil
              seg
            elsif READER_FILTER_PARENT_SCOPE_KEYS.include?(seg)
              prev_seg = idx.positive? ? segments[idx - 1].to_s.strip : ''
              # Same scope token twice in a row only (central payload noise). Do not drop ticket_fields… after unrelated segments.
              next nil if prev_seg.present? && seg == prev_seg && READER_FILTER_PARENT_SCOPE_KEYS.include?(prev_seg)

              scope_ctx = seg
              reader_audit_scope_key_display_label(seg)
            else
              lbl = if scope_ctx.present?
                reader_audit_field_label_under_parent_scope(scope_ctx, seg)
              else
                reader_audit_filter_field_heading(seg)
              end
              lbl.presence || (reader_audit_field_like_api_token?(seg) ? reader_audit_pretty_token(seg) : seg)
            end
          end
        end

        def reader_audit_scope_key_display_label(scope_key)
          fs = Itil::WorkflowConditionCentralMethods::FS_OBJECTS_MODULE_MAPPING
          sym = scope_key.to_sym
          return fs[sym] if fs.key?(sym)

          return I18n.t('va.workflow.sr_fields', default: 'Service request fields') if sym == :service_request_fields

          return I18n.t('va.workflow.requested_for_fields', default: 'Requested For Fields') if sym == :requested_for_fields

          scope_key.to_s.tr('_', ' ').strip.titleize
        end

        def reader_audit_module_for_parent_scope(scope_key)
          case scope_key.to_s
          when 'ticket_fields' then :ticket
          when 'change_fields' then :change
          when 'problem_fields' then :problem
          when 'release_fields' then :release
          when 'requester_fields', 'requested_for_fields' then :requester
          else nil
          end
        end

        # Field token under ticket_fields / change_fields / … (RHS like group_id → Group).
        def reader_audit_field_label_under_parent_scope(scope_key, field_api)
          sk = scope_key.to_s
          return reader_audit_requester_scope_field_label(field_api) if sk.in?(%w[requester_fields requested_for_fields])
          lbl = reader_audit_module_scoped_field_label(sk, field_api)
          return lbl if lbl.present?
          return reader_audit_service_request_field_token_label(field_api) if sk == 'service_request_fields'

          reader_audit_filter_field_heading(field_api).presence || reader_audit_pretty_token(field_api)
        rescue StandardError
          ''
        end

        def reader_audit_requester_scope_field_label(field_api)
          rf = Account.current&.contact_form&.public_contact_fields_from_cache&.detect { |f| f.name.to_s == field_api.to_s }
          return rf.label.to_s if rf&.respond_to?(:label)

          reader_audit_filter_field_heading(field_api).presence || reader_audit_pretty_token(field_api)
        end

        def reader_audit_module_scoped_field_label(scope_key_str, field_api)
          mod = reader_audit_module_for_parent_scope(scope_key_str)
          return nil if mod.blank?

          fd = reader_audit_find_module_field(mod, field_api)
          return fd.label.to_s if fd&.respond_to?(:label)
          if field_api.to_s.in?(%w[category default_category])
            cf = Account.current&.safe_send("#{mod}_fields")&.category_field
            return cf.label.to_s if cf.respond_to?(:label)
          end
          reader_audit_common_filter_fallback_label(field_api)
        end

        def reader_audit_service_request_field_token_label(field_api)
          case field_api.to_s
          when 'requested_catalog_items'
            I18n.t('ticket.requested_items', default: field_api.to_s)
          else
            reader_audit_filter_field_heading(field_api).presence ||
              (reader_audit_field_like_api_token?(field_api) ? reader_audit_pretty_token(field_api) : field_api.to_s)
          end
        end

        def reader_audit_filter_field_heading(field_api)
          return '' if field_api.blank?
          override = reader_audit_custom_object_field_heading_override(field_api)
          return override if override.present?

          eval_type = reader_audit_normalize_evaluate_type_str(@reader_audit_evaluate_type)
          eon = @reader_audit_evaluate_on
          lbl = reader_audit_filter_heading_for_evaluate_type(eval_type, eon, field_api)
          return lbl if lbl.present?

          reader_audit_field_like_api_token?(field_api) ? reader_audit_pretty_token(field_api) : field_api.to_s
        rescue StandardError
          reader_audit_field_like_api_token?(field_api) ? reader_audit_pretty_token(field_api) : field_api.to_s
        end

        def reader_audit_filter_heading_for_evaluate_type(eval_type, eon, field_api)
          case eval_type
          when 'custom_objects', 'custom_object'
            reader_audit_filter_heading_custom_object(eon, field_api)
          when 'ticket', 'problem', 'change', 'release'
            reader_audit_filter_heading_tpcr_module(eval_type, field_api)
          when 'assets'
            reader_audit_filter_heading_assets(field_api)
          when 'inventory_assets', 'inventory_devices', 'inventory_resources'
            reader_audit_inventory_field_fallback_label(field_api)
          else
            nil
          end
        end

        def reader_audit_filter_heading_custom_object(eon, field_api)
          bo = reader_audit_resolve_business_object(eon)
          unless bo
            return reader_audit_field_like_api_token?(field_api) ? reader_audit_pretty_token(field_api) : field_api.to_s
          end
          lbl = reader_audit_co_lego_field_label(bo, field_api)
          return lbl if lbl.present?
          return reader_audit_co_lego_field_label(bo, 'default_category') if field_api.to_s == 'category'

          nil
        end

        def reader_audit_filter_heading_tpcr_module(eval_type, field_api)
          fd = reader_audit_find_module_field(eval_type.to_sym, field_api)
          return fd.label.to_s if fd&.respond_to?(:label)
          if field_api.to_s.in?(%w[category default_category])
            cf = Account.current&.safe_send("#{eval_type}_fields")&.category_field
            return cf.label.to_s if cf.respond_to?(:label)
          end
          reader_audit_common_filter_fallback_label(field_api)
        end

        def reader_audit_filter_heading_assets(field_api)
          fd = Account.current&.ci_type_fields&.find_by(name: field_api.to_s)
          return fd.label.to_s if fd.present?

          reader_audit_asset_field_fallback_label(field_api)
        end

        # CO system fields: UI/lego may label bo_display_id as "Bo Display Id"; audits should match product copy (Record Id).
        def reader_audit_custom_object_field_heading_override(field_api)
          eval_type = reader_audit_normalize_evaluate_type_str(@reader_audit_evaluate_type)
          return nil unless eval_type.to_s.in?(%w[custom_objects custom_object])

          case field_api.to_s
          when 'bo_display_id'
            reader_trans('field_labels.record_id')
          else
            nil
          end
        end

        # Same scope as workflow UI dropdown (Va::WfAutomationDefinition#business_objects): workspace COs first, then account.
        def reader_audit_resolve_business_object(eon)
          return nil if eon.blank?

          acc = Account.current
          return nil unless acc

          id_val = reader_audit_bo_id_candidate(eon)
          api_val = eon.to_s.strip

          find_in = lambda do |rel|
            next nil unless rel
            if id_val.present?
              r = rel.find_by(id: id_val)
              return r if r.present?
            end
            rel.find_by(id: api_val).presence || rel.find_by(api_name: api_val)
          end

          ws = Workspace.current
          find_in.call(ws&.business_objects).presence ||
            find_in.call(acc.business_objects).presence ||
            (id_val ? Itil::BusinessObject.find_by(account_id: acc.id, id: id_val) : nil) ||
            (id_val ? acc.business_objects.find_by(lego_entity_id: id_val) : nil)
        end

        def reader_audit_bo_id_candidate(eon)
          return eon.to_i if eon.is_a?(Numeric)

          s = eon.to_s.strip
          return s.to_i if s.match?(READ_AUDIT_DIGITS_ONLY_STRING_PATTERN)

          nil
        end

        # Includes nested section fields (LegoEntityField tree). Matches name, api_name/hint (Lego aliases).
        def reader_audit_co_lego_field_label(business_object, field_api)
          name = field_api.to_s
          stack = business_object.lego_fields.to_a
          while (lego_field = stack.shift)
            disp = reader_audit_co_lego_field_display_for_match(lego_field, name)
            return disp if disp
            nested = lego_field.try(:fields).presence || lego_field.try(:nested_fields).presence
            stack.concat(Array(nested)) if nested.present?
          end
          nil
        end

        def reader_audit_co_lego_field_display_for_match(lego_field, name)
          return nil unless lego_field_matches_api?(lego_field, name)

          return lego_field.label.to_s if lego_field.respond_to?(:label) && lego_field.label.present?
          return lego_field.title.to_s if lego_field.respond_to?(:title) && lego_field.title.present?
          return lego_field.name.to_s if lego_field.respond_to?(:name) && lego_field.name.present?

          nil
        end

        def lego_field_matches_api?(lego_field, name)
          return true if lego_field.name.to_s == name
          return true if lego_field.respond_to?(:api_name) && lego_field.api_name.present? && lego_field.api_name.to_s == name
          return true if lego_field.respond_to?(:hint) && lego_field.hint.present? && lego_field.hint.to_s == name
          false
        end

        # Prefer DB field row; also match multiselect virtual columns (prefered_ff_col / column_name).
        # Workflow reader payloads often use IM api_name tokens (e.g. major_incident_type_1776409023);
        # ticket_fields_from_cache rows may use `name` without the numeric suffix or store im_api_name in field_options.
        def reader_audit_find_module_field(mod_sym, field_api)
          acc = Account.current
          return nil unless acc

          api = field_api.to_s
          fields = acc.safe_send("#{mod_sym}_fields_from_cache")
          return nil unless fields

          reader_audit_resolve_module_field_from_list(fields, api, mod_sym)
        rescue StandardError
          nil
        end

        def reader_audit_resolve_module_field_from_list(fields, api, mod_sym)
          fd = fields.detect { |f| f.name.to_s == api }
          return fd if fd

          col = Itil::MultiselectMethods::MS_MODULE_COL[mod_sym.to_s]
          if col.present?
            fd = fields.detect { |f| f.safe_send(col).to_s == api }
            return fd if fd
          end

          fd = fields.detect { |f| reader_audit_module_field_options_api_matches?(f, api) }
          return fd if fd

          # Strip trailing _123… suffix (account / IM disambiguation) and retry against `name`.
          if api.match?(/_[0-9]{4,}\z/)
            stub = api.sub(/_[0-9]+\z/, '')
            fd = fields.detect { |f| f.name.to_s == stub }
            return fd if fd
            fd = fields.detect { |f| reader_audit_module_field_options_api_matches?(f, stub) }
            return fd if fd
          end

          nil
        end

        def reader_audit_module_field_options_api_matches?(field, api)
          return false if api.blank?
          opts = field.try(:field_options)
          return false unless opts.is_a?(Hash)

          h = opts.with_indifferent_access
          h[:im_api_name].to_s == api
        rescue StandardError
          false
        end

        # Same keys as Va::WfAutomationDefinition#reader_common_filters (workflow reader UI).
        def reader_audit_common_filter_fallback_label(field_api)
          return unless respond_to?(:reader_common_filters, true)

          h = reader_common_filters
          h[field_api.to_sym] || h[field_api.to_s]
        rescue StandardError
          nil
        end

        def reader_audit_asset_field_fallback_label(field_api)
          key = {
            'name' => 'cmdb.items.new.asset_name',
            'display_id' => 'cmdb.items.new.display_id',
            'asset_tag' => 'cmdb.items.new.asset_tag',
            'user_id' => 'cmdb.items.new.used_by',
            'agent_id' => 'cmdb.items.new.managed_by',
            'group_id' => 'cmdb.items.new.group',
            'department_id' => (Account.current&.msp_enabled? ? 'cmdb.items.new.department_msp' : 'cmdb.items.new.department'),
            'location_id' => 'cmdb.items.new.location',
            'impact' => 'cmdb.items.new.impact',
            'ci_type_id' => 'cmdb.items.new.ci_assets',
            'end_of_life' => 'ci_type_fields.default_end_of_life'
          }[field_api.to_s]
          return I18n.t(key) if key.present?

          nil
        end

        def reader_audit_inventory_field_fallback_label(field_api)
          reader_audit_pretty_token(field_api)
        end

        def reader_audit_pretty_token(field_api)
          field_api.to_s.tr('_', ' ').strip.titleize
        end

        # Avoid turning free-text RHS values (e.g. search strings) into Title Case.
        def reader_audit_field_like_api_token?(str)
          t = str.to_s.strip
          return false if t.blank? || t.include?(' ') || t.match?(READ_AUDIT_DIGITS_ONLY_STRING_PATTERN)
          return false if t.include?('::')

          t.match?(/\A[a-z][a-z0-9_]*\z/i)
        end

        def reader_audit_stringify_filter_rhs(value, parent_scope_key: nil)
          case value
          when Array
            value.flatten.compact.map { |v| reader_audit_stringify_filter_rhs(v, parent_scope_key: parent_scope_key) }.reject(&:blank?).join(', ')
          when Hash
            reader_audit_stringify_filter_rhs(value[:new] || value[:old], parent_scope_key: parent_scope_key)
          else
            raw_s = value.to_s
            str = reader_audit_stringify_scalar_rhs(raw_s, parent_scope_key: parent_scope_key)
            if str.blank? && parent_scope_key.present? && raw_s.strip == parent_scope_key.to_s.strip
              ''
            else
              str.presence || raw_s
            end
          end
        end

        # RHS operand: single token, or full dotted path when the payload puts scope.field… entirely in `value` (no parent).
        def reader_audit_stringify_scalar_rhs(raw, parent_scope_key: nil)
          s = raw.to_s.strip
          return s if s.blank?

          psk = parent_scope_key.to_s.strip
          # Parent path already establishes this scope; central may repeat the scope token in `value` alone.
          return '' if psk.present? && s == psk

          if s.include?('.')
            segments = s.split('.').map(&:strip).reject(&:blank?)
            return reader_audit_contextual_path_labels(segments).join('.') if segments.many? && READER_FILTER_PARENT_SCOPE_KEYS.include?(segments.first)
          end

          reader_audit_resolve_rhs_token(s, parent_scope_key: parent_scope_key)
        end

        def reader_audit_resolve_rhs_token(token, parent_scope_key: nil)
          seg = token.to_s.strip
          return seg if seg.blank?

          psk = parent_scope_key.to_s.strip
          return '' if psk.present? && seg == psk

          if parent_scope_key.present?
            lbl = reader_audit_field_label_under_parent_scope(parent_scope_key, seg)
            return lbl if lbl.present?
          end

          lbl = reader_audit_filter_field_heading(seg)
          return lbl if lbl.present?

          fs = Itil::WorkflowConditionCentralMethods::FS_OBJECTS_MODULE_MAPPING
          sym = seg.to_sym
          return fs[sym] if fs.key?(sym)

          return I18n.t('va.workflow.sr_fields', default: 'Service request fields') if sym == :service_request_fields

          return I18n.t('va.workflow.requested_for_fields', default: 'Requested For Fields') if sym == :requested_for_fields

          reader_audit_field_like_api_token?(seg) ? reader_audit_pretty_token(seg) : seg
        end

        def extract_reader_filter_criteria_dotted(criteria_line)
          s = criteria_line.to_s.strip
          return '' if s.blank?
          sp = s.index(' ')
          return s if sp.nil?
          s[(sp + 1)..].strip
        end

        # Hypertrail model_changes often use { old: x, new: y }; flat arrays use [before, after].
        # Scalars (e.g. integer 2) can appear when Hypertrail collapses a single-valued diff.
        def pair_values(value)
          return [nil, nil] if value.nil?
          return [value[0], value[1]] if value.is_a?(Array)
          return pair_values_from_hash(value) if value.is_a?(Hash)

          [nil, value]
        end

        def pair_values_from_hash(value)
          h = value.with_indifferent_access
          if h.key?(:old) || h.key?(:new)
            [h[:old], h[:new]]
          elsif h.key?('0') || h.key?(:'0') || h.key?(0)
            [h[0] || h['0'], h[1] || h['1']]
          else
            [nil, value]
          end
        end

        def meaningful_change?(old_val, new_val)
          old_val != new_val && !(old_val.blank? && new_val.blank?)
        end

        def translate_reader_order(val)
          return '' if val.blank?
          reader_trans("order_by.#{val.to_s.upcase}", default: val.to_s)
        end

        def translate_reader_sort_by(val)
          return '' if val.blank?
          s = val.to_s
          segment = READER_SORT_BY_I18N_KEY[s] || s
          reader_trans("sort_by.#{segment}", default: reader_audit_pretty_token(s))
        end

        def translate_reader_return_type(val)
          return '' if val.blank?
          i = val.to_i
          return reader_trans('return_type_labels.all') if i == Va::ReaderNode::RETURN_TYPE_BY_NAME['ALL'] || val.to_s.casecmp('ALL').zero?
          return reader_trans('return_type_labels.any') if i == Va::ReaderNode::RETURN_TYPE_BY_NAME['ANY'] || val.to_s.casecmp('ANY').zero?
          name_key = READER_RETURN_TYPE_NAMES[val] || READER_RETURN_TYPE_NAMES[val.to_i] || val.to_s.downcase
          reader_trans("return_type_labels.#{name_key}", default: val.to_s.humanize)
        end

        def reader_audit_pair_evaluate_types(evaluate_type_raw)
          return [nil, nil] if evaluate_type_raw.nil?

          old_t, new_t = if evaluate_type_raw.is_a?(Array)
            [evaluate_type_raw[0], evaluate_type_raw[1]]
          elsif evaluate_type_raw.is_a?(Hash)
            h = evaluate_type_raw.with_indifferent_access
            if h.key?(:old) || h.key?(:new)
              [h[:old], h[:new]]
            else
              [nil, nil]
            end
          else
            [evaluate_type_raw, evaluate_type_raw]
          end

          old_t = reader_audit_normalize_evaluate_type_str(old_t)
          new_t = reader_audit_normalize_evaluate_type_str(new_t)
          old_t = old_t.presence || new_t
          new_t = new_t.presence || old_t
          [old_t, new_t]
        end

        def reader_audit_normalize_evaluate_type_str(val)
          val.present? ? val.to_s.strip.downcase : val
        end

        def reader_audit_evaluate_type_from_node_properties
          return nil unless @properties.is_a?(Hash)

          h = @properties.with_indifferent_access
          data = h[:data]
          parsed =
            case data
            when Hash
              data.with_indifferent_access
            when String
              begin
                o = JSON.parse(data)
                o.is_a?(Hash) ? o.with_indifferent_access : nil
              rescue StandardError
                nil
              end
            else
              nil
            end
          t = parsed && (parsed[:evaluate_type].presence || parsed['evaluate_type'])
          return t if t.present?

          h[:evaluate_type].presence ||
            h.dig(:node_data, :evaluate_type) ||
            h.dig(:snapshot, :data, :evaluate_type)
        end

        def reader_audit_inferred_custom_objects_read_from?(old_on, new_on)
          check_bo = lambda do |v|
            next false if v.blank?

            s = v.to_s.strip
            next false unless s.match?(READ_AUDIT_DIGITS_ONLY_STRING_PATTERN)

            reader_audit_resolve_business_object(v).present?
          end

          if old_on.present? && new_on.present?
            check_bo.call(old_on) && check_bo.call(new_on)
          else
            check_bo.call(old_on) || check_bo.call(new_on)
          end
        end

        def reader_object_display(evaluate_on, evaluate_type)
          t = reader_audit_normalize_evaluate_type_str(evaluate_type)
          case t
          when 'custom_objects', 'custom_object'
            reader_audit_custom_object_read_from_label(evaluate_on)
          when 'assets', 'inventory_assets', 'inventory_devices', 'inventory_resources'
            I18n.t("audit_log.workflow.reader.object_types.#{t}", default: t.humanize)
          else
            [t.presence, evaluate_on.presence].compact.join(' — ')
          end
        end

        def reader_audit_custom_object_read_from_label(evaluate_on)
          return '' if evaluate_on.blank?

          s = evaluate_on.to_s.strip
          return s if s.present? && !s.match?(READ_AUDIT_DIGITS_ONLY_STRING_PATTERN)

          bo = reader_audit_resolve_business_object(evaluate_on)
          bo ||= reader_audit_resolve_business_object_by_lego_entity_id(evaluate_on)

          label = co_reader_audit_business_object_display_label(bo) if bo
          return label if label.present?

          evaluate_on.to_s
        end

        def reader_audit_resolve_business_object_by_lego_entity_id(eon)
          return nil unless Account.current && eon.to_s.match?(READ_AUDIT_DIGITS_ONLY_STRING_PATTERN)

          Account.current.business_objects.find_by(lego_entity_id: eon.to_i)
        end

        def co_reader_audit_business_object_display_label(business_object)
          return nil unless business_object

          t = business_object.try(:title).to_s.strip
          t = business_object.read_attribute(:title).to_s.strip if t.blank? && business_object.respond_to?(:read_attribute)
          return t if t.present?

          api = business_object.try(:api_name).to_s.strip
          api = business_object.read_attribute(:api_name).to_s.strip if api.blank? && business_object.respond_to?(:read_attribute)
          return reader_audit_pretty_token(api) if api.present?

          lego_id = business_object.try(:lego_entity_id)
          lego_id = business_object.read_attribute(:lego_entity_id) if lego_id.blank? && business_object.respond_to?(:read_attribute)
          if lego_id.present?
            begin
              le = Lego::LegoEntity.find(lego_id)
              nm = [le.try(:title), le.try(:name)].compact.map { |x| x.to_s.strip }.find(&:present?)
              return nm if nm.present?
            rescue StandardError
              nil
            end
          end

          nil
        end
        # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Cop/CopDisableFinder
      end
    end
  end
end
