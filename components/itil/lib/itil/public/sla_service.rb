# frozen_string_literal: true
module Itil
  module Public
    class SlaService
      attr_reader :current_tenant, :options

      def initialize(current_tenant: Account.current, options: {})
        @current_tenant = current_tenant
        @options = options
      end

      def escalation_types_info
        @_escalation_types_info ||= escalation_types_hash.each_with_object({}) do |(type, esc_type_hash), hash|
          hash[type] = { notification_template: email_notification_templates[esc_type_hash[:notification_type]]&.first, attribute: esc_type_hash[:attribute] }
        end
      end

      def notification_types
        @_notification_types ||= escalation_types_hash.values.pluck(:notification_type)
      end

      def email_notification_templates
        @_email_notification_templates ||= current_tenant.email_notifications.where(agent_notification: true, notification_type: notification_types).group_by(&:notification_type)
      end

      def escalation_types_hash
        raise NotImplementedError
      end

      def handle_status_sla_timer_update(status_object)
        if status_object.sla_timer_off?
          handle_sla_status_off(status_object)
        else
          handle_sla_status_on(status_object)
        end
      end

      def set_sla_status_off(module_state)
        module_state.sla_timer_stopped_at ||= Time.zone.now
        module_state.save
      end

      def recompute_dueby(object)
        object.sla_service.update_due_by
        object.update_columns(due_by: object.due_by)
        object.push_association_to_central(object.changes.slice(:due_by))
      end

      def handle_sla_status_off(_)
        raise NotImplementedError
      end

      def handle_sla_status_on(_)
        raise NotImplementedError
      end
    end
  end
end
