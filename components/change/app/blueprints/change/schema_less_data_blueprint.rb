# frozen_string_literal: true

module Change
  class SchemaLessDataBlueprint < ApplicationBlueprint
    view :risk_analysis do
      fields :created_at, :updated_at
      field :overall_score do |record, _options|
        record.risk_score
      end

      field :sources do |record, _options|
        record.parsed_score_details&.dig('sources')
      end

      field :policy_id do |record, _options|
        record.risk_policy_id
      end
      field :computed_risk do |record, _options|
        record.parsed_score_details&.dig('computed_risk')
      end
    end
    field :basic_risk_awareness do |record, _options|
      record.parsed_score_details&.dig('basic_risk_awareness')
    end
  end
end
