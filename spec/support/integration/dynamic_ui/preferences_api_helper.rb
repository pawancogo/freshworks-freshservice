# frozen_string_literal: true

require_relative '../base_api_helper'

module Integration
  module DynamicUi
    # Private API: /api/_/dynamic_ui/preferences/:module_type (LNB customisation)
    module PreferencesApiHelper
      include Integration::BaseApiHelper

      PREFERENCES_BASE_PATH = '/api/_/dynamic_ui/preferences'

      def dynamic_ui_preferences_path(module_type)
        "#{PREFERENCES_BASE_PATH}/#{module_type}"
      end
    end
  end
end
