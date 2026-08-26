require 'spec_helper'
RSpec.describe Helpdesk::TicketsController do
  it "before filters web tickets controller" do
    expected_filters = [:determine_pod, :activate_authlogic, :clean_temp_files, :select_shard, :unset_current_account, :unset_current_portal, :unset_shard_for_payload, :set_current_account, :reset_language, :set_shard_for_payload, :set_default_locale, :set_locale, :set_msg_id, :ensure_proper_protocol, :check_privilege, :remove_rails_2_flash_before, :check_account_state, :set_time_zone, :check_day_pass_usage, :force_utf8_params, :persist_user_agent, :set_cache_buster, :remove_pjax_param, :set_pjax_url, :set_last_active_time, :reset_language, :remove_rails_2_flash_after, :set_affiliate_cookie, :verify_authenticity_token, :build_item, :load_multiple_items, :add_to_history, :portal_check, :verify_format_and_tkt_id, :check_compose_feature, :check_trial_outbound_limit, :find_topic, :redirect_merged_topics, :run_on_replica, :save_article_filter, :run_on_db, :cache_filter_params, :load_cached_ticket_filters, :load_ticket_filter, :check_autorefresh_feature, :load_sort_order, :get_tag_name, :clear_filter, :add_requester_filter, :load_filter_params, :load_article_filter, :disable_notification, :enable_notification, :set_selected_tab, :filter_params_ids, :scoper_ticket_actions, :load_items, :set_native_mobile, :verify_ticket_permission_by_id, :load_ticket, :load_ticket_with_notes, :check_outbound_permission, :build_ticket_body_attributes, :build_ticket, :set_required_fields, :check_trial_customers_limit, :set_date_filter, :csv_date_range_in_days, :check_ticket_status, :handle_send_and_set, :validate_manual_dueby, :set_default_filter, :verify_permission, :load_email_params, :load_conversation_params, :load_reply_to_all_emails, :load_note_reply_cc, :load_note_reply_from_email, :show_password_expiry_warning, :load_related_tickets, :load_tracker_ticket, :set_adjacent_list, :fetch_item_attachments, :load_tkt_and_templates, :check_ml_feature, :load_assoc_parent, :load_associated_tickets, :print_logs]
    actual_filters = Helpdesk::TicketsController._process_action_callbacks.map do |c|
      c.filter.to_s
    end.reject do |f|
      f.starts_with?("_")
    end.compact
    expect(actual_filters.sort).to(eq(expected_filters.map(&:to_s).sort))
  end
end
