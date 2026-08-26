module APIHelper

  SKIPPED_KEYS = [:created_at, :updated_at, :id]

  def xml skipped_keys = SKIPPED_KEYS # Converts xml string to hash
    @xml ||= deep_skip_keys(Hash.from_trusted_xml(response.body).deep_symbolize_keys, skipped_keys)
  end

  def json skipped_keys = SKIPPED_KEYS # Converts json string to hash
    @json ||= deep_skip_keys(JSON.parse(response.body).deep_symbolize_keys, skipped_keys)
  end

  def deep_skip_keys array_or_hash, skipped_keys
    if array_or_hash.is_a? Hash
      array_or_hash.each do |key, value|
        array_or_hash.delete(key) if skipped_keys.include? key
        array_or_hash[key] = deep_skip_keys(value, skipped_keys) if(value.is_a?(Hash) || value.is_a?(Array))
      end
    end
    if array_or_hash.is_a? Array
      array_or_hash.each do |element|
        element = deep_skip_keys(element, skipped_keys) if(element.is_a?(Hash) || element.is_a?(Array))
      end
    end
    array_or_hash
  end

  def clear_xml
    @xml = nil
  end

  def clear_json
    @json = nil
  end

  def clear_xml_and_json
    clear_xml
    clear_json
  end

  TICKET_ATTRIBS = %w[cc_email created_at deleted description description_html display_id due_by email_config_id frDueBy fr_escalated group_id id isescalated notes owner_id priority requester_id responder_id source spam status subject ticket_type to_email updated_at status_name requester_status_name priority_name source_name requester_name responder_name to_emails product_id attachments custom_field tags planned_effort planned_end_date planned_start_date]

  NOTE_ATTRIBS = %w(body body_html created_at deleted id incoming private source updated_at user_id attachments support_email meta_info)

  TICKET_UPDATE_ATTRIBS = %w[deleted display_id subject status_name requester_status_name priority_name source_name requester_name responder_name to_emails product_id planned_effort planned_end_date planned_start_date]

  CONTACT_ATTRIBS = %w(active address created_at customer_id deleted description email external_id fb_profile_id helpdesk_agent id job_title language mobile name phone time_zone twitter_id updated_at company_id custom_field vip_user)
 
  COMPANY_ATTRIBS  = ["created_at", "cust_identifier", "description", "domains", "id", "name", "note", "sla_policy_id", "updated_at","custom_field"]

  AGENT_USER_ATTRIBS =  ["active", "address", "created_at", "customer_id", "deleted", "description", "email", "external_id", "fb_profile_id", "helpdesk_agent", "id", "job_title", "language", "mobile", "name", "phone", "time_zone", "twitter_id", "updated_at", "company_id"]

  FORUM_CATEGORY_ATTRIBS = ["created_at", "description", "id", "name", "position", "updated_at"]

  FORUM_ATTRIBS = ["description", "description_html", "forum_category_id", "forum_type", "forum_visibility", "id", "name", "position", "posts_count", "topics_count"]

  MONITOR_ATTRIBS = ["active" ,"id","monitorable_id","monitorable_type","portal_id","user_id"]

  TOPIC_ATTRIBS = ["account_id", "created_at", "delta", "forum_id", "hits", "id", "import_id", "last_post_id", "locked", "merged_topic_id", "posts_count", "published", "replied_at", "replied_by", "stamp_type", "sticky", "title", "updated_at", "user_id", "user_votes"]

  POST_ATTRIBS = ["answer", "body", "body_html", "created_at", "forum_id", "id", "published", "spam", "topic_id", "trash", "updated_at", "user_id"]

  SOLUTION_CATEGORY_ATTRIBS = %w(created_at description id is_default name position updated_at additional_data workspace_id deleted)

  SOLUTION_FOLDER_ATTRIBS = %w(category_id created_at description id is_default name position updated_at visibility additional_data workspace_id ancestry deleted portal_access_mode)

  SOLUTION_ARTICLE_ATTRIBS = %w(art_type bool_01 created_at datetime_01 delta desc_un_html description folder_id hits id int_01 int_02 int_03 language modified_at modified_by position seo_data status string_01 string_02 thumbs_down thumbs_up title updated_at user_id tags folder parent_id outdated workspace_id source deleted)

  SURVEY_ATTRIBS = ["agent_id", "created_at", "customer_id", "group_id", "id", "rating", "response_note_id", "survey_id", "surveyable_id", "surveyable_type", "updated_at"]

  TIME_ENTRY_ATTRIBS = ["billable", "created_at", "executed_at", "id", "note", "start_time", "timer_running", "updated_at", "user_id", "workable_type", "ticket_id", "agent_name", "timespent", "agent_email", "customer_name", "contact_email"]
  GROUP_ATTRIBS = %w(assign_time business_calendar_id created_at description escalate_to id name ticket_assign_type updated_at agents observer_notification restricted ocs_schedule_id approval_required workspace_id api_name created_by updated_by)

  USER_ATTRIBS = %w(active address created_at deleted description email external_id fb_profile_id helpdesk_agent id job_title language mobile name phone time_zone twitter_id updated_at vip_user)

  AGENT_ATTRIBS = %w[active_since available created_at id occasional points scoreboard_level_id signature signature_html ticket_permission updated_at user_id user api_name created_by updated_by]

  CONTACT_FIELDS_ATTRIBS = %w[created_at deleted editable_in_portal editable_in_signup field_options id label label_in_portal name position required_for_agent required_in_portal updated_at visible_in_portal field_type choices required_for_admin editable_by_admin visible_in_agent_portal editable_in_agent_portal required_in_agent_portal field_group api_name created_by updated_by user_field_group_id old_column_name]

  COMPANY_FIELDS_ATTRIBS = ["created_at", "deleted", "field_options", "id", "label", "name", "position", "required_for_agent", "updated_at", "field_type", "choices"]

  ROLE_ATTRIBS = %w[created_at default_role description id name updated_at role_type api_name created_by updated_by]

  TICKET_FIELDS_ATTRIBS = %w(created_at default description editable_in_portal field_options field_type flexifield_def_entry_idid import_id label label_in_portal level name parent_id position prefered_ff_col required required_for_closure required_in_portal state updated_at visible_in_portal choices nested_ticket_fields)

  CATALOG_INDEX_KEYS = ["items", "categories"]

  CATALOG_SHOW_KEYS = ["item", "additional_item", "fields"]

  TICKET_INDEX_KEYS = ["helpdesk_ticket", "user", "account", "subscription", "last_reply", "last_forward", "ticket_properties", "reply_template"]

  ANNOUNCEMENT_SHOW_KEYS = [ "created_at", "id", "planned_end_date", "planned_start_date", "title", "posted_by", "user_avatar", "description", "posts", "total_entries", "total_pages", "current_page", "asset_host_url"]

  ANNOUNCEMENT_INDEX_KEYS = [ "announcements", "total_entries", "total_pages", "current_page", "asset_host_url"]

  APPROVAL_INDEX_KEYS = ["approvals", "total_entries", "total_pages", "current_page", "count"]

  ITEMS_PURCHASE_ORDER_KEYS = ["subject", "display_id", "human_display_id"]

  ITEMS_SHOW_SR_KEYS = ["catalog_item", "requester_search_enabled"]

  ITEMS_SHOW_SR_KEYS_WITH_ADDITIONAL_PARAM = ITEMS_SHOW_SR_KEYS - ["requester_search_enabled"]

  SEARCH_ITEMS_KEYS = ['id', 'name', 'display_id', 'short_description', 'cost_for_portal', 'cost_visibility', 'quantity_visibility', 'attachment_visibility', 'cc_enabled?', 'cc_only_company?', 'icon_url', 'attachment_mandatory']

  ITEMS_SUMMARY_KEYS = ['id', 'name', 'display_id', 'short_description', 'cost_for_portal', 'cost_visibility', 'quantity_visibility', 'attachment_visibility', 'cc_enabled?', 'cc_only_company?', 'attachment_mandatory']
  
  ADDITIONAL_ITEM_KEYS = ITEMS_SUMMARY_KEYS + ["icon_url", "mandatory"]
end
