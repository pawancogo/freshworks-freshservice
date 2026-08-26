# frozen_string_literal: true
module ServiceCatalog
  class FieldLinkMailer < ::ReferenceForm::FieldLinkMailer
    private

    def type_header
      case @type
      when :success
        'Shared Field Linked'
      when :failure
        'Shared Field Link Failure'
      end
    end
  end
end
