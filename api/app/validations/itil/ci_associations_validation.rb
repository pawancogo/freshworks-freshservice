# frozen_string_literal: true
module Itil
  class CiAssociationsValidation
    ALLOWED_ACTIONS = {
      'associate' => 'Itil::CiAssociationsValidation::Associate',
      'associated_cis' => 'Itil::CiAssociationsValidation::AssociatedCis',
      'disassociate' => 'Itil::CiAssociationsValidation::Disassociate',
      'find_replacement' => 'Itil::CiAssociationsValidation::FindReplacement',
      'create' => 'Itil::CiAssociationsValidation::Associate'
    }.freeze

    def self.create(params)
      action_class = ALLOWED_ACTIONS[params[:action].to_s.downcase]
      action_class.constantize.new(params)
    end

    class Associate < ApiValidation
      attr_reader :asset_ids, :device_ids, :resource_ids, :businessapp_ids

      before_validation :ensure_at_least_one_id_array_present, on: :associate

      validates :asset_ids, data_type: { rules: Array, allow_nil: false, allow_blank: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, on: [:associate, :create]
      validates :device_ids, data_type: { rules: Array, allow_nil: false, allow_blank: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, on: [:associate, :create]
      validates :resource_ids, data_type: { rules: Array, allow_nil: false, allow_blank: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, on: [:associate, :create]
      validates :businessapp_ids, data_type: { rules: Array, allow_nil: false, allow_blank: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, on: [:associate, :create]

      private

      def ensure_at_least_one_id_array_present
        keys = %i[asset_ids device_ids resource_ids businessapp_ids]
        return unless keys.none? { |key| send(key).present? }
        errors.add(:base, 'At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty.')
      end
    end

    class AssociatedCis < FilterValidation
      attr_reader :association_type
      validates :association_type, data_type: { rules: String }, custom_inclusion: { in: Itam::Constants::ASSOCIATED_CONFIG_ITEM_TYPES.keys, allow_nil: false, required: true }

      def initialize(params)
        super(params, nil, true)
      end
    end

    class Disassociate < ApiValidation
      attr_reader :itam_cmdb_request_id
      validates :itam_cmdb_request_id, required: true, data_type: { rules: Integer, greater_than: 0, allow_nil: false }, on: :disassociate
    end

    class FindReplacement < FilterValidation
      attr_reader :search_term
      validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH,
      maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }, on: :find_replacement

      def initialize(params)
        super(params, nil, true)
      end
    end
  end
end
