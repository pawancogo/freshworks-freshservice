# frozen_string_literal: true

module FreshchatHelper

  FRESHCHAT_SMB_TAG = 'requestdemo-smb'
  PREMIUM_SUPPORT_TAG = 'premium-support'
  WIDGET_UUID_ITSM_ESM = '9319e692-bda5-43eb-a654-94a8c3e68a6e'
  WIDGET_UUID_DEFAULT  = ''

  def freshchat_widget_uuid
    account_mode = Account.current.mode.to_s.presence
    cloud_type = Account.current.cloud_type.to_s.presence
    key = [account_mode, cloud_type].compact.join('_')
    widget_map = {
      'itsm_esm' => WIDGET_UUID_ITSM_ESM
    }
    widget_map[key] || WIDGET_UUID_DEFAULT
  end


  def freshchat_tags(page = nil)
    [].tap do |tags|
      if account_state == :active
        tags << construct_account_type_tag(tag: page) if page.present?
        tags << construct_account_type_tag(tag: account_plan)
      end
      if account_state == :trial && Account.current.cloud_type.to_s != Account.current.mode.to_s
        tags << construct_account_cloud_type_tag(tag: account_state)
      else
        tags << construct_account_type_tag(tag: account_state)
      end
      tags << construct_account_type_tag
      tags << FRESHCHAT_SMB_TAG if trigger_demo_chat?
      tags << PREMIUM_SUPPORT_TAG if premium_support_enabled?
    end
  end

  def show_freshchat_support?
    return @show_freshchat_support if defined?(@show_freshchat_support)
    # Freshchat is restricted on non-prod accounts with a flag, so as to reduce the api hits to the freshchat account, pointed from our non-prod accounts
    @show_freshchat_support = (Rails.env.production? || Account.current.freshchat_enabled?) && current_user && current_user.privilege?(:admin_tasks)
  end

  def trigger_demo_chat?
    return @show_request_demo if defined?(@show_request_demo)
    @account_segment ||= current_account.segment
    @show_request_demo ||= current_account.primary_trial_account? && current_user.present? && current_user.privilege?(:admin_tasks) && @account_segment == AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb]
  end

  # Non-SMB
  def can_request_demo?
    return @can_request_demo if defined?(@can_request_demo)
    @account_segment ||= current_account.segment
    @can_request_demo ||= !current_account.demo_request? && current_user.present? && current_user.privilege?(:admin_tasks) && current_user.privilege?(:view_admin) && @account_segment != AccountConstants::ACCOUNT_SEGMENT_TYPES[:smb]
  end

  private

  def account_state
    @_fc_account_state ||= Account.current.subscription_from_cache.state.to_sym
  end

  def account_plan
    @_fc_account_plan ||= Account.current.subscription_from_cache.subscription_plan.display_name.to_sym
  end

  def premium_support_enabled?
    Account.current.account_additional_settings_from_cache.additional_settings[:premium_support_enabled].to_s.to_bool
  end

  def construct_account_type_tag(tag: nil)
    "fswebapp-#{Account.current.mode}".tap do |fc_tag|
      fc_tag << "-#{tag}" if tag.present?
    end
  end
  def construct_account_cloud_type_tag(tag: nil)
    "fswebapp-#{Account.current.mode}-#{Account.current.cloud_type}".tap do |fc_tag|
      fc_tag << "-#{tag}" if tag.present?
    end
  end
end
