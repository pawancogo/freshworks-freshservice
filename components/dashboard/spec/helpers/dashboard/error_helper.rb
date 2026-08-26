# frozen_string_literal: true

module Dashboard
  module ErrorHelper
    include JsonPattern

    def request_error
      request_error_pattern('access_denied').stringify_keys
    end

    def team_dashboard_feature_error
      request_error_pattern('require_feature', feature: 'Team Dashboard').stringify_keys
    end

    def visibility_group_error
      bad_request_error_pattern('group_id', I18n.t('validation.dashboard.invalid_group')).stringify_keys
    end

    def module_type_error(widget_name)
      bad_request_error_pattern('module_type', I18n.t('validation.dashboard.widget.module_error', widget_name: widget_name)).stringify_keys
    end

    def height_error(widget_name)
      bad_request_error_pattern('height', I18n.t('validation.dashboard.widget.height_error', widget_name: widget_name)).stringify_keys
    end

    def width_error(widget_name)
      bad_request_error_pattern('width', I18n.t('validation.dashboard.widget.width_error', widget_name: widget_name)).stringify_keys
    end

    def x_error
      bad_request_error_pattern('x', 'The value provided is of type String.It should be of type Integer', {code: 'datatype_mismatch'}).stringify_keys
    end

    def y_error
      bad_request_error_pattern('y', 'The value provided is of type String.It should be of type Integer', {code: 'datatype_mismatch'}).stringify_keys
    end

    def threshold_min_error
      bad_request_error_pattern('threshold_min', 'The value provided is of type String.It should be of type Integer', {code: 'datatype_mismatch'}).stringify_keys
    end

    def threshold_alert_error
      bad_request_error_pattern('threshold_alert', 'The value provided is of type String.It should be of type Integer', {code: 'datatype_mismatch'}).stringify_keys
    end

    def color_error
      bad_request_error_pattern('color', I18n.t('validation.dashboard.widget.invalid_color')).stringify_keys
    end

    def critical_error
      bad_request_error_pattern('threshold_min', I18n.t('validation.dashboard.widget.invalid_critical_value')).stringify_keys
    end

    def filter_error(widget_name)
      bad_request_error_pattern('filter_id', I18n.t('validation.dashboard.widget.filter_error', widget_name: widget_name)).stringify_keys
    end

    def sub_filter_error
      bad_request_error_pattern('sub_filter_id', I18n.t('validation.dashboard.widget.sub_filter_error')).stringify_keys
    end

    def category_error(widget_name)
      bad_request_error_pattern('category', I18n.t('validation.dashboard.widget.category_error', widget_name: widget_name)).stringify_keys
    end

    def group_error(widget_name)
      bad_request_error_pattern('group', I18n.t('validation.dashboard.widget.group_error', widget_name: widget_name)).stringify_keys
    end

    def type_error
      bad_request_error_pattern('type', I18n.t('validation.dashboard.widget.type_error')).stringify_keys
    end

    def name_error
      bad_request_error_pattern('name', I18n.t('validation.dashboard.invalid_name')).stringify_keys
    end

    def visbility_clone_error
      bad_request_error_pattern('visibility', I18n.t('validation.dashboard.clone_visibility')).stringify_keys
    end

    def visibility_error
      bad_request_error_pattern('visibility', I18n.t('validation.dashboard.invalid_visibility')).stringify_keys
    end

    def loaded_at_error
      bad_request_error_pattern('loaded_at', I18n.t('validation.dashboard.loaded_at')).stringify_keys
    end

    def achievement_unsupported_widget
      bad_request_error_pattern('widgets', I18n.t('validation.dashboard.widget.unsupported_achievement')).stringify_keys
    end

    def id_cant_be_blank_error
      cant_be_blank('id')
    end

    def category_cant_be_blank_error
      cant_be_blank('category')
    end

    def name_cant_be_blank_error
      cant_be_blank('name')
    end

    def filter_cant_be_blank_error
      cant_be_blank('filter_id')
    end

    def group_cant_be_blank_error
      cant_be_blank('group')
    end

    def sub_filter_must_be_blank_error
      must_be_blank('sub_filter_id')
    end

    def category_must_be_blank_error
      must_be_blank('category')
    end

    def filter_must_be_blank_error
      must_be_blank('filter_id')
    end

    def group_must_be_blank_error
      must_be_blank('group')
    end

    def threshold_min_must_be_blank_error
      must_be_blank('threshold_min')
    end

    def threshold_alert_must_be_blank_error
      must_be_blank('threshold_alert')
    end

    def color_must_be_blank_error
      must_be_blank('color')
    end
    def must_be_blank(field)
      bad_request_error_pattern(field, 'must be blank').stringify_keys
    end

    def cant_be_blank(field)
      bad_request_error_pattern(field, "can't be blank").stringify_keys
    end

    def name_validation_error
      validation_error('name')
    end

    def cant_be_blank_error_mandatory_field(field)
      bad_request_error_pattern(field, 'It should not be blank as this is a mandatory field').stringify_keys
    end

    def visibility_validation_error
      validation_error('visibility')
    end

    def widget_validation_error
      validation_error('widgets')
    end

    def validation_error(field)
      bad_request_error_pattern(field, 'Unexpected/invalid field in request', {code: 'invalid_field'}).stringify_keys
    end

    def gamification_feature_error
      bad_request_error_pattern('gamification_feature_require', I18n.t('validation.dashboard.require_feature', feature: 'Gamification,Gamification Enable')).stringify_keys
    end

    def round_robin_group_error
      bad_request_error_pattern('round_robin_group_require', I18n.t('validation.dashboard.widget.round_robin_group_error')).stringify_keys
    end

    def round_robin_feature_error
      bad_request_error_pattern('round_robin_feature_require', I18n.t('validation.dashboard.require_feature', feature: 'Round Robin')).stringify_keys
    end

    def agent_availability_user_access_error
      bad_request_error_pattern('agent_availability_user_access', I18n.t('validation.dashboard.widget.unauthorized_access')).stringify_keys
    end

    def freshvisuals_feature_error
      bad_request_error_pattern('freshvisuals_feature_require', I18n.t('validation.dashboard.require_feature', feature: 'Freshvisuals')).stringify_keys
    end
  end
end
