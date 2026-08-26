# frozen_string_literal: true

module RiskProfiles
  module RiskProfiles
    class ShowService
      include BusinessRules::FilterComponentHelper
      attr_reader :risk_profile

      def initialize(risk_profile:)
        @risk_profile = risk_profile
        @meta = load_risk_profile_meta_data
      end

      def call
        {
          risk_profile: @risk_profile
        }
      end

      def meta
        @meta || {}
      end

      def load_risk_profile_meta_data
        condition_data = transform_score_conditions_as_business_rule_condition_data
        load_meta_data_for_risk_profile_conditions(condition_data)
      end

      def transform_score_conditions_as_business_rule_condition_data
        condition_data = {'all' => []}
        @risk_profile.score_conditions['field_conditions'].each do |_field_name, condition_groups|
          if condition_groups.present? && condition_groups['condition_groups'].present?
            condition_groups['condition_groups'].each { |cond_group| cond_group['conditions'].each { |condition| condition_data['all'] << condition } }
          end
        end
        condition_data
      end

      def load_meta_data_for_risk_profile_conditions(condition_data)
        field_value_hash = {}
        meta_data = load_meta_data(condition_data)
        # add bo_source_values for the condition data
        set_bo_value(condition_data['all'], field_value_hash)
        field_value_hash.each do |key, values|
          meta_data[key] ||= {}
          meta_data[key].merge!(bo_source_values(key.split('_').last, values).to_h)
        end
        meta_data
      end

      private

      def get_requesters(field_value_hash)
        current_account.users
                       .where(id: field_value_hash['requester_id'])
                       .map { |u| [u.id, u.name_with_suffix] }.to_h
      end

      def current_account
        Account.current || @risk_profile.account
      end
    end
  end
end
