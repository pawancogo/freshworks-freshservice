# frozen_string_literal: true

class DebugLogsController < ApiApplicationController

  skip_before_action :load_object

  def logs
    @response_data = Admin::DebugLogsService.call(params: freshquery_params)
    render '/response'
  end

  private

  # we are binding this to alert_management for now, when future scope increases we can remove it and make it available everywhere
  def feature_name
    :alert_management
  end

  def freshquery_params
    params.permit(*DebugLogsConstants::DEFAULT_INDEX_FIELDS, *DebugLogsConstants::PERMITTED_PARAMS)
  end
end
