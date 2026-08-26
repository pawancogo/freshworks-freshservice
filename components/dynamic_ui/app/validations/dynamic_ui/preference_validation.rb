# frozen_string_literal: true

module DynamicUi
  class PreferenceValidation < ApiValidation
    attr_accessor :widgets
    attr_reader :module_type

    def initialize(params, module_type)
      @module_type = module_type
      super(params || {})
    end

    validate :validate_widgets_structure
    validate :validate_module_specific_rules, if: -> { errors[:widgets].blank? }

    private

    def validate_widgets_structure
      errors.add(:widgets, 'must be a JSON array') && return unless widgets.is_a?(Array)

      return if widgets.all? { |widget| valid_widget?(widget) }

      errors.add(:widgets, 'each widget must be a JSON object with identifier and pinned keys')
    end

    def validate_module_specific_rules
      method_name = :"validate_#{module_type}_rules"
      send(method_name)
    end

    # --- LNB-specific validations ---

    def validate_lnb_rules
      validate_lnb_identifiers
      validate_lnb_no_duplicate_identifiers
    end

    def validate_lnb_identifiers
      valid_ids = WidgetConfig.valid_ids_for(module_type)
      return unless valid_ids

      widgets.each do |w|
        id = widget_val(w, :identifier)
        errors.add(:widgets, "contains unknown identifier: #{id}") unless valid_ids.include?(id)
      end
    end

    def validate_lnb_no_duplicate_identifiers
      ids = widgets.map { |w| widget_val(w, :identifier) }
      ids.select { |id| ids.count(id) > 1 }.uniq.each do |id|
        errors.add(:widgets, "contains duplicate identifier: #{id}")
      end
    end

    def valid_widget?(widget)
      (widget.is_a?(Hash) || widget.is_a?(ActionController::Parameters)) && widget.key?(:identifier) && widget.key?(:pinned)
    end

    def widget_val(widget, key)
      widget[key] || widget[key.to_s]
    end
  end
end
