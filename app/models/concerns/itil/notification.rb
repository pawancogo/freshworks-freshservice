# frozen_string_literal: true

module Itil
  module Notification
  extend ActiveSupport::Concern
  included do
    after_commit :send_create_itil_notification, on: :create
    after_commit :send_update_itil_notification, on: :update
  end

  ASSOCIATION_ARR = [
    [:problem, 'list_incidents', 'incident'],
    [:change, 'list_problems', 'problem'],
    [:release, 'itil_changes', 'change']
   ]

  ASSOCIATION_HASH = Hash[ASSOCIATION_ARR.map { |i| [i[0], i[1]] }].freeze
  ASSOCIATION_NAMES_HASH = Hash[ASSOCIATION_ARR.map { |i| [i[0], i[2]] }].freeze

  WATCHER_ARR = [
     [:change, 'release', 'releases']
  ]

  WATCHER_HASH = Hash[WATCHER_ARR.map { |i| [i[0], i[1]] }].freeze
  WATCHER_NAMES_HASH = Hash[WATCHER_ARR.map { |i| [i[0], i[2]] }].freeze

  private

  def send_notification(method, notification_type, options = {})
    if ember_change_created_notification?(notification_type)
      # As planning fields are created after change model is saved.
      # Adding a delayed timer to trigger change created email notification and agent assigned to change notification. This will be temporary fix for planning fields not populated in email issue -> [FS-175973]
      Itil::Notifier.send_later_with_sidekiq(method, 5.seconds.from_now, notification_type, self, options)
    else
      Itil::Notifier.send_with_sidekiq(method, notification_type, self, options)
    end
  end

  def send_notification_to_associations(method, notification_type, association, notify_hash)
    Itil::Notifier.send_with_sidekiq(method, notification_type, self, association, notify_hash)
  end

  def send_watcher_notification
    user_condition = 'users.deleted = 0'
    if User.current
      user_condition += " and user_id != #{User.current.id}"
      agent_name = User.current.name
    else
      agent_name = I18n.t('itil.add_watcher.mail.supervisor')
    end
    watchers.joins(:user).where(user_condition).find_each do |watcher|
      Itil::WatcherNotifier.send_with_sidekiq(:notify_on_status_change, self, watcher, agent_name)
    end
  end

  def get_notify_hash(key)
    mail_notification[key]
  end

  def send_create_itil_notification
    begin
      notification_type = get_notify_hash(:module_created)[:notification_type]
      send_notification(:notify_module_creation, notification_type)  if
        agent_notify_enabled?(notification_type) || requester_notify_enabled?(notification_type)
      notification_type = get_notify_hash(:agent_assigned)[:notification_type]
      send_notification(:notify_module_assigned_to_agent, notification_type) if owner &&
        agent_notify_enabled?(notification_type)
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end

  def send_update_itil_notification
    begin
      notify_all_associated if(model_changes.key?(:status) && closed?)
      notify_watchers if model_changes.key?("#{WATCHER_HASH[self.class.name.demodulize.downcase.to_sym]}_id".to_sym)
      notification_type = get_notify_hash(:agent_assigned)[:notification_type]
      send_notification(:notify_module_assigned_to_agent, notification_type) if(agent_assigned? && agent_notify_enabled?(notification_type))
    rescue => e
      NewRelic::Agent.notice_error(e)
    end
  end

  # rubocop:disable Metrics/AbcSize
  def notify_all_associated
    notify_hash = get_notify_hash(:module_closed)
    model_name = self.class.name.demodulize.downcase.to_sym
    association_name = ASSOCIATION_HASH[model_name]
    send_notification(:notify_module_closure, notify_hash[:notify_agent], {recipients: owner.try(:email)}) if agent_notify_enabled?(notify_hash[:notify_agent])
    send_notification(:notify_module_closure, notify_hash[:notify_requester], {recipients: requester.email}) if requester_notify_enabled?(notify_hash[:notify_requester])
    send_watcher_notification
    send(association_name).each do |association|
      send_notification_to_associations(:notify_association_owners, notify_hash[:notify_associated_agent], association,
                                        {association_type: ASSOCIATION_NAMES_HASH[model_name], recipients: association.owner.email}) if
            association.owner && agent_notify_enabled?(notify_hash[:notify_associated_agent])
      send_notification_to_associations(
         :notify_association_owners, notify_hash[:notify_associated_requester], association,
         {association_type: ASSOCIATION_NAMES_HASH[model_name], recipients: association.requester.email}) if
                          requester_notify_enabled?(notify_hash[:notify_associated_requester])
    end
  end

  def notify_watchers
    model_name = self.class.name.demodulize.downcase.to_sym
    watcher = WATCHER_HASH[model_name]
    method = send(watcher) ? :notify_linking_associations : :notification_for_detaching_association
    notify_hash = get_notify_hash(:notify_watchers)
    notification_type = send(watcher) ? notify_hash[:linked_notification] : notify_hash[:detached_notification]
    association = send(watcher) ? send(watcher) : account.send(WATCHER_NAMES_HASH[model_name]).find_by(id:
                                     model_changes["#{watcher}_id".to_sym][0])
    send_notification_to_associations(
      method, notification_type, association, {associated_to: self.class.name.demodulize.downcase}
      ) if notify_hash.present? && association && (agent_notify_enabled?(notification_type) || requester_notify_enabled?(notification_type))
  end
  # rubocop:enable Metrics/AbcSize

  def agent_notify_enabled?(notification_type)
    e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
    e_notification.agent_notification?
  end

  def requester_notify_enabled?(notification_type)
    e_notification = workspace.email_notifications.find_by(notification_type: notification_type)
    e_notification.requester_notification?
  end

  def ember_change_created_notification?(notification_type)
    [Itil::EmailNotification::CHANGE_CREATED, Itil::EmailNotification::CHANGE_ASSIGNED_TO_AGENT].include?(notification_type) && Current.private_api?
  end
  end
end
