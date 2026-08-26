# frozen_string_literal: true
module ServiceCatalog
  class FieldUpdateMailer < ::ReferenceForm::FieldUpdateMailer
    private

    def type_header
      case @type
      when :success
        'Shared Field Update Success'
      when :failure_field, :failure_linked_form
        'Shared Field Update Failure'
      end
    end
  end
end
