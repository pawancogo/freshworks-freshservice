# frozen_string_literal: true

module SkillCore
  module Mailer
    class SkillRoutingMailer < ApplicationMailer
      include EmailHelper

      layout "email_font"

      def skill_routing_eligible(email_list)
        set_email_config
        headers = {
          subject: "You'll soon be able to use Skills in your ticket assignment policies",
          to: email_list,
          from: Helpdesk::EMAIL[:from],
          sent_on: Time.zone.now,
          "Reply-to" => "",
          "Auto-Submitted" => "auto-generated",
          "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
        }
        headers.merge!(make_header("Skill Routing Eligible Notification", Account.current.id))

        mail(headers) do |part|
          part.html do
            render template: "/skill_core/mailer/skill_routing_eligible", formats: [:html]
          end
        end
      end

      def skill_routing_computation_complete(email_list)
        set_email_config
        headers = {
          subject: "Good news! Start using Skills in your ticket assignment policies.",
          to: email_list,
          from: Helpdesk::EMAIL[:from],
          sent_on: Time.zone.now,
          "Reply-to" => "",
          "Auto-Submitted" => "auto-generated",
          "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
        }
        headers.merge!(make_header("Skill Routing Computation Complete Notification", Account.current.id))

        mail(headers) do |part|
          part.html do
            render template: "/skill_core/mailer/skill_routing_computation_complete", formats: [:html]
          end
        end
      end

      def computation_delay_notification(email_list, account_id)
        set_email_config
        headers = {
          subject: "For account_id #{account_id} computation is still set to false post 48 hours of migration",
          to: email_list,
          from: Helpdesk::EMAIL[:from],
          sent_on: Time.zone.now,
          "Reply-to" => "",
          "Auto-Submitted" => "auto-generated",
          "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
        }
        headers.merge!(make_header("Skill Routing Computation Delay Notification", account_id))

        mail(headers) do |part|
          part.html do
            render template: "/skill_core/mailer/computation_delay_notification", formats: [:html]
          end
        end
      end
    end
  end
end
