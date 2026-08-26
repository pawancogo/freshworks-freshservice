# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Concerns
      # Synchronous apply of +checklist_template_mappings+ embedded in catalog item IM import payloads.
      # Resolves checklist templates and condition +im_ref+ values, then POSTs to task-service.
      # Raises when dependencies are not resolvable so the config-set item fails loudly instead of
      # silently writing blank template ids / nil condition values to task-service.
      module EmbeddedChecklistTemplateMappingsImport
        extend ActiveSupport::Concern

        IM = InstanceManagement::InternalInstanceConfig::Constants

        private

        def apply_embedded_checklist_template_mappings_import!(item, embedded_mappings)
          return unless Account.current.esm_agent_checklist?
          return if embedded_mappings.nil?

          rows = normalize_embedded_mappings_array(embedded_mappings)
          workspace_api_name = Workspace.current&.api_name

          creates = []
          idx = 0
          rows_count = rows.length
          while idx < rows_count
            row = rows[idx].stringify_keys
            template_api = row['checklist_template_api_name'].to_s.presence
            if template_api.blank?
              idx += 1
              next
            end

            template_id = resolve(
              IM::CHECKLIST_TEMPLATE_MODULE_CONFIG,
              template_api,
              workspace_api_name: workspace_api_name
            )

            if template_id.blank?
              raise "embedded_checklist_template_mappings: ChecklistTemplateConfiguration not resolvable for " \
                "api_name=#{template_api.inspect} (catalog_item id=#{item.id} display_id=#{item.display_id})."
            end

            creates << build_cltm_create_param(row, template_id, item.id, workspace_api_name, idx)
            idx += 1
          end

          ops = creates + build_cltm_destroys_for_missing_mappings(item, creates)
          return if ops.empty?

          svc = TaskManagement::Service.new(
            action: :checklist_template_mappings,
            workspace_id: item.workspace_id,
            checklist_template_mappings: ops
          ).call

          return if svc.success?

          raise InstanceManagement::Exceptions::ImportValidationException.new(
            "embedded_checklist_template_mappings: task-service rejected sync — #{svc.error_message}"
          )
        end

        def normalize_embedded_mappings_array(embedded_mappings)
          return [] if embedded_mappings.blank?

          if embedded_mappings.is_a?(Array)
            embedded_mappings
          else
            [embedded_mappings]
          end
        end

        def build_cltm_create_param(row, checklist_template_id, checklistable_id, workspace_api_name, row_index)
          h = {
            'checklist_template_id' => checklist_template_id,
            'checklistable_type' => 'catalog_item',
            'checklistable_id' => checklistable_id,
            'mapping_type' => row['mapping_type'] || 'dynamic'
          }
          h['position'] = row['position'] if row['position'].present?

          if row['conditions'].present?
            cond = JSON.parse(row['conditions'].is_a?(String) ? row['conditions'] : row['conditions'].to_json)
            cltm_resolve_embedded_conditions!(cond, workspace_api_name, row_index)
            h['conditions'] = cond
          end

          h
        end

        # Match on +checklist_template_id+ alone — every row on a catalog item shares
        # +(checklistable_type, checklistable_id)+, which is task-service's +mapping_uniqueness+
        # key. Fetch failure raises ImportValidationException so deletes are never silently skipped.
        def build_cltm_destroys_for_missing_mappings(item, creates)
          existing_rows = fetch_existing_cltm_rows(item)
          return [] if existing_rows.empty?

          kept_template_ids = creates.map { |c| c['checklist_template_id'].to_s }.to_set
          existing_rows.filter_map { |raw| cltm_destroy_op_for_missing(raw, kept_template_ids) }
        end

        def fetch_existing_cltm_rows(item)
          existing = TaskManagement::Service.fetch_checklist_template_mappings(
            workspace_id: item.workspace_id,
            checklistable_type: 'catalog_item',
            checklistable_id: item.id
          )
          Array(existing&.stringify_keys&.dig('checklist_template_mappings'))
        rescue TaskManagement::Service::ChecklistMappingsError => e
          raise InstanceManagement::Exceptions::ImportValidationException.new(
            "embedded_checklist_template_mappings: could not fetch existing mappings for " \
            "catalog_item id=#{item.id} display_id=#{item.display_id} — #{e.message}"
          )
        end

        def cltm_destroy_op_for_missing(raw, kept_template_ids)
          return unless raw.is_a?(Hash)

          row = raw.stringify_keys
          display_id = row['id'].to_s.presence
          template_id = row['checklist_template_id'].to_s.presence
          return if display_id.blank? || template_id.blank?
          return if kept_template_ids.include?(template_id)

          { 'id' => display_id, '_destroy' => true, 'checklistable_type' => 'catalog_item' }
        end

        def cltm_resolve_embedded_conditions!(conditions, default_workspace_api_name, row_index)
          return unless conditions.is_a?(Hash)

          %w[all any].each do |k|
            arr = conditions[k]
            next unless arr.is_a?(Array)

            arr.each do |rule|
              next unless rule.is_a?(Hash)

              cltm_resolve_one_mapping_condition!(rule, default_workspace_api_name, row_index)
            end
          end
        end

        def cltm_resolve_one_mapping_condition!(rule, default_workspace_api_name, row_index)
          op = rule['operator'].to_s
          return if Catalog::ItemTransformer::OPERATORS_WITHOUT_IM_REF_VALUE.include?(op)

          raw_fname = rule['name'].to_s
          return if raw_fname.blank?

          fname, name_marked = ::InstanceManagement::Utils.test_resolve_static_field(raw_fname)
          rule['name'] = fname if name_marked

          mod = Catalog::ItemTransformer.im_lookup_key_and_module_for_requester_rule(fname).last
          if mod.present?
            rule['value'] = cltm_resolve_condition_value(rule['value'], mod, default_workspace_api_name, row_index, fname)
            return
          end

          return if name_marked

          cltm_resolve_custom_user_field_name!(rule, fname)
        end

        def cltm_resolve_custom_user_field_name!(rule, api_name)
          resolved_id = resolve(:UserFieldConfiguration, api_name)
          return false if resolved_id.blank?

          field = cltm_custom_user_field_by_id(resolved_id)
          return false if field.blank?

          rule['name'] = field.name
          true
        end

        def cltm_custom_user_field_by_id(id)
          (@cltm_custom_user_field_by_id ||= Account.current.all_contact_fields.index_by(&:id))[id]
        end

        def cltm_resolve_condition_value(val, default_mod, default_workspace_api_name, row_index, field_name)
          if val.is_a?(Array)
            val.map { |value| cltm_resolve_single_condition_atom(value, default_mod, default_workspace_api_name, row_index, field_name) }
          else
            cltm_resolve_single_condition_atom(val, default_mod, default_workspace_api_name, row_index, field_name)
          end
        end

        def cltm_resolve_single_condition_atom(val, default_mod, default_workspace_api_name, row_index, field_name)
          if val.is_a?(String)
            stripped, marked = ::InstanceManagement::Utils.test_resolve_static_field(val)
            return stripped if marked
          end

          return val unless val.is_a?(Hash)

          outer = val.stringify_keys
          ref_raw = outer['im_ref']
          return val unless ref_raw.is_a?(Hash)

          ref = ref_raw.stringify_keys
          api = ref['api_name'].to_s.presence
          mod = ref['module_type'].presence || default_mod
          ws = ref['workspace_api_name'].presence || default_workspace_api_name

          raise "embedded_checklist_template_mappings: im_ref missing api_name for field=#{field_name} row=#{row_index}" if api.blank?

          resolved = resolve(mod.to_sym, api, workspace_api_name: ws)
          if resolved.blank?
            raise "embedded_checklist_template_mappings: could not resolve #{mod} api_name=#{api.inspect} " \
              "for condition field=#{field_name} (row_index=#{row_index})."
          end

          resolved
        end
      end
    end
  end
end
