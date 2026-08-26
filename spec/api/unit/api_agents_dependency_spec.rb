require 'spec_helper'
RSpec.describe AgentsController do
  it "before filters agents controller" do
    expected_filters = [:determine_pod, :activate_authlogic, :clean_temp_files, :select_shard, :unset_current_account, :unset_current_portal, :unset_shard_for_payload, :set_current_account, :reset_language, :set_shard_for_payload, :set_default_locale, :set_locale, :set_msg_id, :ensure_proper_protocol, :check_privilege, :remove_rails_2_flash_before, :check_account_state, :set_time_zone, :check_day_pass_usage, :force_utf8_params, :persist_user_agent, :set_cache_buster, :remove_pjax_param, :set_pjax_url, :set_last_active_time, :reset_language, :remove_rails_2_flash_after, :set_affiliate_cookie, :print_logs, :verify_authenticity_token, :load_object, :ssl_check, :can_assume_identity, :load_roles, :load_groups, :check_demo_site, :restrict_current_user, :check_current_user, :check_agent_limit, :check_agent_limit_on_update, :validate_params, :can_edit_roles_and_permissions, :set_selected_tab, :set_native_mobile]
    actual_filters = AgentsController._process_action_callbacks.map { |c| c.filter.to_s }.reject do |f|
      f.starts_with?("_")
    end.compact
    expect(actual_filters.sort).to(eq(expected_filters.map(&:to_s).sort))
  end
  it "validations agent" do
    actual = Agent.validators.map { |x| [x.class, x.attributes, x.options] }
    expected = [[ActiveRecord::Validations::PresenceValidator, [:user_id], {}]]
    expect(actual).to(eq(expected))
  end
end
