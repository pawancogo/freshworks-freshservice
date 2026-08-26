# frozen_string_literal: true

class Pom::PurchaseOrderFormValidation < ApiValidation
  validate :form_options_values

  def initialize(request_params)
    @params = request_params
    super(request_params, nil, false)
  end

  def form_options_values
    @params['form_options'].each do |form_option, value|
      next if value.blank?
      errors.add(value.to_sym, I18n.t('validation.invalid_value')) if !Pom::Constant::PO_FORM_OPTIONS_VALUES_BY_NAME[form_option].include?(value)
    end
  end
end
