# frozen_string_literal: true
module ReferenceForm
  class FieldLinkMailer < ApplicationMailer
    include ReferenceForm::CommonMailerMethods
    layout 'email_font'

    MAILER_OPTIONS = %i(user file_path field_name success_count failed_count total_count type subject)

    private

    # Can be overriden in module mailer class
    def type_header
      case @type
      when :success
        'Reference Form Field Linked'
      when :failure
        'Reference Form Field Link Failure'
      end
    end

    def select_template
      case @type
      when :success
        'link_success'
      when :failure
        'link_failure'
      end
    end

    def mailer_options
      MAILER_OPTIONS
    end
  end
end
