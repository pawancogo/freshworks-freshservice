# frozen_string_literal: true
module QueryEngine
  class ConditionTransformer
    attr_accessor :conditions, :entity_type, :associated_with

    def initialize(conditions, entity_type, associated_with)
      @conditions = conditions.with_indifferent_access
      @entity_type = entity_type
      @associated_with = associated_with
    end

    def call
      transformed_condition_payload
    end

    private

    def transformed_condition_payload
      {
        aggregator: aggregator_mapper.get_mapped_aggregator(conditions[:aggregate_condition]),
        condition: wrapped_conditions,
        associated_entity: {
          type: associated_with.class.name.demodulize.downcase,
          id: associated_with.id
        }
      }
    end

    def wrapped_conditions
      {
        operator: :and,
        condition_list: transformed_conditions(conditions)
      }
    end

    def transformed_conditions(conditions)
      transformed_condition_array = []
      transformed_condition_array << condition_object(conditions)
      conditions[:subconditions][:all].each { |raw_condition| transformed_condition_array << condition_object(raw_condition) } if conditions[:subconditions].present?
      QueryEngine::Refiner::ConditionRefiner.refine_conditions(transformed_condition_array)
    end

    def condition_object(condition)
      {
        operand: field_mapper.get_mapped_field(condition[:name]),
        value: value_mapper.get_mapped_value(condition[:operator], condition[:value], condition[:name]),
        operator: operator_mapper.get_mapped_operator(condition[:operator])
      }
    end

    def field_mapper
      @entity_type.eql?(:work_item) ? QueryEngine::FieldMapper::WorkitemFieldMapper : QueryEngine::FieldMapper::PullRequestFieldMapper
    end

    def operator_mapper
      QueryEngine::OperatorMapper
    end

    def value_mapper
      QueryEngine::ValueMapper
    end

    def aggregator_mapper
      QueryEngine::AggregatorMapper
    end
  end
end
