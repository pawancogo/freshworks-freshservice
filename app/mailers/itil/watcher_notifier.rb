# frozen_string_literal: true
module Itil
  class WatcherNotifier < ApplicationMailer
    layout 'email_font'

    include EmailHelper
    include Helpdesk::Utils::LocaleMethods

    def notify_new_watcher(object, watcher, agent_name, email_type = NOTIFICATION)
      e_notification = object.workspace.email_notifications.find_by(notification_type: get_notification_type_for_add_watcher(object.class.name))
      return unless e_notification.agent_notification?
      agent = watcher.user
      options = { account: object.account, object: object, agent: agent, agent_name: agent_name,
                  module_name: object.class.name.demodulize.downcase, email_type: email_type,
                  resolved_portal: ::Email::PortalResolver.resolve(resolution_type: :workspace, workspace: object.try(:workspace)) }
      set_template_options(options)
      send_watcher_email(options.merge(parse_watcher_notification_template(e_notification, options)))
    end

    def notify_watcher_on_removal(object, user)
      e_notification = object.workspace.email_notifications.find_by(notification_type: get_notification_type_for_remove_watcher(object.class.name))
      return unless e_notification.agent_notification?
      options = { account: object.account, object: object, agent: user, module_name: object.class.name.demodulize.downcase }
      set_template_options(options, false)
      send_watcher_email(options.merge(parse_watcher_notification_template(e_notification, options, false)))
    end

    def notify_on_status_change(object, watcher, agent_name)
      begin
        set_current_user_and_locale(watcher.user)
        email_config = object.reply_email_config
        set_email_config(email_config)
        @watcher = watcher
        @agent_name = agent_name
        options = {
          subject: monitor_subject(object),
          object: object,
          email_config: email_config,
          agent: watcher.user,
          account: object.account,
          header_msg: 'Notify On Status Change'
        }
        set_template_instances(options)
        mail(headers(options)) do |part|
          part.text { render 'notify_on_status_change', formats: [:text] }
          part.html { render 'notify_on_status_change', formats: [:html] }
        end
      ensure
        reset_current_user_and_locale
      end
    end

    def notify_on_reply(object, watcher, note)
      begin
        set_current_user_and_locale(watcher.user)
        email_config = object.reply_email_config
        set_email_config(email_config)
        @watcher = watcher
        @note = note
        options = {
          subject: monitor_subject(object),
          object: object,
          email_config: email_config,
          agent: watcher.user,
          account: object.account,
          header_msg: 'Notify On Reply'
        }
        set_template_instances(options)
        mail(headers(options)) do |part|
          part.text { render 'notify_on_reply', formats: [:text] }
          part.html { render 'notify_on_reply', formats: [:html] }
        end
      ensure
        reset_current_user_and_locale
      end
    end

    private

    def get_notification_type_for_add_watcher(module_class_name)
      case module_class_name
      when 'Itil::Problem'
        Itil::EmailNotification::PROBLEM_ADDED_AS_WATCHER
      when 'Itil::Change'
        Itil::EmailNotification::CHANGE_ADDED_AS_WATCHER
      when 'Itil::Release'
        Itil::EmailNotification::RELEASE_ADDED_AS_WATCHER
      end
    end

    def get_notification_type_for_remove_watcher(module_class_name)
      case module_class_name
      when 'Itil::Problem'
        Itil::EmailNotification::PROBLEM_REMOVED_AS_WATCHER
      when 'Itil::Change'
        Itil::EmailNotification::CHANGE_REMOVED_AS_WATCHER
      when 'Itil::Release'
        Itil::EmailNotification::RELEASE_REMOVED_AS_WATCHER
      end
    end

    def unsubscribe_url(account, id, module_name, portal = nil)
      host = portal&.host || account.host
      protocol = portal&.url_protocol || account.url_protocol
      "#{protocol}://#{host}/a/redirect?data=#{CGI.escape({ 'module' => module_name, 'id' => id, 'action' => 'unwatch' }.to_json)}"
    end

    def set_template_options(options, add_watcher = true)
      options.tap do |hsh|
        add_watcher ? set_add_watcher_template_option(options, hsh) : set_remove_watcher_template_option(options, hsh)
      end
    end

    def set_add_watcher_template_option(options, result)
      result[:t_options] = {
        "#{options[:module_name]}" => options[:object],
        'service_desk_name' => options[:account].portal_name,
        'watcher_name' => options[:agent].name,
        'agent_name' => options[:agent_name],
        'unsubscribe_url' => unsubscribe_url(options[:account], options[:object].display_id, options[:module_name], options[:resolved_portal])
      }
      result[:header_msg] = 'Notify New Watcher'
    end

    def set_remove_watcher_template_option(options, result)
      result[:t_options] = {
        "#{options[:module_name]}" => options[:object],
        'service_desk_name' => options[:account].portal_name,
        'watcher_name' => options[:agent].name
      }
      result[:header_msg] = 'Notify Removed Watcher'
    end

    def parse_watcher_notification_template(e_notification, options = {}, add_watcher = true)
      agent_template = e_notification.get_agent_template(options[:agent])
      agent_plain_template = e_notification.get_agent_plain_template(options[:agent])
      watcher_email_subject(options, add_watcher, agent_template).tap do |hsh|
        hsh[:body_html] = Liquid::TemplateWrapper.parse(agent_template.last)
        hsh[:body] = Liquid::TemplateWrapper.parse(agent_plain_template.gsub("{{#{options[:module_name]}.description}}", "{{#{options[:module_name]}.description_text}}"))
      end
    end

    def watcher_email_subject(options, add_watcher, agent_template)
      a_s_template = Liquid::TemplateWrapper.parse(agent_template.first)
      return { subject: a_s_template.render("#{options[:module_name]}" => options[:object], 'service_desk_name' => options[:account].portal_name, 'agent_name' => options[:agent_name]).html_safe } if add_watcher
      { subject: a_s_template.render("#{options[:module_name]}" => options[:object], 'service_desk_name' => options[:account].portal_name).html_safe }
    end

    def send_watcher_email(options = {})
      email_config = options[:object].reply_email_config
      set_email_config(email_config)
      options[:email_config] = email_config
      @body_html = options[:body_html].render(options[:t_options]).html_safe
      @body = options[:body].render(options[:t_options]).html_safe
      mail(headers(options)) do |part|
        part.text { render 'notify_watcher_addition_or_removal', formats: [:text] }
        part.html { render 'notify_watcher_addition_or_removal', formats: [:html] }
      end
    end

    def headers(options = {})
      {
        subject: options[:subject],
        to: options[:agent].email,
        from: options[:email_config].friendly_email,
        sent_on: Time.zone.now,
        REPLY_TO => '',
        AUTO_SUBMITTED => AUTO_GENERATED,
        AUTO_RESPONSE_SUPPRESS => AUTO_REPLY
      }.merge(make_header(options[:header_msg], options[:object].account_id, options[:email_type] || NOTIFICATION))
    end

    def monitor_subject(object)
      "New Activity #{object.encode_display_id} #{object.subject} "
    end

    def set_current_user_and_locale(user)
      user.make_current
      set_locale
    end

    def reset_current_user_and_locale
      User.reset_current_user
      I18n.locale = I18n.default_locale
    end

    def set_template_instances(options)
      @object = options[:object]
      @module_name = @object.class.name.demodulize.downcase
      @object_accessible_portal = ::Email::PortalResolver.resolve(resolution_type: :workspace, workspace: @object.try(:workspace))
      @unsubscribe_url = unsubscribe_url(@object.account, @object.display_id, @module_name, @object_accessible_portal)
    end
  end
end
