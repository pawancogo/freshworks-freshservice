# frozen_string_literal: true

module Channel
  class AssociationsCheckValidation < ApiValidation
    MAX_TYPE_IDS = 100

    attr_accessor :type, :type_id

    before_validation :normalize_params

    validates :type, presence: true, custom_numericality: { only_integer: true, greater_than: 0 },
              custom_inclusion: { in: ::Itam::Constants::ENTITY_TYPES.values, custom_message: :invalid_type }
    validates :type_id, presence: true, data_type: { rules: Array },
              custom_length: { maximum: MAX_TYPE_IDS, message: :too_many_type_ids },
              array: { custom_numericality: { only_integer: true, greater_than: 0 } }
    validate :validate_type_id_format

    private

    def normalize_params
      normalize_type
      normalize_type_id_to_array
    end

    def normalize_type
      return if type.nil?

      self.type = type.to_i if type.is_a?(String) && type.match?(/\A\d+\z/)
    end

    def normalize_type_id_to_array
      return if type_id.nil?

      self.type_id = parse_type_ids
    end

    def parse_type_ids
      raw_ids = type_id.is_a?(String) ? type_id.split(',').map(&:strip) : Array(type_id)
      parsed = raw_ids.map { |id| parse_integer(id) }
      @invalid_type_ids_present = parsed.include?(nil)
      parsed.compact
    end

    def parse_integer(value)
      return value if value.is_a?(Integer)
      return nil if value.to_s.blank? || !value.to_s.match?(/\A\d+\z/)

      value.to_i
    end

    def validate_type_id_format
      return if type_id.blank?

      errors.add(:type_id, :contains_invalid_values) if @invalid_type_ids_present
    end
  end
end
