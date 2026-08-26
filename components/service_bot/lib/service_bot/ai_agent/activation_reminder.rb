# frozen_string_literal: true

module ServiceBot
  module AiAgent
    class ActivationReminder
      include Helpdesk::Utils::LocaleMethods

      def initialize(params)
        @params = params.with_indifferent_access
        @account = Account.current
      end

      def call
        return unless testing_config_service.testing_mode_enabled? && reminder_count.positive?

        send_reminder_email
        set_next_activation_reminder
      end

      private

      def send_reminder_email
        admins.each do |agent|
          Itil::Notifier.send_with_sidekiq(:ai_agent_activation_reminder_email, @account, options(agent))
        end
      end

      def admins
        @admins ||= @account.admin_task_agents.uniq
      end

      def options(agent)
        {
          locale: set_user_locale(agent),
          subject: subject,
          recipient: agent.email,
          body: {
            content: content,
            user_name: agent.name,
            platform: platform_name,
            ai_agent_name: ai_agent&.name
          }
        }
      end

      def content
        key = case reminder_count
        when 1 then 'body_15_days'
        when 2 then 'body_30_days'
        else 'body_45_days_or_later'
        end
        I18n.t("integrations.ai_agent.activation_reminder.#{key}", ai_agent_name: ai_agent&.name).html_safe
      end

      def subject
        key = case reminder_count
        when 1 then 'subject_15_days'
        when 2 then 'subject_30_days'
        else 'subject_45_days_or_later'
        end
        I18n.t("integrations.ai_agent.activation_reminder.#{key}")
      end

      def set_next_activation_reminder
        testing_config_service.set_activation_reminder(reminder_count + 1) if reminder_count < 3
      end

      def reminder_count
        @reminder_count ||= @params[:reminder_count].to_i
      end

      def testing_config_service
        @testing_config_service ||= ServiceBot::AiAgent::Services::TestingConfigService.new(
          channel_type: platform,
          channel_instance_id: @params[:channel_instance_id],
          ai_agent_id: @params[:ai_agent_id]
        )
      end

      def ai_agent
        @ai_agent ||= @account.ai_agents.find_by(id: @params[:ai_agent_id])
      end

      def platform
        @params[:platform] || 'support_portal'
      end

      def platform_name
        case platform
        when 'slack' then 'Slack'
        when 'ms_teams' then 'Microsoft Teams'
        when 'support_portal' then 'Support Portal'
        else platform.to_s.titleize
        end
      end
    end
  end
end
