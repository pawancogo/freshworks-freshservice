# frozen_string_literal: true

module DocumentGenerator
  module TemplateUtils
    def upload_temp_storage(attachment_id)
      DocumentGenerator::TempStorage.new("TEMPLATE_UPLOAD_#{attachment_id}")
    end
  end
end
