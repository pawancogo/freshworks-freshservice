# frozen_string_literal: true

module TimeTracking
  module Actions
    module TimeEntryFormActions
      include TimeTracking::Constants::TimeEntryForm
      include TimeTracking::Actions::Base
      include TimeTracking::Utils

      def tt_form_custom_field_labels
        @tt_time_sheet_form ||= get_tt_time_sheet_form
        return [] unless @tt_time_sheet_form.dig(:time_tracking_form, :fields)
        custom_field_labels = []
        @tt_time_sheet_form[:time_tracking_form][:fields].each_with_object([]) do |field|
          next unless !default_field?(field)
          custom_field_labels << field[:label]
          next unless field[:type] == DROP_DOWN_FIELD
          field[:choices]&.each do |choice|
            custom_field_labels << choice[:value]
          end
        end
        custom_field_labels
      end

      private

      def get_tt_time_sheet_form
        request_api = TIME_ENTRY_FORM_REST_API[:index]
        method_name = request_api[:method]
        request_path = "#{TT_BASE_URI}/#{request_api[:rest_url]}"
        make_tt_rest_call(request_path, method_name)
      end
    end
  end
end
