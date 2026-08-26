# frozen_string_literal: true

module TimeTracking
  module TimeEntriesConcern
    extend ActiveSupport::Concern

    include TimeTracking::RenderConcern
    include TimeTracking::Constants::TimeEntry

    private

    def validate_tt_params
      params[cname].permit(*WorkspaceStrategies::Helpers::TimeTracking.fetch('allowed_fields'))
      timeentry_delegator = TimeTracking::TimeEntryDelegator.new(parent: @parent, params: params[cname], action: params[:action])
      render_custom_errors(timeentry_delegator, true) unless timeentry_delegator.valid?
    end

    def sanitize_tt_params
      ParamsHelper.assign_and_clean_params(SANITISE_KEYS, params[cname])
    end

    def invoke_tt_service
      handle_tt_errors do
        TimeTracking::Services::TimeEntryService.call(
          params: params,
          options: view_options,
          parent_obj: @parent,
          action: action_name.to_sym
        )
      end
    end

    def view_options
      view = action.eql?(:index) ? :index : :show
      view_name = private_api? ? "private_#{view}" : "public_#{view}"

      views = {
        index:  { view: view_name, root: :time_entries },
        create: { view: view_name, root: :time_entry },
        update: { view: view_name, root: :time_entry },
        show:   { view: view_name, root: :time_entry }
      }

      views[action] || {}
    end

    def restrict_esm_api
      head :not_found
    end

    def private_tt_api?
      private_api? && current_account.advanced_time_tracking?
    end
  end
end
