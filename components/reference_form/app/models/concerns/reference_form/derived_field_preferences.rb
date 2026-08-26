# frozen_string_literal: true
module ReferenceForm
  module DerivedFieldPreferences
    extend ActiveSupport::Concern

    # Define OVERRIDABLE_FIELD_OPTIONS, OVERRIDABLE_ATTRIBUTES, DEFAULT_OPTION_OVERRIDE and DEFAULT_ATTRIBUTE_OVERRIDE constants in model this concern is included.

    included do
      before_save :set_derived_preferences, if: Proc.new { derived }
    end

    private

    def set_derived_preferences
      set_option_preferences
      set_attribute_preferences
    end

    def set_option_preferences
      current_option_preferences = derived_option_preferences
      new_option_preferences = []
      (overridable_field_options - current_option_preferences).each do |setting|
        new_option_preferences << setting if @field_options[setting] != reference_field_options[setting]
      end if reference_field_options.present?
      current_option_preferences += new_option_preferences
      @field_options['derived_option_preferences'] = current_option_preferences.to_json
    end

    def overridable_field_options
      "#{self.class.name}::OVERRIDABLE_FIELD_OPTIONS".constantize
    end

    def set_attribute_preferences
      current_attribute_preferences = derived_attribute_preferences
      new_attribute_preferences = []
      (overridable_attributes - current_attribute_preferences).each do |setting|
        new_attribute_preferences << setting if instance_variable_get("@#{setting}") != reference_attributes[setting]
      end if reference_attributes.present?
      current_attribute_preferences += new_attribute_preferences
      @field_options['derived_attribute_preferences'] = current_attribute_preferences.to_json
    end

    def overridable_attributes
      "#{self.class.name}::OVERRIDABLE_ATTRIBUTES".constantize
    end

    def reference_field_options
      return {} if reference.blank?
      reference['field_options']
    end

    def reference_attributes
      return {} if reference.blank?
      json_attributes = reference.dig('field_options', 'reference_attributes')
      json_attributes.is_a?(String) ? JSON.parse(json_attributes) : json_attributes
    end

    def derived_option_preferences
      @field_options['derived_option_preferences'].is_a?(String) ? JSON.parse(@field_options['derived_option_preferences']) : (@field_options['derived_option_preferences'] || "#{self.class.name}::DEFAULT_OPTION_OVERRIDE".constantize)
    end

    def derived_attribute_preferences
      @field_options['derived_attribute_preferences'].is_a?(String) ? JSON.parse(@field_options['derived_attribute_preferences']) : (@field_options['derived_attribute_preferences'] || "#{self.class.name}::DEFAULT_ATTRIBUTE_OVERRIDE".constantize)
    end

    def load_preferred_attributes
      @field_options = send(:field_options)
      overridable_attributes.each do |field_attribute|
        instance_variable_set("@#{field_attribute}", send(field_attribute))
      end
    end

    def override_applicable?
      derived && reference_field_options.present?
    end

    def fetch_override(attribute)
      derived_attribute_preferences.include?(attribute.to_s) ? instance_variable_get("@#{attribute}") : reference_attributes[attribute.to_s]
    end
  end
end
