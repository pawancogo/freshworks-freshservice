# frozen_string_literal: true
#
class Va::Handlers::Orchestration < RuleEngine::Handlers::Rules::Text
  include Va::FunctionalNodeHandler

  private

  def numeric_value
    value.to_i
  end

  # Converting the value to a string because, in the conditions node, conditions values are displayed based on their type (string, number, or boolean) on the frontend.
  # However, for orchestration nodes, the frontend doesn't handle boolean values and still treats them as strings.
  # So, we handle this in the backend by explicitly converting the value to a string.
  def evaluate_on_value_to_s(evaluate_on_value)
    evaluate_on_value.to_s
  end

  # adding temp logger for debugging purpose.
  def greater_than(evaluate_on_value)
    return false if evaluate_on_value.blank?
    evaluation_value(evaluate_on_value) > numeric_value
  end

  def less_than(evaluate_on_value)
    return false if evaluate_on_value.blank?
    evaluation_value(evaluate_on_value) < numeric_value
  end

  def greater_than_or_eql(evaluate_on_value)
    return false if evaluate_on_value.blank?
    evaluation_value(evaluate_on_value) >= numeric_value
  end

  def less_than_or_eql(evaluate_on_value)
    return false if evaluate_on_value.blank?
    evaluation_value(evaluate_on_value) <= numeric_value
  end

  def contains(evaluate_on_value)
    eval_val = evaluate_on_value_to_s(evaluation_value(evaluate_on_value))
    eval_val && eval_val.downcase.include?(value.downcase)
  end

  def starts_with(evaluate_on_value)
    eval_val = evaluate_on_value_to_s(evaluation_value(evaluate_on_value))
    eval_val && eval_val.downcase.starts_with?(value.downcase)
  end

  def ends_with(evaluate_on_value)
    eval_val = evaluate_on_value_to_s(evaluation_value(evaluate_on_value))
    eval_val && eval_val.downcase.ends_with?(value.downcase)
  end

  def any_of(evaluate_on_value)
    return if evaluate_on_value.blank?
    eval_val = evaluate_on_value_to_s(evaluation_value(evaluate_on_value))
    value.each do |val|
      val = Regexp.escape(val.downcase)
      # this will validate input string with <space> or <comma> or <dot> as prefix or suffix.
      return true if eval_val.downcase.match?(/(\s|^|\.|\,)#{val}(\s|$|\.|\,)/)
    end
    false
  end
end
