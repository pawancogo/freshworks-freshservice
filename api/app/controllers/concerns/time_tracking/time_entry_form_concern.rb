# frozen_string_literal: true

module TimeTracking
  module TimeEntryFormConcern
    extend ActiveSupport::Concern

    include TimeTracking::RenderConcern

    private

    def invoke_tt_service(form_params = params)
      handle_tt_errors do
        TimeTracking::Services::TimeEntryFormService.call(
          params: form_params,
          options: view_options,
          action: action_name.to_sym
        )
      end
    end

    def view_options
      {
        view: private_api? ? 'private_api' : 'public_api',
        root: :time_sheet_fields
      }
    end
  end
end
