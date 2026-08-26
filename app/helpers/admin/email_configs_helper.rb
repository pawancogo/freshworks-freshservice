module Admin::EmailConfigsHelper
  EMAIL_CONFIG_WHITELIST_URL = { 'poduseast1' => "https://support.freshservice.com/a/solutions/articles/50000003961", # US
                                 'podapsouth1' => "https://support.freshservice.com/a/solutions/articles/50000003963", # IND
                                 'podapsoutheast2' => "https://support.freshservice.com/a/solutions/articles/50000003964", # AU
                                 'podeucentral1' => "https://support.freshservice.com/a/solutions/articles/50000003962" # EUC
                               }.freeze

  def success_feature_buttons
    link_to t('email_configs.new_email_settings_v2'), resource_locator('admin_email_config', :new), class: "pull-right btn btn-primary"
  end

  def failure_feature_buttons
    options = current_user.privilege?(:manage_account) ? {tag: :a, href: resource_locator('admin_email_configs', :index) } : {tag: :p}
    link_to t('email_configs.new_email_settings_v2'), "javascript:;", href: options[:href], class: "pull-right btn locked tooltip",
      disabled: "disabled", title: t('non_covered_feature_error').html_safe
  end

  def department_text
    msp_enabled? ? t('email_configs.assign_to_product_msg_msp').html_safe : t('email_configs.assign_to_product_msg').html_safe
  end

  def oauth_migrate_list
    key = Redis::RedisKeys.key(:migrate_mailbox_to_oauth, current_account.id)
    BaseRedis.smembers(key)
  end
end
