# frozen_string_literal: true
module Sla
  class Executor
    attr_reader :current_tenant, :options, :module_type

    def initialize(current_tenant: Account.current, options: {})
      @current_tenant = current_tenant
      @options = options
      @module_type = options[:module_type]
      set_agent_group_list
    end

    def perform
      escalation_types_info.each do |escalation_type, escalation_type_info|
        next unless escalation_type_info[:notification_template]
        enumerator = escalation_type_enumerator(escalation_type)
        enumerator.each do |entity|
          Sla::Escalation::Base.new(entity: entity,
                                    sla_policy: matching_sla(entity), escalation_type: escalation_type,
                                    notification_template: escalation_type_info[:notification_template],
                                    options: { escalation_attribute: escalation_type_info[:attribute], entity_public_service: entity_public_service }).execute
        end
      end
    end

    def update_sla_violation_flags
      Rails.logger.info("Updating #{module_type.to_s.camelize} SLA violation flags for account #{Account.current.id}")
      enumerator = entity_public_service.entities_enumerator_for_violation_flags
      enumerator.each do |record|
        Sharding.run_on_primary do
          record.set_sla_violation_flag(manual_workflow_trigger: Account.current.er_system_events?, current_transaction: 'update', sneaky_save: true)
        end
      end
    end

    private

    def matching_sla(entity)
      sla_policies[entity.sla_policy_id] || default_sla_policy
    end

    def escalation_type_enumerator(escalation_type)
      escalation_klass = "Sla::Escalation::Types::#{escalation_type.to_s.camelize}".constantize
      escalation_klass.new(
        current_tenant: current_tenant,
        entity_public_service: entity_public_service
      ).perform
    end

    def set_agent_group_list
      Current.agent_group_list = notified_agents_from_groups
    end

    def notified_agents_from_groups
      @notified_agents_from_groups ||= begin
                                         result = {}
                                         sla_policies.each_with_object(result) do |(_id, sla), hash|
                                           calculate_agent_list(sla, hash)
                                         end
                                         calculate_agent_list(default_sla_policy, result) if default_sla_policy.present?
                                         result
                                       end
    end

    def calculate_agent_list(sla, hsh)
      sla.escalations.each do |_type, esc_details|
        esc_details.each do |_level, details|
          if details["ag_list"].present? && (agent_group_list = (details["ag_list"] - hsh.keys)).any?
            common_condition = { groups: { id: agent_group_list } }
            condition = { groups: { observer_notification: [true] } }
            or_condition = { agent_groups: { observer: false }, groups: { observer_notification: [false] } }
            agents_data = current_tenant.agent_groups.left_joins(:group).where(common_condition).where(condition).or(current_tenant.agent_groups.left_joins(:group).where(common_condition).where(or_condition)).pluck("groups.id, agent_groups.user_id")
            agents_data.compact.each { |group_id, user_id| ((hsh[group_id] ||= []) << user_id).uniq! }
          end
        end
      end
    end

    def default_sla_policy
      @default_sla_policy ||= current_tenant.sla_policies.send("#{module_type}_default")
    end

    def sla_policies
      @sla_policies ||= current_tenant.sla_policies.send("#{module_type}").rule_based.active.group_by(&:id).transform_values(&:first)
    end

    def escalation_types_info
      @email_notification_template_based_on_type ||= entity_public_service.escalation_types_info
    end

    def entity_public_service
      @entity_public_service ||= "#{module_type.to_s.camelize}::Public::SlaService".constantize.new(current_tenant: current_tenant)
    end
  end
end
