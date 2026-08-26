# frozen_string_literal: true

module Policy
  module Change
    class RiskPolicy < ApplicationRecord
      include InstanceConfiguration::Publisher
      include ::Policy::Concerns::BasePolicy
      include ::UtilityConcerns::CentralService
      include ::Policy::Change::RiskPolicy::CentralMethods

      imc_populate_api_name

      WEIGHTAGE_DISTRIBUTION = {
        highest_severity: 1,
        weightage_distribution: 2
      }.freeze

      # Scope to only change + risk_policy records
      default_scope -> {
        where(
          module_type: ::Policy::Constants::MODULE_TYPE[:change],
          policy_type: ::Policy::Constants::POLICY_TYPE[:risk_policy]
        )
      }

      belongs_to_account
      belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :change_risk_policies

      attr_accessor :frontend_positions, :sandbox_data

      publish_instance_config

      # --- convenience readers from action_data ------------------

      def risk_profile_id
        action_data.dig(:risk_assessment_sources, :risk_profile, :id)
      end

      def survey_id
        action_data.dig(:risk_assessment_sources, :survey, :id)
      end

      def risk_assessment_config
        @risk_assessment_config ||= action_data.dig(:risk_assessment_sources) || {}
      end

      def weightage_distribution
        @weightage_distribution ||= action_data.dig(:weightable_distribution) || {}
      end

      def highest_severity?
        weightage_distribution == WEIGHTAGE_DISTRIBUTION[:highest_severity]
      end

      central_publishable central_target: :risk_policy, blueprint: ::Policy::Change::RiskPolicyBlueprint

      def check_model_changes?
        true
      end

      def push_to_central_v2?
        destroyed? || @central_changes.present? || transaction_include_any_action?([:create])
      end

      # action_data / condition_data live on policy_details, not policies.
      # CentralService#collect_model_changes only merges this record's saved_changes.
      POLICY_DETAIL_TRACKED_COLUMNS = %w[condition_data action_data].freeze
      def collect_model_changes_v2
        super
        merge_policy_detail_changes_into_central_changes
      end

      def config_module_type
        'ChangeRiskPolicyConfiguration'
      end

      def imc_configuration_name
        config_module_type
      end

      def imc_api_name_base_column
        name
      end

      # Linked risk profile used for IM dependency edges (draft or active).
      def referenced_risk_profile_for_im_dependencies
        rid = resolved_risk_profile_id_for_im
        return nil if rid.blank?

        workspace.change_risk_profiles.where(deleted: false).find_by(id: rid)
      end
      alias_method :im_parent, :referenced_risk_profile_for_im_dependencies

      def resolved_risk_profile_id_for_im
        ad = action_data
        return ad[:risk_profile_id] if ad[:risk_profile_id].present?

        sources = ad[:risk_assessment_sources]
        return nil if sources.blank?

        sources = sources.with_indifferent_access
        entry = sources[:risk_profile]
        return nil if entry.blank?

        entry.with_indifferent_access[:id]
      end

      private

      def merge_policy_detail_changes_into_central_changes
        return if policy_detail.nil?
        policy_detail.saved_changes.slice(*POLICY_DETAIL_TRACKED_COLUMNS).each do |column_name, (before, after)|
          @central_changes ||= {}
          @central_changes[column_name.to_sym] = [before, after]
        end
      end
    end
  end
end
