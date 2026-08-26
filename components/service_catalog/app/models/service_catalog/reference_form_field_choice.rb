# frozen_string_literal: true
module ServiceCatalog
  class ReferenceFormFieldChoice < ::Catalog::ItemFormFieldChoice
    before_validation :strip_value, if: Proc.new { new_choice? && value.present? }

    private

    def new_choice?
      id.blank?
    end

    def strip_value
      self.value = value.strip
    end
  end
end
