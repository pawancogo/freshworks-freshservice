# frozen_string_literal: true
module Trial
  class AddonsValidation < ApiValidation
    attr_reader :addons

    validates :addons, presence: true, data_type: { rules: Array }, array: { hash: {
      id: { data_type: { required: true, rules: String }, custom_inclusion: { in: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING.keys } },
      quantity: { data_type: { required: true, rules: Integer } }
    }}, on: :create

    validate :validate_quantity, on: :create, if: -> { errors.blank? }

    validates :addons, presence: true, data_type: { rules: Array }, array: { hash: {
        id: { data_type: { required: true, rules: String }, custom_inclusion: {in: Trial::Constants::ADDONS_ID_QUANTITY_MAPPING.keys } } } }, on: :cancel

    def initialize(record)
      super(record)
      @addons = record[:addons]
    end

    def validate_quantity
      addons.each do |addon|
        errors.add("#{addon[:id]}_quantity".to_sym, I18n.t('validation.invalid_value')) unless addon[:quantity] == Trial::Constants::ADDONS_ID_QUANTITY_MAPPING[addon[:id]]
      end
    end
  end
end
