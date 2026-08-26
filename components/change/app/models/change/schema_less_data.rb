# frozen_string_literal: true

module Change
  class SchemaLessData < ::Itil::SchemaLessData
    belongs_to :change, class_name: 'Itil::Change', foreign_key: :itil_id

    alias_attribute :risk_score, :decimal_col01
    alias_attribute :risk_policy_id, :bigint_col01
    alias_attribute :risk_profile_id, :bigint_col02
    alias_attribute :survey_id, :bigint_col03
    alias_attribute :score_details, :text_col01

    default_scope { where(itil_type: 'Itil::Change') }

    def parsed_score_details
      return nil if score_details.blank?
      JSON.parse(score_details)
    end
  end
end
