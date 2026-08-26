# frozen_string_literal: true

class Va::Handlers::Reader < RuleEngine::Handlers::RuleHandler
  include Va::FunctionalNodeHandler

  private

  def empty?(evaluate_on)
    evaluate_on.blank? || evaluation_value(evaluate_on).blank?
  end
  alias_method :is_empty, :empty?

  def not_empty?(evaluate_on)
    !empty?(evaluate_on)
  end
  alias_method :is_not_empty, :not_empty?

end
