# frozen_string_literal: true

module Communication
  class CommunicationValidation < ApiValidation
    include Constants
    attr_accessor :channels, :sender_id, :sender_email, :notifiers, :attachments, :shared_attachments, :id, :type, :address, :message, :subject

    validates :subject, required: true, data_type: { rules: String , allow_nil: false }
    validates :message, required: true, data_type: { rules: String , allow_nil: false }
    validates :sender_id, required: false, data_type: { rules: Integer , allow_nil: false }
    validates :sender_email, required: false, data_type: { rules: String, allow_nil: false }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :attachments, data_type: { rules: Array, allow_nil: true }
    validates :shared_attachments, data_type: { rules: Array, allow_nil: true }

    validates :channels, required: true,
      data_type: { rules: Array, allow_nil: false },
      custom_length: { minimum: 1 },
      array: {
        data_type: { rules: Hash, allow_nil: false },
        hash: {
          notifiers: {
            data_type: { rules: Array, allow_nil: false, required: true },
            custom_length: { minimum: 1, maximum: MAX_NOTIFIERS, message: :too_long_too_short, element_type: :notifiers },
            array: {
              data_type: { rules: Hash, allow_nil: false },
              hash: {
                id:      { data_type: { rules: Integer, allow_nil: true } },
                type:    { data_type: { rules: Integer, allow_nil: false, required: true }, custom_inclusion: { in: NOTIFIER_TYPES_BY_ID.keys } },
                address: { data_type: { rules: String, allow_nil: true } }
              }
            }
          }
        }
      }

    validate :validate_address_format, if: -> { channels.present? && errors[:channels].blank? }
    validate :validate_no_extra_keys, if: -> { channels.present? && errors[:channels].blank? }

    # Validates the address field to check if the string in address is in the valid email format.
    def validate_address_format
      # Address is a required field for email notifiers, so we need to validate it.
      # For other notifier types, we just validate address format if the address is present.
      channels.each_with_index do |channel, i|
        channel[:notifiers].each_with_index do |notifier, j|
          next errors.add(:channels, message: :missing_field, nested_field: "channels.[#{i}].notifiers[#{j}].address",
            accepted: 'non-empty email address') if notifier[:address].blank? and notifier[:type] == NOTIFIER_TYPES_BY_NAME['email']

          next if notifier[:address].blank?
          errors.add(:channels, message: :invalid_format, accepted: 'valid email address', nested_field: "channels.[#{i}].notifiers[#{j}].address") unless notifier[:address].match?(ApiConstants::EMAIL_VALIDATOR)
        end
      end
    end

    # Validates if no extra keys are present inside channels and notifiers list
    def validate_no_extra_keys
      allowed_notifier_keys = NOTIFIER_CREATE_ATTRIBUTES.map(&:to_s)
      allowed_channel_keys = CHANNEL_CREATE_ATTRIBUTES.map(&:to_s)

      # Use while loop instead of each_with_index for better performance
      i = 0
      while i < channels.length
        channel = channels[i]
        validate_extra_channel_keys(channel, allowed_channel_keys, i)
        validate_extra_notifier_keys(channel[:notifiers], allowed_notifier_keys, i)
        i += 1
      end
    end

    def validate_extra_channel_keys(channel, allowed_channel_keys, index)
      extra_channel_keys = channel.keys.map(&:to_s) - allowed_channel_keys
      return unless extra_channel_keys.any?

      errors.add(:channels, message: :unpermitted_fields,
                   permitted_fields: allowed_channel_keys.join(', '),
                   nested_field: "channels.[#{index}]")
    end

    def validate_extra_notifier_keys(notifiers, allowed_notifier_keys, channel_index)
      j = 0
      while j < notifiers.length
        extra_notifier_keys = notifiers[j].keys.map(&:to_s) - allowed_notifier_keys

        if extra_notifier_keys.any?
          errors.add(:channels, message: :unpermitted_fields,
                     permitted_fields: allowed_notifier_keys.join(', '),
                     nested_field: "channels.[#{channel_index}].notifiers[#{j}]")
        end
        j += 1
      end
    end
  end
end
