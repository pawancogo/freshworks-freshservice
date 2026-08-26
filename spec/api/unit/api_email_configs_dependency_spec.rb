require 'spec_helper'
RSpec.describe Admin::EmailConfigsController do
  it "before filters application controller" do
    expected_filters = [:determine_pod, :activate_authlogic, :clean_temp_files, :select_shard, :unset_current_account, :unset_current_portal, :unset_shard_for_payload, :set_current_account, :reset_language, :set_shard_for_payload, :set_default_locale, :set_locale, :set_msg_id, :ensure_proper_protocol, :check_privilege, :remove_rails_2_flash_before, :check_account_state, :set_time_zone, :check_day_pass_usage, :force_utf8_params, :persist_user_agent, :set_cache_buster, :remove_pjax_param, :set_pjax_url, :set_last_active_time, :reset_language, :remove_rails_2_flash_after, :set_affiliate_cookie, :print_logs, :verify_authenticity_token, :set_selected_tab, :build_object, :load_object]
    actual_filters = Admin::EmailConfigsController._process_action_callbacks.map do |c|
      c.filter.to_s
    end.reject do |f|
      f.starts_with?("_")
    end.compact
    expect(actual_filters.sort).to(eq(expected_filters.map(&:to_s).sort))
  end
  it "validations email config" do
    actual = EmailConfig.validators.map { |x| [x.class, x.attributes, x.options] }
    expected = [[ActiveModel::Validations::PresenceValidator, [:to_email, :reply_email], {}], [ActiveModel::Validations::FormatValidator, [:to_email], { :with => /\A[A-Z0-9_\.&%\+\-']+@(?:[A-Z0-9\-]+\.)+(?:[A-Z]{2,13})\z/i, :message => "is invalid" }], [ActiveRecord::Validations::UniquenessValidator, [:reply_email], { :case_sensitive => true, :scope => :account_id }], [ActiveModel::Validations::FormatValidator, [:reply_email], { :with => /\A[A-Z0-9_\.&%\+\-']+@(?:[A-Z0-9\-]+\.)+(?:[A-Z]{2,13})\z/i, :message => "is invalid" }], [ActiveRecord::Validations::UniquenessValidator, [:activator_token], { :case_sensitive => true, :allow_nil => true }]]
    expect(actual).to(eq(expected))
  end
end
