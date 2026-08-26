# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Dashboard
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      include ::Dashboard::Constants

      private

      def allowed_keys
        @allowed_keys ||= %i[onboarding_widgets offboarding_widgets visibility_fields user_visibility journey_widgets journey_request_activities_widgets].freeze
      end

      def msp_onboarding_widgets
        @msp_onboarding_widgets ||= []
      end

      def itsm_onboarding_widgets
        [
          {
            name: I18n.t('support.employee_onboarding.open_request'), width: 1, height: 1, x: 0, y: 7,
            module_type: MODULE_NAME_VS_TYPE[:onboarding],
            filter_id: 'my_open', threshold_min: 30, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
          },
          {
            name: I18n.t('support.employee_onboarding.request_initiated_by'), width: 2, height: 3, x: 2, y: 6,
            module_type: MODULE_NAME_VS_TYPE[:onboarding],
            filter_id: 'all', category: 'requester_id', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['barchart']
          }
        ].deep_freeze
      end

      def msp_offboarding_widgets
        @msp_offboarding_widgets ||= []
      end

      def itsm_offboarding_widgets
        [
          {
            name: I18n.t('support.employee_offboarding.open_request'), width: 1, height: 1, x: 1, y: 7,
            module_type: MODULE_NAME_VS_TYPE[:offboarding],
            filter_id: 'my_open', threshold_min: 30, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
          },
          {
            name: I18n.t('support.employee_offboarding.request_initiated_by'), width: 2, height: 3, x: 4, y: 4,
            module_type: MODULE_NAME_VS_TYPE[:offboarding],
            filter_id: 'all', category: 'requester_id', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['barchart']
          }
        ].deep_freeze
      end

      def msp_journey_widgets
        @msp_journey_widgets ||= []
      end

      def itsm_journey_widgets
        [
          {
            name: I18n.t('js_translations.journeys.filter_views.in_progress'), width: 1, height: 1, x: 0, y: 8,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress', threshold_min: 30, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard']
          },
          {
            name: I18n.t('js_translations.journeys.widgets.in_progress_requests_by_status'), width: 2, height: 3, x: 4, y: 7,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress', category: 'status', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart']
          },
          {
            name: I18n.t('js_translations.journeys.widgets.in_progress_requests_by_type'), width: 2, height: 3, x: 4, y: 10,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress', category: 'type', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart']
          }
        ].deep_freeze
      end

      def msp_journey_request_activities_widgets
        @msp_journey_activities_widgets ||= []
      end

      def itsm_journey_request_activities_widgets
        [
          {
            name: I18n.t('js_translations.journey_activities.filter_views.in_progress_activities'), width: 1, height: 1, x: 1, y: 8,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress_activities', threshold_min: 30, widget_type: WIDGET_MODULE_TOKEN_BY_NAME['scorecard'],
            sub_module_type: JOURNEY_ACTIVITY_TYPE
          },
          {
            name: I18n.t('js_translations.journeys.widgets.in_progress_activities_by_status'), width: 2, height: 3, x: 0, y: 9,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress_activities', category: 'status', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart'],
            sub_module_type: JOURNEY_ACTIVITY_TYPE
          },
          {
            name: I18n.t('js_translations.journeys.widgets.in_progress_activities_by_type'), width: 2, height: 3, x: 2, y: 9,
            module_type: MODULE_NAME_VS_TYPE[:journey],
            filter_id: 'in_progress_activities', category: 'type', widget_type: WIDGET_MODULE_TOKEN_BY_NAME['piechart'],
            sub_module_type: JOURNEY_ACTIVITY_TYPE
          }
        ].deep_freeze
      end

      def itsm_visibility_fields
        VISIBILITY_FIELDS
      end

      def msp_visibility_fields
        @msp_visibility_fields ||= [visibility: [:visibility, :group_id]].deep_freeze
      end

      # Currently used only in the dashboard.
      # If reused elsewhere, move to a suitable helper.
      def itsm_user_visibility
        Admin::UserAccess::VISIBILITY_NAMES_BY_KEY
      end

      def msp_user_visibility
        @msp_user_visibility ||= Admin::UserAccess::VISIBILITY_NAMES_BY_KEY.reject { |key, _| key == 4 }
      end
    end
  end
end
