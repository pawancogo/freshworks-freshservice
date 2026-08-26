# frozen_string_literal: true
module ReferenceForm
  class FieldUpdateMailer < ApplicationMailer
    include ReferenceForm::CommonMailerMethods
    layout 'email_font'

    MAILER_OPTIONS = %i(user type file_path subject old_field_label new_field_label conflict_count)

    private

    def type_header
      case @type
      when :success
        'Field Update Success'
      when :failure_field, :failure_linked_form
        'Field Update Failure'
      end
    end

    def select_template
      case @type
      when :success
        'field_update_success'
      when :failure_linked_form
        'field_update_failure_linked_form'
      when :failure_field
        'field_update_failure'
      end
    end

    def mailer_options
      MAILER_OPTIONS
    end
  end
end
