# frozen_string_literal: true
module ServiceCatalog
  class FieldUnlinkMailer < ::ReferenceForm::FieldUnlinkMailer
    private

    def type_header
      case @type
      when :success
        'Shared Field Unlinked'
      when :failure
        'Shared Field Unlink Failure'
      end
    end
  end
end
