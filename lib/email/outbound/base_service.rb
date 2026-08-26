# frozen_string_literal: true

module Email
  module Outbound
    class BaseService
      include EmailHelper

      attr_reader :params

      def initialize(params)
        @params = params
      end

      def mailer_args(to_email = params[:to], subject = params[:subject], body =  params[:body], attachments = params[:attachments])
        {
          from: params[:from].presence || Account.current.default_friendly_email,
          to: to_email,
          cc: params[:cc],
          bcc: params[:bcc],
          subject: parsed_subject(subject),
          body: parsed_body(body),
          sent_on: Time.now,
          reply_to: params[:reply_to],
          service_type: service_type,
          attachments: attachments,
          attachment_ids: params[:attachment_ids]
        }
      end

      private

      def parsed_subject(target_subject)
        Liquid::Template.parse(target_subject).render(params[:placeholders]).html_safe
      end

      def parsed_body(target_body)
        Liquid::Template.parse(target_body).render(params[:placeholders]).html_safe
      end
    end
  end
end
