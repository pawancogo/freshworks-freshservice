# frozen_string_literal: true

module FakeFormservEvalservHelpers
  def evaluate_text_expression(data)
    expr = data['expr']
    operand_values = data['operand_values'] || {}
    return evaluate_concat_function(expr, operand_values) if expr.match?(/concat\s*\(/)
    substitute_operands(expr, operand_values)
  end

  def evaluate_concat_function(expr, operand_values)
    args_match = expr.match(/concat\s*\((.*)\)/)
    return expr unless args_match
    args_str = args_match[1]
    parts = args_str.split(/,\s*/).map { |arg| process_concat_argument(arg.strip, operand_values) }
    parts.join('')
  end

  def process_concat_argument(arg, operand_values)
    if arg.match?(/^'(.*)'$/)
      process_quoted_string(arg, operand_values)
    elsif arg.match?(/^\#\{([^}]+)\}$/)
      process_operand_placeholder(arg, operand_values)
    else
      arg
    end
  end

  def process_quoted_string(arg, operand_values)
    content = arg.match(/^'(.*)'$/)[1]
    substitute_operands(content, operand_values)
  end

  def process_operand_placeholder(arg, operand_values)
    operand_key = arg.match(/^\#\{([^}]+)\}$/)[1]
    operand_value = operand_values[operand_key]
    operand_value.nil? ? '' : operand_value.to_s
  end

  def substitute_operands(text, operand_values)
    result = text.dup
    operand_values.each do |key, value|
      result.gsub!("\#{#{key}}", value.nil? ? '' : value.to_s)
    end
    # If any #{...} placeholders remain, return empty string (invalid operand)
    result.include?('#{') ? '' : result
  end

  # --- Single-evaluate helpers (backward compatible, used by single evaluate endpoint) ---

  def evaluate_numeric_expression(_data)
    true
  end

  def evaluate_boolean_expression(_data)
    true
  end

  def evaluate_date_expression(_data)
    true
  end

  # --- Bulk-evaluate helpers (smart evaluation, used only by bulk endpoint) ---
  # These provide realistic computation for task formula integration specs
  # while keeping the single-evaluate methods backward compatible.

  # Safe to use eval here — this is a test double with controlled input from specs only.
  def bulk_evaluate_numeric(data)
    resolved = substitute_operands(data['expr'].to_s, data['operand_values'] || {})
    return nil if resolved.blank?

    # rubocop:disable Cop/CopDisableFinder, Security/Eval
    eval(resolved).to_f
    # rubocop:enable Cop/CopDisableFinder, Security/Eval
  rescue StandardError
    0
  end

  def bulk_evaluate_boolean(data)
    resolved = substitute_operands(data['expr'].to_s, data['operand_values'] || {})
    return nil if resolved.blank?

    if (match = resolved.match(/\A\s*(.+?)\s*==\s*(.+?)\s*\z/))
      match[1].strip == match[2].strip.delete("'")
    elsif (match = resolved.match(/\A\s*(.+?)\s*!=\s*(.+?)\s*\z/))
      match[1].strip != match[2].strip.delete("'")
    else
      true
    end
  end

  def bulk_evaluate_date(data)
    resolved = substitute_operands(data['expr'].to_s, data['operand_values'] || {})
    return nil if resolved.blank?

    resolved.strip
  end
end
