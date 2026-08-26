# frozen_string_literal: true

module Itil
  module TaskFormulaPlaceholdersHelper
    def formula_placeholders_for_task
      mod = params[:module_name]
      task_form = Account.current.send("#{mod}_task_form")

      custom_field_placeholders = task_form ? task_formula_custom_field_placeholders(task_form) : []

      { task_fields: task_formula_default_placeholders + custom_field_placeholders }
    end

    private

    def task_formula_default_placeholders
      Itil::ItTaskFormField::DEFAULT_FORMULA_OPERANDS.map do |operand|
        translation_key = Itil::ItTaskFormField::FIELD_NAME_TO_TRANSLATION[operand.to_sym]
        label = translation_key ? I18n.t(translation_key) : operand.titleize
        field_type = Itil::ItTaskFormField::DEFAULT_OPERAND_FIELD_TYPES[operand] || 'text'
        ["{{#{operand}}}", label, '', operand, { field_type: field_type }]
      end
    end

    def task_formula_custom_field_placeholders(task_form)
      task_form.active_fields.each_with_object([]) do |field, arr|
        next unless field.custom && !field.deleted
        next if field.formula_field? || field.rich_text_field? || field.attachment_field?

        arr << render_task_formula_field(field)
      end
    end

    def render_task_formula_field(field)
      name = field.name
      field_type = task_formula_field_type(field)
      ["{{#{name}}}", field.label, '', "custom_field_#{name}", { field_type: field_type }]
    end

    TASK_FIELD_TYPE_MAPPING = {
      'date'       => 'date_time',
      'date_time'  => 'date_time',
      'big_number' => 'number',
      'url'        => 'text'
    }.freeze

    TASK_FORMULA_SUPPORTED_TYPES = %i[
      text dropdown checkbox paragraph date_time number decimal multi_select_dropdown
    ].freeze

    def task_formula_field_type(field)
      return 'text' unless field.respond_to?(:field_type)

      type_str = field.field_type.to_s.sub(/^custom_/, '')
      type_str = TASK_FIELD_TYPE_MAPPING[type_str] || type_str
      TASK_FORMULA_SUPPORTED_TYPES.include?(type_str.to_sym) ? type_str : 'text'
    end
  end
end
