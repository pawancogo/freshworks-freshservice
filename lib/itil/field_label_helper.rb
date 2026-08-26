# frozen_string_literal: true
module Itil
  module FieldLabelHelper
    private

    def strip_label
      label.strip! if label.present?
      label_in_portal.strip! if self.class.column_names.include?('label_in_portal') && label_in_portal.present?
    end
  end
end
