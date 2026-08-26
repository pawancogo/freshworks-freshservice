# frozen_string_literal: true
module QueryEngine
  module ValueMapper
    SPECIAL_VALUE_OPERANDS = %[pr_repository wk_project].freeze

    def self.get_mapped_value(operator, value, operand_fs = nil)
      return form_includes_value(value) if value.is_a?(Array)
      return value_prefix_with_pound_and_ends_with(value) if operand_fs.present? && SPECIAL_VALUE_OPERANDS.include?(operand_fs)
      template = get_template_value(operator)
      template.blank? ? nil : template % { val: value }
    end

    def self.get_template_value(operator)
      case operator.to_sym
      when :contains, :does_not_contain
        '%%%{val}%%'
      when :starts_with
        '%{val}%%'
      when :ends_with
        '%%%{val}'
      when :is_empty, :is_not_empty
        nil
      else
        '%{val}'
      end
    end

    def self.form_includes_value(value_array)
      "[#{value_array.map { |value| "#{value}" }.join(',')}]"
    end

    def self.value_prefix_with_pound_and_ends_with(value)
      "##{value}"
    end
  end
end
