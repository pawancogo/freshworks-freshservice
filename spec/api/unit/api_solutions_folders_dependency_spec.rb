require 'spec_helper'
RSpec.describe Solution::FoldersController do
  it "before filters solutions folders controller" do
    expected_filters = [:determine_pod, :activate_authlogic, :clean_temp_files, :select_shard, :unset_current_account, :unset_current_portal, :unset_shard_for_payload, :set_current_account, :reset_language, :set_shard_for_payload, :set_default_locale, :set_locale, :set_msg_id, :ensure_proper_protocol, :check_privilege, :remove_rails_2_flash_before, :check_account_state, :set_time_zone, :check_day_pass_usage, :force_utf8_params, :persist_user_agent, :set_cache_buster, :remove_pjax_param, :set_pjax_url, :set_last_active_time, :reset_language, :remove_rails_2_flash_after, :set_affiliate_cookie, :print_logs, :verify_authenticity_token, :language, :set_modal, :sanitize_item_id, :portal_check, :set_selected_tab, :load_meta, :validate_and_set_customers, :set_parent_for_old_params, :old_category, :check_new_category, :bulk_update_category, :clear_cache]
    actual_filters = Solution::FoldersController._process_action_callbacks.map do |c|
      c.filter.to_s
    end.reject do |f|
      f.starts_with?("_")
    end.compact
    expect(actual_filters.sort).to(eq(expected_filters.map(&:to_s).sort))
  end
  it "validations solution folder" do
    actual = Solution::Folder.validators.map { |x| [x.class, x.attributes, x.options] }
    expected = [[ActiveModel::Validations::PresenceValidator, [:name], {}], [ActiveRecord::Validations::UniquenessValidator, [:language_id], { :case_sensitive => true, :scope => ([:account_id, :parent_id]), :if => "!solution_folder_meta.new_record?" }]]
    expect(actual).to(eq(expected))
  end
end
