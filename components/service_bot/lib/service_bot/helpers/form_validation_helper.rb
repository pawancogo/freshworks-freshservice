# frozen_string_literal: true

module ServiceBot::Helpers
  module FormValidationHelper
    extend ActiveSupport::Concern
    include ServiceBot::Constants

    included do
      include ActiveModel::Validations
      include ActiveModel::Validations::Callbacks
      include FreshserviceSdk::Msp::Model::Validations

      define_model_callbacks :initialize, only: [:after]
      after_initialize :set_instance_variable
    end

    def set_instance_variable
      @params.each_pair do |key, value|
        instance_variable_set("@#{key}", value)
      end
    end

    def validate_field(field, mandatory_field = false)
      validation_hash = get_field_validation(field, mandatory_field)
      return if validation_hash.blank?
      singleton_class.send(:attr_accessor, field.name)
      singleton_class.public_send(:validates, field.name.to_sym, validation_hash)
    end

    private

    def get_field_validation(field, mandatory_field = false)
      field_type = field.field_type.to_sym
      validation_hash = {}
      validate_date_time_field(field) if field.dom_type.to_sym == :date
      validation_hash = CUSTOM_FIELD_VALIDATES[field_type].dup if CUSTOM_FIELD_VALIDATES[field_type].present?
      validation_hash[:presence] = {message: I18n.t('answer_bot.validation_messages.required_field')} if mandatory_field || field.required
      # For required check-box field, the allowed value must be true - same behaviour in portal
      validation_hash[:inclusion] = {in: [true, 'true'], message: I18n.t('answer_bot.validation_messages.required_field')} if (mandatory_field || field.required) && field_type == :custom_checkbox
      validation_hash
    end

    def validate_date_time_field(field)
      value = (field.field_options['date_only'].to_s == 'true') ? validate_date_only_field(field) : params["#{field.name}_date".to_sym].present? && params["#{field.name}_time".to_sym].present?
      instance_variable_set("@#{field.name}", value) if value
    end

    def validate_date_only_field(field)
      assign_time_field(field)
      params["#{field.name}_date".to_sym].present?
    end

    def assign_time_field(field)
      params.merge!("#{field.name}_time" => '00:00:00Z')
    end
  end
end
