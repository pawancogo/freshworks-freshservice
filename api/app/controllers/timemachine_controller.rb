# frozen_string_literal: true

class TimemachineController < ApiApplicationController
  skip_around_action :select_shard
  skip_before_action :check_session, :check_privilege, :set_time_zone, :verify_authenticity_token, :ensure_proper_protocol, :set_current_account, :check_account_state, :redirect_to_workspace_selection
  skip_before_action :check_day_pass_usage, raise: false
  skip_before_action :load_objects, :build_object, :load_object, raise: false
end
