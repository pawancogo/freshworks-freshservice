module Ticket::TicketNotifications
	def self.included(base)
		base.send :include, InstanceMethods
	end

	module InstanceMethods

    include ::Ticket::TicketField::TicketStatus
    include Helpdesk::Utils::LocaleMethods
		
		# rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
		def autoreply
      #dont send email if user creates ticket by "save and close"
      return if spam? || deleted? || self.skip_notification? || !closed_at.nil? 
      notify_by_email(EmailNotification::NEW_TICKET)
      notify_by_email_without_delay(EmailNotification::TICKET_ASSIGNED_TO_GROUP) if group and !group_id_changed?
      notify_by_email_without_delay(EmailNotification::TICKET_ASSIGNED_TO_AGENT) if responder and !responder_id_changed?
      
      unless status_changed?
        return notify_by_email_without_delay(EmailNotification::TICKET_RESOLVED) if resolved?
        return notify_by_email_without_delay(EmailNotification::TICKET_CLOSED) if closed?
      end
    end
		# rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def notify_on_update
    return if spam? || deleted?
    notify_by_email(EmailNotification::TICKET_ASSIGNED_TO_GROUP) if previous_changes.key?(:group_id) && group
    notify_by_email(EmailNotification::TICKET_ASSIGNED_TO_AGENT) if send_agent_assigned_notification?
    return if RequestStore.store[:ticket_bulk_closure]
    return unless previous_changes.key?(:status)
    return if skip_ob_notification?
    if status == RESOLVED
      notify_by_email(EmailNotification::TICKET_RESOLVED)
      notify_watchers(RESOLVED)
      notify_sharers_by_email(EmailNotification::TICKET_RESOLVED_CC)
      return
    end
    return unless status == CLOSED
    notify_by_email(EmailNotification::TICKET_CLOSED)
    notify_watchers(CLOSED)
    notify_sharers_by_email(EmailNotification::TICKET_CLOSED_CC)
  end

  def skip_ob_notification?
    self.onboarding? && self.minor_ticket? && self.major_ticket.onboarding_request
  end

  def notify_watchers(status)
    st = Account.current.ticket_status_values_from_cache.detect { |s| s.status_id == status }
    user_condition = 'users.deleted = 0'
    is_system_user = false
    if User.current
      user_condition.concat(" and user_id != #{User.current.id}")
      agent_name = User.current.name
    else
      is_system_user = true
    end
    subscriptions.joins(:user).where(user_condition).each do |subscription|
      set_user_locale(subscription.user)
      status_name = Helpdesk::TicketStatus.translate_status_name(st, 'name')
      agent_name = I18n.t('helpdesk.tickets.add_watcher.mail.supervisor') if is_system_user
      Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_on_status_change, self, subscription, status_name, agent_name)
    ensure
      I18n.locale = I18n.default_locale
    end
  end

  def notify_by_email_without_delay(notification_type)
    Helpdesk::TicketNotifier.notify_by_email(notification_type, self) if notify_enabled?(notification_type)
  end
  
  def notify_by_email(notification_type)
    if notify_enabled?(notification_type)
      if (self.requester.language != nil)
        if self.send_and_set
          Helpdesk::TicketNotifier.send_later_with_sidekiq(:notify_by_email, 90.seconds.from_now, notification_type, self)
        else
          Helpdesk::TicketNotifier.send_with_sidekiq(:notify_by_email, notification_type, self)
        end
      else
        Helpdesk::TicketNotifier.send_later_with_sidekiq(:notify_by_email, 5.minutes.from_now, notification_type, self) 
      end
    end  
  end

  def notify_sharers_by_email(notification_type)
    return unless notify_enabled?(notification_type)
    if requester.language != nil
      if send_and_set
        Helpdesk::TicketNotifier.send_later_with_sidekiq(:notify_sharers, 90.seconds.from_now, notification_type, self, User.current&.id)
      else
        Helpdesk::TicketNotifier.send_with_sidekiq(:notify_sharers, notification_type, self, User.current&.id)
      end
    else
      Helpdesk::TicketNotifier.send_later_with_sidekiq(:notify_sharers, 5.minutes.from_now, notification_type, self, User.current&.id)
    end
  end

  def notify_enabled?(notification_type)
    e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
    return false if e_notification.blank?

    e_notification.requester_notification? or e_notification.agent_notification?
  end

	end
end
