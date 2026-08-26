# frozen_string_literal: true

module Dashboard
  module ValidationConcern
    extend ActiveSupport::Concern
    include Dashboard::Constants

    private

    def validate_filter_params
      params.permit(*INDEX_FIELDS)
    end

    def accessible_permit_keys
      return Dashboard::Constants.create_fields if create?
      return unless update?
      @item.is_shared ? Dashboard::Constants.update_fields : UPDATE_FIELDS_MY_DASHBOARD
    end

    def validate_params
      validate_create_params if create?
      validate_update_params if update?
    end

    def validate_create_params
      cname_params[:is_shared] = true
      return unless valid_validator?(dashboard_validator)
      return unless valid_widget?
    end

    def validate_update_params
      cname_params[:is_shared] = true if @item.is_shared
      cname_params[:update] = true
      return unless valid_validator?(dashboard_validator)
      return unless valid_widget?
      cname_params.delete(:update)
    end

    def validate_clone_params
      cname_params.permit(*CLONE_FIELDS)
      cname_params[:is_shared] = true
      cname_params[:clone] = true
      return unless valid_validator?(dashboard_validator)
    end

    def dashboard_validator
      Dashboard::BoardValidation.new(cname_params)
    end

    def valid_validator?(validator, context = nil)
      valid = validator.valid?(context)
      render_custom_errors(validator, true) unless valid
      valid
    end

    def valid_widget?
      cname_params[:widgets].each do |widget|
        status = valid_validator?(widget_validator(widget))
        return status unless status
      end
      true
    end

    def widget_validator(widget)
      if widget['_destroy']
        widget[:action] = action_name.to_sym
        validator = Dashboard::DestroyWidgetValidation.new(widget)
        widget.delete(:action)
      elsif (WIDGET_MODULES_BY_TOKEN.keys - PARENT_WIDGETS).include?(widget['type'])
        validator = Dashboard.const_get("#{WIDGET_MODULES_BY_NAME[widget['type']].classify}Validation").new(widget)
      else
        validator = Dashboard::UnsupportedWidgetValidation.new(widget)
      end
      validator
    end

    def validate_url_params
      params.permit(*SHOW_FIELDS)
    end

    def validate_delete_params
      params.permit(*DELETE_FIELDS)
    end

    def board_delegator(item = nil, options = {})
      Dashboard::BoardDelegator.new(item, options)
    end
  end
end
