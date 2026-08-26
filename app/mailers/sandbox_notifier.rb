# frozen_string_literal: true
class SandboxNotifier < ApplicationMailer
   layout 'email_font'
   include EmailHelper

    def send_mail(params)
     headers = {
       :subject                    => params[:subject],
       :to                         => params[:to_email],
       :from                       => params[:from_email] ,
       :sent_on                    => Time.now,
       :"Auto-Submitted"           => "auto-generated", 
       :"X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
     }
     headers[:bcc] = params[:bcc_email]  if params[:bcc_email].present?
      mail(headers) do |part|
       workspace_name = params[:workspace_name]
       days_before_expiry = params[:days_before_expiry]
       part.html { render "sandbox_notifier", locals: { link: "#{params[:link]}", subject: "#{params[:subject]}", type: params[:type], account_id: params[:account_id], pod: params[:pod], days_before_expiry: days_before_expiry , workspace_name: workspace_name}, formats: [:html] }
      end
    end
end