# frozen_string_literal: true

# Called by FreshpipeServices::PushToCentral#build_payload in the Sidekiq worker:
#   obj.parse_model_changes(model_changes)
#
# Enriches condition_data entries with a `label` key that contains the
# human-readable display value(s) for the condition's `value` field.
module Policy
  module Change
    class RiskPolicy < ApplicationRecord
      module CentralMethods
        include LookupFields::BoLookupHelper

        META_FIELDS = {
          'default_group' => :groups,
          'default_agent' => :users,
          'default_requester' => :users,
          'default_department' => :departments,
          'default_change_window' => :change_windows
        }.freeze

        CONSTANT_LIST_FIELDS = %w[
          default_status default_priority default_impact
          default_risk default_change_type
        ].freeze

        LOOKUP_FIELD_TYPES = %w[custom_lookup custom_multi_lookup].freeze

        def parse_model_changes(changes)
          Sharding.run_on_replica do
            if changes.key?(:condition_data)
              old_data, new_data = changes[:condition_data]
              changes[:condition_data] = [
                enrich_condition_data(old_data),
                enrich_condition_data(new_data)
              ]
            end
            if changes.key?(:action_data)
              old_data, new_data = changes[:action_data]
              changes[:action_data] = [
                enrich_action_data(old_data),
                enrich_action_data(new_data)
              ]
            end
          end
          changes
        end

        private

        def enrich_condition_data(raw)
          return raw if raw.blank?
          data = raw.is_a?(String) ? JSON.parse(raw, symbolize_names: true) : raw
          return data unless data.is_a?(Hash)

          entries = %i[all any].flat_map { |k| data[k].is_a?(Array) ? data[k] : [] }
          ids_by_table_to_name_hash = build_ids_by_table_to_name_hash(entries)
          entries.each { |entry| enrich_entry(entry, ids_by_table_to_name_hash) }
          raw.is_a?(String) ? data.to_json : data
        end

        # Single batch query per association table, collects all IDs upfront.
        def build_ids_by_table_to_name_hash(entries)
          table_to_ids_hash = collect_table_to_ids_hash(entries)
          resolve_table_ids_to_name_hash(table_to_ids_hash)
        end

        def collect_table_to_ids_hash(entries)
          table_to_ids_hash = Hash.new { |h, k| h[k] = [] }
          entries.each do |entry|
            table = META_FIELDS[entry[:field_type]]
            next unless table
            values = entry[:value].is_a?(Array) ? entry[:value] : [entry[:value]]
            table_to_ids_hash[table] += values.compact.map(&:to_i)
          end
          table_to_ids_hash
        end

        def resolve_table_ids_to_name_hash(table_to_ids_hash)
          table_ids_to_name_hash = {}
          table_to_ids_hash.each do |table, ids|
            ids.uniq!
            next if ids.blank?
            account.safe_send(table)
                   .where(id: ids)
                   .select('id, name')
                   .each { |r| table_ids_to_name_hash[[table, r.id]] = r.name }
          end
          table_ids_to_name_hash
        end

        def enrich_entry(entry, table_ids_to_name_hash)
          return if entry[:value].nil? || entry[:value].blank?

          values = entry[:value].is_a?(Array) ? entry[:value] : [entry[:value]]
          labels = values.filter_map { |v| resolve_label(entry[:field_type].to_s, v, table_ids_to_name_hash, entry) }
          entry[:label] = labels if labels.present?
        end

        def resolve_label(field_type, val, table_ids_to_name_hash, entry)
          return nil if val.blank?

          if META_FIELDS.key?(field_type)
            table = META_FIELDS[field_type]
            table_ids_to_name_hash[[table, val.to_i]]
          elsif CONSTANT_LIST_FIELDS.include?(field_type)
            resolve_from_constant_list(field_type, val)
          elsif LOOKUP_FIELD_TYPES.include?(field_type)
            resolve_lookup_label(entry, val)
          end
        end

        def resolve_from_constant_list(field_type, val)
          list = default_value_list(field_type)
          list[val.to_i]
        end

        def default_value_list(field_type)
          case field_type
          when 'default_status'
            Itil::Status.itil_status_names_as_hash_from_cache(account, 'change')
          when 'default_priority'
            Itil::ChangeConstants.priorities_list_name.to_h
          when 'default_impact'
            Itil::ChangeConstants.impact_list_name.to_h
          when 'default_risk'
            Itil::ChangeConstants.risk_list_name.to_h
          when 'default_change_type'
            Itil::ChangeConstants.change_type_list_name.to_h
          else
            {}
          end
        end

        # Resolves custom_lookup / custom_multi_lookup values.
        # BO sources (data_source starts with "bo_") → bo_source_values from BoLookupHelper.
        # Standard sources (numeric data_source) → account association lookup.
        def resolve_lookup_label(entry, val)
          data_source = entry[:data_source].to_s
          if data_source.start_with?('bo_')
            resolve_bo_lookup_label(entry, val)
          else
            resolve_standard_lookup_label(data_source, val)
          end
        rescue StandardError
          val.to_s
        end

        def resolve_bo_lookup_label(entry, val)
          field = fetch_change_field(entry[:name].to_s)
          return val.to_s unless field&.bo_id

          result = bo_source_values(field.bo_id, val)
          if result.is_a?(Array)
            result.first&.last || val.to_s
          else
            result.to_s.presence || val.to_s
          end
        end

        def resolve_standard_lookup_label(data_source, val)
          association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS_BY_KEY[data_source.to_i]
          record = account.safe_send(association).find_by(id: val.to_i) if association.present?
          record&.name || val.to_s
        end

        # ── action_data enrichment ─────────────────────────────────

        def enrich_action_data(data)
          data = data.is_a?(String) ? JSON.parse(data, symbolize_names: true) : data
          return data if data.blank? || !data.is_a?(Hash)
          sources = data[:risk_assessment_sources]
          return data unless sources.is_a?(Hash)

          enrich_risk_profile_source(sources[:risk_profile]) if sources[:risk_profile].is_a?(Hash)
          enrich_survey_source(sources[:survey]) if sources[:survey].is_a?(Hash)

          data
        end

        def enrich_risk_profile_source(profile_hash)
          profile_id = profile_hash[:id]
          return if profile_id.blank?

          record = account.risk_profiles.find_by(id: profile_id.to_i)
          profile_hash[:label] = record.name if record
        end

        def enrich_survey_source(survey_hash)
          survey_id = survey_hash[:id]
          return if survey_id.blank?
          survey_hash[:label] = survey_id.to_s
          # record = account.surveys.find_by(id: survey_id.to_i)
          # survey_hash[:label] = record.name if record
        end

        def fetch_change_field(field_name)
          Account.current.safe_send('change_fields_from_cache').detect do |f|
            f.safe_send(:prefered_ff_col) == field_name || f.name == field_name
          end
        end
      end
    end
  end
end
