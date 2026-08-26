# frozen_string_literal: true
class Sandbox::Decorator::ServiceFormTemplate
  include Sandbox::Constants
  include Sandbox::Formserv::Utils

  def decorate_data(diff)
    model_data = diff.delete(SERVICE_FORM_SYMBOL)
    model_data.each do |operation, file_data|
      file_data.each do |file_name, value|
        next if value.value?(nil)
        task_module_class = value.dig(:sandbox_data, :name).parameterize.underscore
        diff[task_module_class] ||= {}
        diff[task_module_class][operation] ||= {}
        diff[task_module_class][operation][file_name] = handle_task_field_changes(value)
      end
    end
  end

  def compare_at_choice_level?(field)
    field[:name] == Task::Status::STATUS_FIELD_NAME && !field[:custom] && @mapper_data&.dig(:service_form)&.to_s =~ /#{Regexp.escape('Task Form')}/
  end

  def decorator_formserv_choice_level_filter_columns(field = nil)
    compare_at_choice_level?(field) ? DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS_WITH_CMP : DECORATOR_FORMSERV_CHOICE_LEVEL_FILTER_COLUMNS
  end

  private

  def transform_field_label(fields, field_name_to_translation_hash)
    fields.each do |field|
      field[:label] = I18n.t(field_name_to_translation_hash[field[:name].to_sym]) unless field[:custom]
      field[:field_options] = field[:field_options].slice(*TASK_FORM_FIELD_OPTIONS)
    end
  end

  def handle_task_field_changes(value)
    prod_fields = value[:prod_data].delete(:fields)
    sandbox_fields = value[:sandbox_data].delete(:fields)
    ancestor_fields = value[:ancestor_data].delete(:fields)
    filter_field_keys(prod_fields, SERVICE_FORM_SYMBOL)
    filter_field_keys(sandbox_fields, SERVICE_FORM_SYMBOL)
    filter_field_keys(ancestor_fields, SERVICE_FORM_SYMBOL)
    transform_field_label([prod_fields, sandbox_fields, ancestor_fields].reduce([], :concat), Itil::ItTaskFormField::FIELD_NAME_TO_TRANSLATION)
    compare_fields(prod_fields, sandbox_fields, ancestor_fields)
  end
end
