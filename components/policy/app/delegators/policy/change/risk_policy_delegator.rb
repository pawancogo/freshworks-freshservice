# frozen_string_literal: true

module Policy
  module Change
    class RiskPolicyDelegator < ::Policy::PolicyDelegator
      attr_accessor :delegator_params, :workspace

      validate :validate_risk_profile_existence, if: -> { %i[create update draft_create draft_update publish].include?(action.to_sym) }
      validate :validate_survey_existence, if: -> { %i[create update draft_create draft_update publish].include?(action.to_sym) }
      validate :validate_risk_assessment_sources_presence, if: -> { %i[create update publish].include?(action.to_sym) }
      validate :validate_source_entries, if: -> { %i[create update publish].include?(action.to_sym) }
      validate :validate_weight_distribution, if: -> { %i[create update publish].include?(action.to_sym) }

      def initialize(record, options)
        @delegator_params = options[:params] || {}
        @workspace = options[:workspace]
        super
      end

      private

      def validate_risk_profile_existence
        profile_id = delegator_params.dig(:action_data, :risk_assessment_sources, :risk_profile, :id)
        return if profile_id.blank?

        return if workspace.change_risk_profiles.published.find_by(id: profile_id).present?

        errors.add(:risk_profile_id, message: :invalid_id, id: profile_id)
      end

      def validate_survey_existence
        survey_id = delegator_params.dig(:action_data, :risk_assessment_sources, :survey, :id)
        return if survey_id.blank?

        response = ::Change::RiskSurveyService.call(action: :show, params: { survey_id: survey_id })
        return unless response.key?(:success)

        errors.add(:survey_id, message: :invalid_id, id: survey_id)
      end

      def validate_risk_assessment_sources_presence
        sources = delegator_params.dig(:action_data, :risk_assessment_sources)
        if sources.blank? || !sources.is_a?(Hash)
          errors.add(:action_data, :invalid_risk_assessment_sources)
          return
        end

        sources = sources.with_indifferent_access
        has_enabled_source = %i[risk_profile survey].any? { |key| sources.dig(key, :enabled) == true }
        errors.add(:action_data, :invalid_risk_assessment_sources) unless has_enabled_source
      end

      def validate_source_entries
        sources = delegator_params.dig(:action_data, :risk_assessment_sources)
        return if sources.blank? || !sources.is_a?(Hash)

        sources = sources.with_indifferent_access
        validate_source_required(sources[:risk_profile], 'risk_profile')
        validate_source_required(sources[:survey], 'survey')
      end

      def validate_source_required(entry, name)
        return if entry.blank? || !entry.is_a?(Hash)

        entry = entry.with_indifferent_access
        errors.add(:action_data, :invalid_risk_assessment_sources) if entry[:enabled] == true && entry[:id].blank?
      end

      def validate_weight_distribution
        data, sources = action_data_and_sources_for_weight_check
        return if sources.blank?

        distribution = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION
        case data[:weightable_distribution]
        when distribution[:weightage_distribution]
          validate_weighted_distribution_totals(sources)
        when distribution[:highest_severity]
          validate_highest_severity_weights(sources)
        else
          errors.add(:action_data, :invalid_weightable_distribution)
        end
      end

      def action_data_and_sources_for_weight_check
        data = delegator_params[:action_data]
        return [nil, nil] if data.blank? || !data.is_a?(Hash)

        data = data.with_indifferent_access
        sources = data[:risk_assessment_sources]
        return [data, nil] if sources.blank? || !sources.is_a?(Hash)

        [data, sources.with_indifferent_access]
      end

      def validate_weighted_distribution_totals(sources)
        total = enabled_risk_sources(sources).sum { |key| sources[key][:weight].to_i }
        return if total == 100

        errors.add(:action_data, :weighted_distribution_weight_error)
      end

      def validate_highest_severity_weights(sources)
        invalid = enabled_risk_sources(sources).reject { |key| sources[key][:weight] == 1 }
        return if invalid.empty?

        errors.add(:action_data, :highest_severity_weight_error)
      end

      def enabled_risk_sources(sources)
        %i[risk_profile survey].select { |key| sources.dig(key, :enabled) == true }
      end
    end
  end
end
