# frozen_string_literal: true

# Service to fetch associated policies
# policy_attribute: the attribute of the policy to fetch the associated policies from
# risk_profile_ids: required list of risk profile ids to resolve policies for

module Policy
  module Policies
    class FetchAssociatedPoliciesService
      attr_reader :policy_attribute, :risk_profile_ids, :status, :active, :only_count_flag

      def initialize(policy_attribute:, risk_profile_ids:, status: nil, active: nil, only_count_flag: false)
        @policy_attribute = policy_attribute
        @risk_profile_ids = risk_profile_ids
        @status = status
        @active = active
        @only_count_flag = only_count_flag
      end

      def call
        fetch_policies
      end

      private

      def fetch_policies
        scope = scoped_policies
        fetch_risk_policies_by_risk_profile(scope)
      end

      def fetch_risk_policies_by_risk_profile(scope)
        risk_profile_to_policy_hash = fetch_policy_count_hash_for_risk_profile_ids(scope, risk_profile_ids)
        fetch_policy_details_for_risk_profile_ids(scope, risk_profile_to_policy_hash) unless only_count_flag
        risk_profile_to_policy_hash
      end

      def fetch_policy_details_for_risk_profile_ids(scope, risk_profile_to_policy_hash)
        policy_ids = risk_profile_to_policy_hash.values.flat_map { |v| v[:policy_details] }.uniq
        policies = scope.where(id: policy_ids)
        policy_details_hash = policies.to_h { |policy| [policy.id, policy_to_hash(policy)] }
        risk_profile_to_policy_hash.each do |_risk_profile_id, payload|
          payload[:policy_details] = payload[:policy_details].filter_map { |policy_id| policy_details_hash[policy_id] }
        end
        sort_policy_details_by_active(sort_policy_details_by_name(risk_profile_to_policy_hash))
      end

      def policy_to_hash(policy)
        { id: policy.id, name: policy.name, workspace_id: policy.workspace_id, active: policy.active, is_default: policy.is_default, status: policy.status }
      end

      def sort_policy_details_by_name(result)
        result.each_value do |payload|
          payload[:policy_details].sort_by! { |p| p[:name].to_s.downcase }
        end
        result
      end

      def sort_policy_details_by_active(result)
        result.each_value { |payload| payload[:policy_details] = payload[:policy_details].partition { |p| p[:active] }.flatten(1) }
        result
      end

      def fetch_policy_count_hash_for_risk_profile_ids(scope, risk_profile_ids)
        result = risk_profile_ids.index_with { { policy_details: [], count: 0 } }
        records = fetch_policy_records_for_risk_profile_ids(scope, risk_profile_ids)
        allowed_policy_ids = scope.where(id: records.map(&:first).uniq).ids.to_set
        records.each do |policy_id, risk_profile_id|
          next unless allowed_policy_ids.include?(policy_id)
          next unless result.key?(risk_profile_id)

          result[risk_profile_id][:policy_details] << policy_id
          result[risk_profile_id][:count] = result[risk_profile_id][:policy_details].size
        end
        result
      end

      def fetch_policy_records_for_risk_profile_ids(scope, risk_profile_ids)
        policy_detail_klass = scope.klass.reflect_on_association(:policy_detail).klass
        policy_details_table = policy_detail_klass.table_name
        # JSON column stores a stringified JSON object; unwrap then extract paths from the parsed document.
        doc = "CAST(JSON_UNQUOTE(#{policy_details_table}.action_data) AS JSON)"
        id_sql = "CAST(JSON_EXTRACT(#{doc}, '$.risk_assessment_sources.risk_profile.id') AS UNSIGNED)"
        enabled_key_sql = "JSON_EXTRACT(#{doc}, '$.risk_assessment_sources.risk_profile.enabled') = true"

        records = policy_detail_klass
               .where(enabled_key_sql)
               .where("#{id_sql} IN (?)", risk_profile_ids)
               .pluck(Arel.sql("#{policy_details_table}.policy_id"), Arel.sql(id_sql))

        records
      end

      def scoped_policies
        scope = Account.current.change_risk_policies
        scope = apply_status_filter(scope)
        apply_active_filter(scope)
      end

      def apply_status_filter(scope)
        return scope if status.nil?
        scope.where(status: status)
      end

      def apply_active_filter(scope)
        return scope if active.nil?
        scope.where(active: active)
      end
    end
  end
end
