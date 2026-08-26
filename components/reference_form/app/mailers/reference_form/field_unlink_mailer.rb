# frozen_string_literal: true
module ReferenceForm
  class FieldUnlinkMailer < ApplicationMailer
    include ReferenceForm::CommonMailerMethods
    layout 'email_font'

    MAILER_OPTIONS = %i(user field_name success_count failed_count total_count type subject)

    private

    # Can be overriden in module mailer class
    def type_header
      case @type
      when :success
        'Reference Form Field Unlinked'
      when :failure
        'Reference Form Field Unlink Failure'
      end
    end

    def select_template
      case @type
      when :success
        'unlink_success'
      when :failure
        'unlink_failure'
      end
    end

    def mailer_options
      MAILER_OPTIONS
    end
  end
end
