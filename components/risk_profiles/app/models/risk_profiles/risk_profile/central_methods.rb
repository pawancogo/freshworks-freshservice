# frozen_string_literal: true

# Enriches score_conditions entries with a `label` key that contains the
# human-readable display value(s) for each condition's `value` field.
#
# Reuses label resolution logic from Policy::Change::RiskPolicy::CentralMethods.
module RiskProfiles
  class RiskProfile < ApplicationRecord
    module CentralMethods
      include ::Policy::Change::RiskPolicy::CentralMethods

      def parse_model_changes(changes)
        Sharding.run_on_replica do
          if changes.key?(:score_conditions)
            old_data, new_data = changes[:score_conditions]
            changes[:score_conditions] = [
              enrich_score_conditions(old_data),
              enrich_score_conditions(new_data)
            ]
          end
        end
        changes
      end

      private

      def enrich_score_conditions(raw)
        return raw if raw.blank?
        data = raw.is_a?(String) ? JSON.parse(raw, symbolize_names: true) : raw
        return data unless data.is_a?(Hash)
        field_conditions = data[:field_conditions]
        return data unless field_conditions.is_a?(Hash)

        entries = collect_score_condition_entries(field_conditions)
        ids_by_table_to_name_hash = build_ids_by_table_to_name_hash(entries)
        entries.each { |entry| enrich_entry(entry, ids_by_table_to_name_hash) }
        raw.is_a?(String) ? data.to_json : data
      end

      def collect_score_condition_entries(field_conditions)
        field_conditions.each_value.flat_map do |field_data|
          groups = field_data.is_a?(Hash) ? (field_data[:condition_groups] || []) : []
          groups.flat_map { |group| group.is_a?(Hash) ? (group[:conditions] || []) : [] }
        end
      end
    end
  end
end
