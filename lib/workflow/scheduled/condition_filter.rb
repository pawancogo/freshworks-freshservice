# frozen_string_literal: true
class Workflow::Scheduled::ConditionFilter < RuleEngine::Condition
  attr_accessor :subconditions

  def initialize(rule, evaluate_on_type = nil)
    @subconditions = rule[:subconditions]
    super(rule, evaluate_on_type)
  end

  def filter_query
    handler.filter_query
  end

  # Core method in this file
  # Based on evaluate on type, creates an object of respective query builder object and obtains db column.
  # Wraps all six workflow modules
  def db_column
    query_builder_clazz = Object.const_get("Workflow::Scheduled::#{%w(application_user application_user_usage).include?(@evaluate_on_type.to_s) ? @evaluate_on_type.to_s.camelize : @evaluate_on_type.capitalize}QueryBuilder")
    query_builder_clazz.new(key).obtain_db_column
  end
end
