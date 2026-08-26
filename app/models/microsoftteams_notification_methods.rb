# frozen_string_literal: true
module MicrosoftteamsNotificationMethods
  module TicketNotifications
    include Integrations::IntegrationHelper
    # helpdesk/ticket/callbacks.rb
    def self.included(klass)
      klass.send :after_commit, :push_group_and_agent_info, on: [:create, :update]
    end

    def push_group_and_agent_info
      return if skip_hodorbot_notification?
      notify_actions = (@model_changes.keys & Integrations::Constants::MSTEAMS_NOTIFY_ACTIONS)
      return unless notify_actions.present? && Account.current.installed_app_data(:msteams)
      info_hash = {actor_id: User.current.try(:id), act_on_id: id, act_on_class: self.class.name, action: "assignee".freeze, entity: "ticket".freeze, notify_to_group: "group"}
      SidekiqWorker.enqueue(Integrations::MsteamsNotifications, info_hash)
    end

    # Skip Group ticket assignment notifications for V2 users, as it will be handled by Freshservice now
    def skip_hodorbot_notification?
      Account.current.msteams_v2_account? || pause_integration_notifications?(account) ||
        (User.current && User.current.id == responder_id) || responder || !group || !Account.current.installed_app_data(:msteams)
    end
  end
end
