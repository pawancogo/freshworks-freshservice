# frozen_string_literal: true
module ReferenceForm
  module CommonMailerMethods
    include EmailHelper

    def send_email(options)
      set_email_config
      initialize_options(options)
      add_attachment if @file_path
      I18n.with_locale(current_language) do
        mail(build_headers) do |format|
          format.html { render select_template, formats: [:html] }
        end
      end
    end

    private

    def build_headers
      {
        to: @user.email,
        from: Account.current.default_friendly_email,
        subject: @subject,
        sent_on: Time.zone.now,
        'Auto-Submitted': 'auto-generated',
        'X-Auto-Response-Suppress': 'DR, RN, OOF, AutoReply'
      }.merge(dynamic_header_options)
    end

    def dynamic_header_options
      make_header(type_header, Account.current.id, TRANSACTION)
    end

    def initialize_options(options)
      mailer_options.each do |opt|
        instance_variable_set("@#{opt}", options[opt])
      end
    end

    def add_attachment
      attachments['failed_items.csv'] = {
        mime_type: 'text/csv',
        content: File.read(@file_path, mode: 'rb')
      }
    end

    def current_language
      @user.language || Account.current.language || I18n.default_locale
    end
  end
end
