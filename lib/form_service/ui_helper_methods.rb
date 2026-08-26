# frozen_string_literal: true
module FormService::UiHelperMethods
  FIELD_MAPPING = {
    'itil_vendor': {
      'primary_contact': 'contact_name',
      'address': 'address1'
    },
    'time_entry': {
      'task_id': 'it_task_id',
      'time_spent': 'hhmm'
    }
  }

  CUSTOM_FIELD = 'custom_field'

  def get_field_name(field, module_name)
    wrap_brackets(module_name, get_sub_module(field), (FIELD_MAPPING.dig(module_name.to_sym, field[:name].to_sym) || field[:name]))
  end

  def get_date_time_field_name(field, module_name)
    [:date, :time].map do |type|
      wrap_brackets(module_name, get_sub_module(field), (FIELD_MAPPING.dig(module_name.to_sym, field[:name].to_sym) || field[:name]) + '_' + type.to_s)
    end
  end

  def get_field_id(field, module_name)
    wrap_underscore(module_name, get_sub_module(field), (FIELD_MAPPING.dig(module_name.to_sym, field[:name].to_sym) || field[:name]))
  end

  private

  def custom_field?(field)
    !field[:default]
  end

  # wraps delimiter in order to build params.
  # ex. for input params : "itil_vendors", "user", "phone"
  # output will be : "itil_vendors[user][phone]"
  def wrap_brackets(module_name, field_class, field_name)
    field_class.present? ? "#{module_name}[#{field_class}][#{field_name}]" : "#{module_name}[#{field_name}]"
  end

  def wrap_underscore(module_name, field_class, field_name)
    field_class.present? ? "#{module_name}_#{field_class}_#{field_name}" : "#{module_name}_#{field_name}"
  end

  def date_picker
    AccountConstants::DATA_DATEFORMATS[date_format][:datepicker]
  end

  def date_format
    AccountConstants::DATEFORMATS[current_account.account_additional_settings_from_cache.date_format]
  end
end
