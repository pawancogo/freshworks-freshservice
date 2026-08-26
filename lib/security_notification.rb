module SecurityNotification

  private

    def notify_admins(model, subject, message_body_file, model_changes, options = {})
      options[:cur_user] = User.current unless options[:via_script].present?
      Account.current.technicians.where(email: options[:to_emails] || Account.current.notification_emails).group_by(&:language).each do |lang, admins|
        email_subject = ""
        I18n.with_locale(lang) do
          email_subject = I18n.t(subject, account_name: (options[:portal_name] || Account.current.name), contact_string: options[:contact_string], group_name: options[:group_name], agent_name: options[:requested_for]&.name, user_email: options[:user_email], service_desk_name: options[:portal_name])
        end
        options[:language] = lang
        options[:admins] = admins
        SecurityEmailNotification.send_with_sidekiq(:admin_alert_mail, model, email_subject, message_body_file, model_changes, options)
      end
    end

end
