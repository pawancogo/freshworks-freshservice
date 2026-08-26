# frozen_string_literal: true
module Sla
  module Escalation
    # this class is initializing for each change record, should find some way to reuse the same object as most of the things are same except entity.
    class Base
      attr_reader :entity, :sla_policy, :escalation_type, :notification_template, :escalation_attribute, :entity_public_service

      def initialize(entity:, sla_policy:, escalation_type:, notification_template:, options: {})
        @entity = entity
        @sla_policy = sla_policy
        @escalation_type = escalation_type
        @notification_template = notification_template
        @escalation_attribute = options[:escalation_attribute]
        @entity_public_service = options[:entity_public_service]
      end

      def execute
        if escalations_configured? && escalation_enabled_for_priority?
          update_escalation_level_and_notify_listeners
        else
          update_sla_values(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX) if due_by.to_fs(:db) <= current_time.to_fs(:db)
        end
      end

      private

      def update_escalation_level_and_notify_listeners
        (current_escalation_level..Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX).each do |escalation_level|
          escalation_values = escalations.try(:[], escalation_level.to_s)
          return update_sla_values(true, Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX) unless escalation_values
          break unless escalate_to_agents(escalation_values, escalation_attribute)
          Rails.logger.tagged("SLA-NOTIFICATION-FOR-#{escalation_type} Account:#{Account.current.id}") do
            Rails.logger.info "Escalated to agents for Entity #{entity.class.name} #{entity.id} and level #{escalation_level} and account #{Account.current.id}"
          end
          is_escalated_to_max_level = (escalation_level == Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
          update_sla_values(is_escalated_to_max_level, escalation_level)
        end
      end

      def escalate_to_agents(escalation_values, escalation_attribute)
        Sla::Escalation::Notify.new(escalatable: entity,
                                    escalation: escalation_values,
                                    notification_template: notification_template,
                                    escalation_attribute: escalation_attribute,
                                    options: { entity_public_service: entity_public_service }).perform
      end

      def escalation_type_without_time
        @escalation_type_without_time ||= escalation_type.to_s.gsub("_time", "").to_sym
      end

      def current_time
        Time.zone.now
      end

      def due_by
        @due_by ||= entity.safe_send(escalation_attribute)
      end

      def current_escalation_level
        (entity.escalation_level || 0) + 1
      end

      def update_sla_values(is_escalated, level)
        entity.update_sla_values('is_escalated', is_escalated, level)
      end

      def escalations
        @escalations ||= sla_policy.escalations[escalation_type_without_time]
      end

      def escalations_configured?
        escalations.present?
      end

      def escalation_enabled_for_priority?
        sla_policy.sla_details.find_by(priority: entity.priority).escalation_enabled?
      end
    end
  end
end
