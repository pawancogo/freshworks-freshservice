require 'spec_helper'
RSpec.describe Helpdesk::TimeSheetsController do
  it "before filters web time sheets controller" do
    expected_filters = [:determine_pod, :activate_authlogic, :clean_temp_files, :select_shard, :unset_current_account, :unset_current_portal, :unset_shard_for_payload, :set_current_account, :reset_language, :set_shard_for_payload, :set_default_locale, :set_locale, :set_msg_id, :ensure_proper_protocol, :check_privilege, :remove_rails_2_flash_before, :check_account_state, :set_time_zone, :check_day_pass_usage, :force_utf8_params, :persist_user_agent, :set_cache_buster, :remove_pjax_param, :set_pjax_url, :set_last_active_time, :reset_language, :remove_rails_2_flash_after, :set_affiliate_cookie, :print_logs, :verify_authenticity_token, :load_time_entry, :load_ticket, :create_permission, :validate_params, :timer_permission, :verify_permission, :check_agents_in_account, :set_native_mobile]
    actual_filters = Helpdesk::TimeSheetsController._process_action_callbacks.map do |c|
      c.filter.to_s
    end.reject do |f|
      f.starts_with?("_")
    end.compact
    expect(actual_filters.sort).to(eq(expected_filters.map(&:to_s).sort))
  end
  it "validations time sheet" do
    actual = Helpdesk::TimeSheet.validators.map { |x| [x.class, x.attributes, x.options] }
    expected = []
    expect(actual).to(eq(expected))
  end
end
