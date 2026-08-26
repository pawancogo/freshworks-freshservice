# frozen_string_literal: true
module InstanceManagement
  class CloneInstanceNotifier < ApplicationMailer
    layout 'email_font'
    def send_mail(params)
      headers = {
        subject: params[:subject],
        to: params[:to_email],
        from: Freshservice::Support.email ,
        sent_on: Time.zone.now,
        'Auto-Submitted': 'auto-generated',
        'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
      }
      mail(headers) do |part|
        part.html do render 'instance_management/cloned_instance_notifier', locals: {
          clone_link: "#{params[:clone_link]}",
          subject: "#{params[:subject]}",
          type: params[:type],
          user_name: params[:user_name],
          cloned_instance_name: params[:cloned_instance_name],
          source_instance_name: params[:source_instance_name],
          source_link: "#{params[:source_link]}"
          },
          formats: [:html]
        end
      end
    end
  end
end
