['email_configs_helper'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module EmailConfigsTestHelper
  include EmailConfigsHelper

  def email_config_pattern(email_config, wrap_params = true, custom_mailbox = true)
    config = {
        id: email_config.id,
        name: email_config.name,
        to_email: email_config.to_email,
        reply_email: email_config.reply_email,
        active: email_config.active,
        created_at: email_config.created_at,
        updated_at: email_config.updated_at,
        primary_role: email_config.primary_role,
        group_id: email_config.group_id,
        department_id: email_config.department_id
    }
    config[:custom_mailbox] = !!email_config.custom_mailbox if custom_mailbox
    config[:workspace_id] = email_config.workspace_id
    wrap_params ? { email_config: config } : config
  end
end
