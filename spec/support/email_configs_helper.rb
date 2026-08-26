module EmailConfigsHelper
  def create_email_config(options = {})
    email = "#{Faker::Internet.domain_word}#{rand(0..9999)}@#{@account.full_domain}" unless options[:email]
    test_email_config = FactoryBot.build(
      :email_config,
      to_email: email || options[:email],
      reply_email: options[:reply_email] || email,
      primary_role: 'true',
      name: Faker::Name.name,
      account_id: @account.id,
      active: options[:active] || 'true',
      product_id: options[:product_id],
      department_id: options[:department_id]
    )
    test_email_config.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_email_config.save(validate: false)
    test_email_config
  end

  def create_custom_mailbox(options = {})
    name = options[:name] || Faker::Name.first_name
    domain = options[:domain] || Faker::Internet.domain_word
    email = options[:email] || "#{name}@#{domain}.com"
    email_config = FactoryBot.build(:email_config, to_email: "#{domain}com#{name}@#{@account.full_domain}", reply_email: email, account_id: @account.id, active: true)
    email_config.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    attrs = email_config.attributes.except('id').merge('created_at' => Time.current, 'updated_at' => Time.current)
    EmailConfig.upsert(attrs)
    email_config = EmailConfig.find_by(account_id: @account.id, reply_email: email, to_email: "#{domain}com#{name}@#{@account.full_domain}")
    imap_mailbox = FactoryBot.build(:imap_mailbox, email_config_id: email_config.id, account_id: @account.id)
    imap_mailbox.save(validate: false)
    smtp_mailbox = FactoryBot.build(:smtp_mailbox, email_config_id: email_config.id, account_id: @account.id)
    smtp_mailbox.save(validate: false)
    email_config
  end

  def set_default_email_configs
    @name = Faker::Name.first_name
    @domain = Faker::Internet.domain_word
    @email = "#{@name}@#{@domain}.com"
  end

  def create_email_config_with_dkim_config(dkim_config = nil)
    email_config = create_email_config(reply_email: @email)
    unless dkim_config
      dkim_config = FactoryBot.build(:dkim_config, email_domain: "#{@domain}.com", account_id: @account.id)
      dkim_config.save
    end
    email_config.update(dkim_config_id: dkim_config.id)
    email_config
  end

  def smtp_mailbox_failure_params(email_config)
    {
      account_id: @account.id,
      reply_email: email_config.reply_email,
      mailbox_id: email_config.id,
      failure_count: '1',
      error: {
        code: MailboxConstants::KNOWN_ERROR_MAP.key('auth_error'),
        message: 'Authorization Failure'
      },
      status: 'failed',
      protocol_type: 'SMTP',
      internal_code: 'FW.CUST.OUT.5.007'
    }
  end

  def imap_mailbox_failure_params(email_config)
    {
      account_id: @account.id,
      pod_info: 'US',
      user_name: email_config.imap_mailbox.user_name,
      to_email: email_config.to_email,
      folder: 'inbox',
      mailbox_id: email_config.id,
      error: {
        code: MailboxConstants::KNOWN_ERROR_MAP.key('invalid_login'),
        message: 'Invalid Login'
      },
      status: 'failed',
      protocol_type: 'IMAP',
      internal_code: 'FW.CUST.IN.5.001'
    }
  end

  def outgoing_email_failure_params(options = {})
    {
      account_id: @account.id,
      ticket_id: options[:ticket_id],
      note_id: options[:note_id],
      to_email: options[:to_email],
      email_type: options[:email_type],
      event: EmailFailureConstants::FAILURE_EVENTS.first.to_s,
      'smtp-id': "<#{SecureRandom.hex(24)}>",
      internal_code: EmailFailureConstants::DROPPED_CATEGORY.key('invalid_email_dropped')
    }
  end

  def oauth_custom_mailbox_params(options = {})
    username = Faker::Internet.email
    password = Faker::Lorem.characters(number: 10)
    {
      email_config:
        {
          name: Faker::Name.name,
          reply_email: options[:username] || username,
          group_id: '',
          to_email: "#{Faker::Internet.domain_word}@#{@account.full_domain}",
          smtp_mailbox_attributes:
          {
            _destroy: '0',
            server_name: +"#{options[:smtp_server_name]}" || +'smtp.gmail.com',
            port: '587',
            use_ssl: 'true',
            user_name: +"#{options[:username]}" || +"#{username}",
            password: options[:password] || password,
            domain: +"#{options[:domain]}" || +'freshservice.com'
          },
          imap_mailbox_attributes:
          {
            _destroy: '0',
            server_name: +"#{options[:imap_server_name]}" || +'imap.gmail.com',
            port: '993',
            use_ssl: 'true',
            delete_from_server: '0',
            user_name: +"#{options[:username]}" || +"#{username}",
            password: options[:password] || password,
            folder: 'inbox'
          }
        },
      imap_oauth: options[:imap_oauth] || 'true',
      smtp_oauth: options[:smtp_oauth] || 'true',
      provider: options[:provider] || 'gmail'
    }
  end
end
