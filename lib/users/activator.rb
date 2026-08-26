module Users
  module Activator

    FRESHID_PASSWORD_POLICY_MIN_LENGTH = 8
    MAX_ITERATIONS_FOR_GENERATE_PWD = 25

    def reset_agent_password(portal = nil)
      self.clear_password_field
      deliver_password_reset_instructions!(portal)
    end


    def deliver_password_reset_instructions!(portal)
      return Freshid::V2::Models::User.deliver_reset_password_instruction(email, account.full_url) if Account.current.freshid_org_v2_enabled?
      return Freshid::ApiCalls.deliver_password_reset_instructions!(self.email, account.full_url) if self.freshid_enabled_agent?
      portal = Portal.current || account.main_portal_from_cache
      mail_config = mail_configs(portal, EmailNotification::PASSWORD_RESET)
      reset_perishable_token!
      UserNotifier.send_with_sidekiq(:password_reset_instructions, self,
        { email_body: Liquid::TemplateWrapper.parse(mail_config[:template]).render(MobileFooterUrlEmailNotifications.construct_mobile_url({ mail_config[:user_key] => self,
          'service_desk_name' => portal.name.presence || account.portal_name,
          'password_reset_url' => Rails.application.routes.url_helpers.edit_password_reset_url(perishable_token,
          host: portal.portal_url.presence || account.host, protocol: portal.url_protocol) }, mail_config[:e_notification].notification_type, agent?)),
          subject: subject_content(mail_config[:subj_template], 'portal_name', portal), reply_email: mail_config[:reply_email] || account.default_friendly_email },
                                     mail_config[:email_config] || account.primary_email_config , EmailNotification::PASSWORD_RESET)
    end

    def deliver_activation_instructions!(portal, force_notification, email_config = nil, options = {})

      if Account.current.er_conf_user_notification?
        custom_email_config = fetch_custom_email_config(Account.current.id)
        if custom_email_config.present?
          email_config = custom_email_config
          Rails.logger.info "---- Opted for custom email config for notifications :#{email_config.id}"
        end
      end
      return if forgotten?
      email_config = WorkspaceStrategies::Helpers::User.fetch('email_config_for_user_activation', self, email_config)
      portal = WorkspaceStrategies::Helpers::User.fetch('portal', portal, self)
      return if portal.blank?
      mail_config = mail_configs(portal, EmailNotification::USER_ACTIVATION, email_config, force_notification)
      return if mail_config.blank?
      # moving this to avoid unnecessary update call when notification is turned off
      reset_perishable_token! unless options&.dig(:persistence_token_reset) && perishable_token.present?
      deliver_activation_email(mail_config, portal)
    end

    def mail_configs(portal, notification_type, email_config = nil, force_notification = true , mail_config = {}, user = nil)
      mail_config[:reply_email] = email_config.present? ? email_config.friendly_email :
                        (portal.main_portal ? Account.current.default_friendly_email : portal.friendly_email)
      mail_config[:email_config] = email_config.present? ? email_config :
                         (portal.main_portal ? Account.current.primary_email_config : portal.primary_email_config)
      e_notification = get_workspace(user).email_notifications.find_by(notification_type: notification_type)
      unless user.nil?
        agent_template_for_ws(mail_config, e_notification, user)
      else
        agent_or_requester_template(mail_config, e_notification, force_notification)
      end
    end

    def agent_template_for_ws(mail_config, e_notification, user)
      return unless e_notification&.agent_notification?
      user_template = e_notification.get_agent_template(user)
      mail_config[:user_key] = 'agent'
      mail_config.merge!({ e_notification: e_notification, template: user_template.last, subj_template: user_template.first })
    end

    def deliver_agent_addition_or_removal(portal, force_notification, is_agent_addition, workspace_name, user, email_config = nil, options = {})
      portal ||= Portal.current || Account.current.main_portal_from_cache
      notification_type = is_agent_addition ? EmailNotification::AGENT_ADDED_TO_WORKSPACE : EmailNotification::AGENT_REMOVED_FROM_WORKSPACE
      mail_config = mail_configs(portal, notification_type, email_config, force_notification, {}, user)
      return if mail_config.blank?
      deliver_agent_added_or_removed_in_workspace(mail_config, portal, is_agent_addition, workspace_name, user)
    end

    def agent_or_requester_template(mail_config, e_notification, force_notification)
      if customer?
        return unless e_notification&.requester_notification? or force_notification
        user_template = e_notification.get_requester_template(self)
        mail_config[:user_key] = 'contact'
      else
        return unless e_notification&.agent_notification? or force_notification
        user_template = e_notification.get_agent_template(self)
        mail_config[:user_key] = 'agent'
      end
      mail_config.merge!({ e_notification: e_notification, template: user_template.last, subj_template: user_template.first })
    end

    def deliver_activation_email(mail_config, portal)
      subject_placeholder = WorkspaceStrategies::Helpers::User.fetch('agent_activation_subject_placeholder')
      activation_params = { email_body: Liquid::TemplateWrapper.parse(mail_config[:template]).render(mail_config[:user_key] => self,
                            'service_desk_name' => portal.name.presence || account.portal_name, 'activation_url' => generate_activation_url(portal)),
                            subject: subject_content(mail_config[:subj_template], subject_placeholder, portal) , reply_email: mail_config[:reply_email] }
      UserNotifier.send_with_sidekiq(:user_activation, self, activation_params, mail_config[:email_config] || account.primary_email_config, EmailNotification::USER_ACTIVATION)
    end

    def deliver_user_invitation!
      portal = WorkspaceStrategies::Helpers::User.fetch('portal', nil, self)
      return if portal.blank?
      email_config = nil
      reply_email = nil
      if Account.current.er_conf_user_notification?
        email_config = fetch_custom_email_config(Account.current.id)
        if email_config.present?
          reply_email = email_config.friendly_email
          Rails.logger.info "---- Opted for custom email config for notifications :#{email_config.id}"
        end
      end
      reply_email ||= portal.main_portal ? account.default_friendly_email : portal.friendly_email
      email_config ||= portal.main_portal ? account.primary_email_config : portal.primary_email_config
      e_notification = account.email_notifications.find_by(notification_type: EmailNotification::USER_INVITATION_FRESHID)
      return if customer? && !e_notification.requester_notification?
      subject_template, template = self.agent? ? e_notification.get_agent_template(self) : e_notification.get_requester_template(self)
      user_type = self.agent? ? "agent" : "requester"
      params = {
        email_body: Liquid::TemplateWrapper.parse(template).render(user_type => self, 'service_desk_name' => account.helpdesk_name, 'service_desk_url' => Rails.application.routes.url_helpers.helpdesk_formatted_dashboard_url({host: host(portal), protocol: account.url_protocol})),
        subject: subject_content(subject_template, 'portal_name', portal),
        reply_email: reply_email
      }
      UserNotifier.send_with_sidekiq(:user_invitation, self, params, email_config,  EmailNotification::USER_INVITATION_FRESHID)
    end

    def deliver_contact_activation(portal)
      portal = WorkspaceStrategies::Helpers::User.fetch('portal', portal, self)
      return if portal.blank?
      reply_email = portal.main_portal ? account.default_friendly_email : portal.friendly_email
      email_config = portal.main_portal ? account.primary_email_config : portal.primary_email_config
      unless active?
        reset_perishable_token!
        e_notification = account.email_notifications.find_by(notification_type: EmailNotification::USER_ACTIVATION)
        requester_template = e_notification.get_requester_template(self)
        UserNotifier.send_with_sidekiq(:user_activation, self,
          { email_body: Liquid::TemplateWrapper.parse(e_notification.requester_template).render('contact' => self,
              'service_desk_name' =>  portal.name.presence || account.portal_name, 'activation_url' => Rails.application.routes.url_helpers.register_url(perishable_token, host: portal.portal_url.presence || account.host, protocol: url_protocol)),
            subject: Liquid::TemplateWrapper.parse(e_notification.requester_subject_template).render ,
            :reply_email => reply_email
          },  email_config, EmailNotification::USER_ACTIVATION)
      end
    end

    def deliver_agent_added_or_removed_in_workspace(mail_config, portal, is_agent_addition, workspace_name, user)
      portal_url = portal.full_url if ::Account.current.multiple_portals_itsm_enabled?
      portal_url ||= ::Account.current.full_domain
      params = { email_body: Liquid::TemplateWrapper.parse(mail_config[:template]).render(mail_config[:user_key] => user,
                                                                                              'service_desk_name' => portal.name.presence || account.portal_name, 'workspace_name' => workspace_name, 'service_desk_url' => portal_url, 'activation_url' => portal_url),
                            subject: subject_content(Liquid::TemplateWrapper.parse(mail_config[:subj_template]).render(mail_config[:user_key] => user, 'service_desk_name' => portal.name.presence || account.portal_name, 'workspace_name' => workspace_name), 'portal_name', portal) , reply_email: mail_config[:reply_email] }
      notification_type = is_agent_addition ? EmailNotification::AGENT_ADDED_TO_WORKSPACE : EmailNotification::AGENT_REMOVED_FROM_WORKSPACE
      notification_name = is_agent_addition ? :agent_added_to_workspace : :agent_removed_from_workspace
      UserNotifier.send_with_sidekiq(notification_name, user, params, mail_config[:email_config] || Account.current.primary_email_config, notification_type)
    end

    def deliver_contact_activation_email(portal=nil)
      portal = WorkspaceStrategies::Helpers::User.fetch('portal', portal, self)
      return if portal.blank?
      reply_email = portal.main_portal ? account.default_friendly_email : portal.friendly_email
      email_config = portal.main_portal ? account.primary_email_config : portal.primary_email_config
      @user = self.user
      unless verified?
        e_notification = account.email_notifications.find_by(notification_type: EmailNotification::ADDITIONAL_EMAIL_VERIFICATION)
        return unless e_notification.requester_notification? and @user.customer?
        email = self.email
        UserNotifier.send_with_sidekiq(:email_activation, self,
            { email_body: Liquid::TemplateWrapper.parse(e_notification.requester_template).render('contact' => @user,
              'service_desk_name' => portal.name.presence || account.portal_name, 'email' => email, 'activation_url' => Rails.application.routes.url_helpers.register_new_email_url(perishable_token, host: portal.portal_url.presence || account.host, protocol: @user.url_protocol)),
            subject: subject_content(e_notification.requester_subject_template, 'service_desk_name', portal), reply_email: reply_email }, email_config, "Email Activation")
      end
    end
  
    def deliver_admin_activation
      Account.current.freshid_integration_enabled? ? enqueue_activation_email : UserNotifier.send_with_sidekiq(:admin_activation, self)
    end

    def deliver_account_activation
      Account.current.freshid_integration_enabled? ? UserNotifier.send_with_sidekiq(:account_activation, self, generate_activation_url(Portal.current || account.main_portal_from_cache)) : UserNotifier.send_with_sidekiq(:admin_activation, self)
    end

    def subject_content(template, key, portal)
      Liquid::TemplateWrapper.parse(template).render(key => portal.name.presence || account.portal_name )
    end

    def mark_verified(portal)
      portal ||= Portal.current || account.main_portal_from_cache
      redirect_url = agent? ? Rails.application.routes.url_helpers.helpdesk_formatted_dashboard_url({ host: host(portal), protocol: url_protocol }) :
                       Rails.application.routes.url_helpers.support_login_url({ host: host(portal), protocol: url_protocol })
      hash_code_resp = freshid_activation_url_for_user(portal, redirect_url, true)
      return false if hash_code_resp.blank?
      if hash_code_resp.is_error
        handle_activation_failure(hash_code_resp)
      else
        Freshid::V2::Models::UserHash.activate_user(hash_code_resp.response[:hash_code], generate_random_pwd(name, email), Account.current.organisation_domain)
      end
    end

    private

    def fetch_custom_email_config(account_id)
      redis_key = Itil::RedisKeys::USER_ACTIVATION_AND_INVITATION_CUSTOM_EMAIL_CONFIG_ID % { account_id: account_id }
      custom_email_config_id = BaseRedis.get_key(redis_key)
      return nil if custom_email_config_id.blank?
      Account.current.email_configs.find_by(id: custom_email_config_id)
    end

    def generate_activation_url(portal)
      user_portal = WorkspaceStrategies::Helpers::Portal.fetch('user_portal', self, portal)
      url = ""
      if (agent? && Account.current.freshid_enabled?) || Account.current.freshid_org_v2_enabled?
        url = freshid_activation_url_for_user(user_portal, get_redirection_url(user_portal)) if freshid_authorization.present?
        url = url.dup if url.present? && url.frozen?
        Rails.logger.error "FRESHID Activation url is empty :: uid = #{self.id}, auth = #{self.freshid_authorization.inspect}" if url.blank?
      else
        url = Rails.application.routes.url_helpers.register_url(perishable_token, host: host(user_portal), protocol: url_protocol)
      end
      url
    end

    def freshid_activation_url_for_user(portal, redirect_url, send_full_response = false)
      if Account.current.freshid_org_v2_enabled?
        target_portal = WorkspaceStrategies::Helpers::Portal.fetch('target_portal', portal)
        fid_response = Freshid::V2::Models::UserHash.create_activation_hash(freshid_uuid, redirect_url, Account.current.organisation_domain, portal.entrypoint_id, target_portal)
        return if fid_response.blank?
        if send_full_response
          fid_response
        else
          fid_response.is_error ? nil : fid_response.response[:url]
        end
      else
        Freshid::User.generate_activation_url(redirect_url, freshid_uuid)
      end
    end

    def handle_activation_failure(fid_resp)
      return false unless fid_resp.response.details.eql?('already_activated')
      self.active = true
      self.is_verified = true
      active_will_change!
      save
    end

    def host(portal)
      portal.portal_url.present? ? portal.portal_url : account.host
    end

    def get_redirection_url(portal)
      agent? ? Rails.application.routes.url_helpers.helpdesk_formatted_dashboard_url({ host: host(portal), protocol: url_protocol }) :
        Rails.application.routes.url_helpers.support_login_url({ host: host(portal), protocol: url_protocol })
    end

    def generate_random_pwd(username, email)
      iteration_cnt = BaseRedis.get_key(Redis::RedisKeys::FRSHID_MAX_ITERATIONS_FOR_GENERATE_PWD) || MAX_ITERATIONS_FOR_GENERATE_PWD
      iteration_cnt.to_i.times do
        password = SecureRandom.urlsafe_base64(FRESHID_PASSWORD_POLICY_MIN_LENGTH)
        return password if validate_password?(password, username, email)
      end
    end

    def validate_password?(password, username, email)
      return false if password.length < FRESHID_PASSWORD_POLICY_MIN_LENGTH
      return false unless password.match?(/^(?=.*[a-zA-Z])(?=.*\d)(?=.*[[:punct:]])/)
      return false if password.downcase.include?(username.downcase)
      return false if password.downcase.include?(email.downcase)
      true
    end

    # Returns the user's workspace if available; otherwise, returns the global workspace as a fallback.
    def get_workspace(user)
      get_user_workspace(user) || ::Workspace.global_workspace
    end

    def get_user_workspace(user)
      return user.client if user
      client if respond_to?(:member_workspaces)
    end
  end
end
