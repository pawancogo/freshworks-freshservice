# frozen_string_literal: true
module Ocs
  module Activity
    module Helper
      include Constants

      CHANNEL_CONTACT_TYPES = {
        0 => :phone_contact,
        1 => :sms_contact,
        7 => :whatsapp_contact
      }.freeze

      def get_agent_info(activity, channel, activity_associations, key)
        return activity_associations.dig(key, :preferences, :email_contact) || activity_associations.dig(key, :email) if display_email_in_activity_for_channel?(channel)
        get_agent_number_for_channel(activity_associations, key, channel)
      end

      def get_agent_number_for_channel(activity_associations, key, channel)
        contact_type = CHANNEL_CONTACT_TYPES[channel]
        agent_number = nil
        agent_number = masked_contact(activity_associations, key, contact_type) if contact_type
        agent_number = get_agent_number(activity_associations, key) unless agent_number.present? || activity_associations.dig(key, :preferences).present?
        agent_number
      end

      def get_agent_number(activity_associations, key)
        mobile = activity_associations.dig(key, :mobile)
        phone = activity_associations.dig(key, :phone)

        return mask_number(mobile) if valid_number?(mobile)
        return mask_number(phone) if valid_number?(phone)

        number = mobile.presence || phone.presence
        number ? mask_number(number) : nil
      end

      def valid_number?(number)
        TelephoneNumber.valid?(number)
      end

      # length of number varies from country to country and the range is Niue (4) -> China (13)
      # sample output for number (2342233) -> "****233"
      def mask_number(number)
        return number if number.length <= 3
        '*' * (number.length - 3) + number[-3..-1]
      end

      # that channel type needs to be checked here for which email should be present in activity
      def display_email_in_activity_for_channel?(channel)
        case channel
        when OCS_CHANNEL_TYPE_BY_NAME[:email], OCS_CHANNEL_TYPE_BY_NAME[:slack], OCS_CHANNEL_TYPE_BY_NAME[:push_notification], OCS_CHANNEL_TYPE_BY_NAME[:teams]
          true
        else
          false
        end
      end

      private

      def masked_contact(activity_associations, key, contact_field)
        value = activity_associations.dig(key, :preferences, contact_field)
        return mask_number(value) if value.present?
        nil
      end
    end
  end
end
