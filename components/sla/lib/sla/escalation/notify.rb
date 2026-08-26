# frozen_string_literal: true
module Sla
  module Escalation
    class Notify
      include BaseLevelAgreement::NotifyHelper

      attr_reader :escalatable, :escalation, :notification_template, :escalation_attribute, :_options

      def initialize(escalatable:, escalation:, notification_template:, escalation_attribute:, options: {})
        @escalatable = escalatable
        @escalation = escalation
        @notification_template = notification_template
        @escalation_attribute = escalation_attribute
        @_options = options # might use in the future.
      end

      def perform
        entity_breach? ? send_email : false
      end

      private

      def send_email
        time_zone = Time.zone # save current time_zone
        # Sets portal timezone as current timezone while sending notifications
        set_time_zone(current_account.time_zone)

        agents_to_be_notified.each do |agent|
          begin
            email_subject, email_body = notification_template.get_agent_template(agent)

            params = { email_body: parse_email_content(input: email_body, agent: agent),
                       subject: parse_email_content(input: email_subject, agent: agent), notification_type: notification_template.notification_type }

          rescue => e
            Rails.logger.tagged("SLA-NOTIFICATION-ERROR Account:#{current_account.id}") do
              Rails.logger.info("Error=>#{e}")
              Rails.logger.info("Backtrace=> #{e.backtrace}")
            end
          end
          begin
            Sla::ItilNotifier.process_notification(escalatable, agent, params) if params
          rescue Net::SMTPFatalError => e
            Rails.logger.tagged("NOTIFICATION-ERROR on notifier Account:#{Account.current.id}") do
              Rails.logger.info("Error=>#{e.message} : Backtrace=> #{e.backtrace}")
            end
          end
        end
        true
      ensure
        set_time_zone(time_zone)
      end

      def set_time_zone(time_zone)
        Time.zone = time_zone
      end

      def parse_email_content(input: nil, additional_params: {}, agent: nil)
        Liquid::Template.parse(input).render(email_parser_params(agent).merge(additional_params))
      end

      def email_parser_params(agent = nil)
        @email_parser_params ||= {
          escalatable_demodulized_name => escalatable,
          'service_desk_name' => WorkspaceStrategies::Helpers::PlaceholderMethods.fetch('service_desk_name', recipient: agent),
          'escalation_time' => calculate_escalation_time(escalation)
        }
      end

      def escalatable_demodulized_name
        escalatable.class.name.demodulize.underscore
      end

      def agents_to_be_notified
        @agents_to_be_notified ||= current_account.agents_from_cache.select { |a| a.user_id.in?(agent_ids) }.map(&:user)
      end

      def current_account
        @current_account ||= Account.current
      end

      def agent_ids
        @agent_ids ||= calculate_agents_to_be_notified(escalation, escalatable)
      end

      def entity_breach?
        escalation[:time].seconds.since(escalatable.safe_send(escalation_attribute)) <= Time.zone.now
      end
    end
  end
end
