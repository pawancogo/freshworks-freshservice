# frozen_string_literal: true

module Escalation
  module Xla
    class Base
      include ::BaseLevelAgreement::NotifyHelper

      attr_reader :entity_id, :entity, :policy, :escalation_config, :email_notification, :xla_score,
        :current_escalation_level

      def initialize(entity_id:)
        @entity_id = entity_id
        @entity = load_entity_from_scoper
      end

      def call
        Rails.logger.info(
          "[Escalation] module_type=#{module_type.inspect} policy_type=#{policy_type.inspect} " \
          "entity_id=#{entity_id} account_id=#{Account.current.id} class=#{self.class.name}"
        )
        load_escalation_context!
        return if skip_escalation_run?

        breached_levels = calculate_breached_levels(escalation_config, xla_score)
        return if breached_levels.blank?
        newly_breached_level = breached_levels.find { |lvl| lvl > current_escalation_level.to_i }
        return if newly_breached_level.blank?

        (newly_breached_level..breached_levels.max).each { |level| send_escalation_email(escalation_level: level) }
        persist_escalation_state(breached_levels.max)
      end

      private

      def escalation_notification_type
        raise NotImplementedError, "#{self.class.name} must implement #escalation_notification_type"
      end

      def scoper
        raise NotImplementedError, "#{self.class.name} must implement #scoper"
      end

      def module_type
        raise NotImplementedError, "#{self.class.name} must implement #module_type"
      end

      def policy_type
        raise NotImplementedError, "#{self.class.name} must implement #policy_type"
      end

      def load_escalation_context!
        return if entity.blank?

        xla_detail = entity.xla_detail
        return if xla_detail.blank?
        @policy = fetch_xla_policy(xla_detail.xla_policy_id)
        @escalation_config = policy[:escalations]
        @xla_score = xla_detail.xla_score
        @current_escalation_level = xla_detail.xla_escalation_level
        @email_notification = load_email_notification
      end

      def skip_escalation_run?
        return true if escalation_config.blank?
        return true if xla_score.nil?

        false
      end

      def load_email_notification
        ::Itil::EmailNotification.find_by(
          account_id: Account.current.id,
          workspace_id: entity.workspace_id,
          notification_type: escalation_notification_type
        )
      end

      def escalation_rule_for_level(level)
        raw = escalation_config[level.to_s]
        return unless raw.is_a?(Hash)

        {
          agents_id: Array(raw['agents_id']).map(&:to_i),
          ag_list: Array(raw['ag_list']).map(&:to_i)
        }
      end

      def calculate_agents_from_groups(escalation)
        Helpers::GroupAgentResolution.calculate_agents_for_xla_level(
          escalation,
          entity: entity,
          escalation_config: escalation_config
        )
      end

      def send_escalation_email(escalation_level:)
        return if !email_notification.agent_notification

        escalation = escalation_rule_for_level(escalation_level)
        return if escalation.blank?

        agent_ids = calculate_agents_to_be_notified(escalation, entity)
        agents = entity.account.agents_from_cache.filter_map { |a| a.user if agent_ids.include?(a.user_id) }
        return if agents.blank?

        Rails.logger.info("[Escalation] Escalating for level-#{escalation_level} | recipient_count=#{agents.size}")
        ::SlaNotifier.send_email(entity, agents, email_notification.notification_type, '')
      rescue StandardError => e
        Rails.logger.error("[Escalation] XLA send_escalation_email failed #{e.class}: #{e.message} #{e.backtrace&.join("\n")}")
      end

      def persist_escalation_state(level)
        detail = entity.xla_detail
        detail.update_columns(xla_escalation_level: level, xla_escalated: 1)
      end

      def fetch_xla_policy(xla_policy_id)
        ::Policy::Public::PolicyFetcherService.new(
          policy_id: xla_policy_id,
          module_type: module_type,
          policy_type: policy_type
        ).call
      end

      def load_entity_from_scoper
        scoper.find_by(id: entity_id, account_id: Account.current.id)
      end

      def calculate_breached_levels(config, xla_score)
        config.each_with_object([]) do |(level, rule), levels|
          threshold_score = rule['score']

          levels << level.to_i if xla_score < threshold_score
        end
      end
    end
  end
end
