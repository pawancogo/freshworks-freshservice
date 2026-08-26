# frozen_string_literal: true

module Communication
  class CommunicationDelegator < BaseDelegator
    include Constants

    validate :validate_sender_id, if: -> { self[:sender_id] }
    validate :validate_sender_email, if: -> { self[:sender_email] }
    validate :sender_id_email_mapping, if: -> { self[:sender_email].present? && self[:sender_id].present? }
    validate :validate_notifier_id, if: -> { self[:channels].present? }

    attr_reader :current_context_user

    def initialize(record)
      @current_account = Account.current
      super(record)
    end

    private

    attr_reader :current_account

    def validate_sender_id
      return if current_account.technicians.active(true).exists?(id: self[:sender_id])

      errors.add(:sender_id, :invalid_agent, agent: self[:sender_id])
    end

    def validate_sender_email
      user_from_email = current_account.users.active(true).includes(:user_emails).find_by(user_emails: { email: self[:sender_email] })
      set_current_context_user(user_from_email) and return if user_from_email.present?

      errors.add(:sender_email, :invalid_contact_email, email: self[:sender_email])
    end

    def sender_id_email_mapping
      return if @current_context_user&.id == self[:sender_id]

      errors.add(:sender_email, :invalid_sender_id_email)
    end

    def validate_requester_group(id, channel_index, notifier_index)
      return if current_account.requester_groups.exists?(id: id)

      errors.add(:channels, :invalid_group, group: id, nested_field: "channels.[#{channel_index}].notifiers[#{notifier_index}].id")
    end

    def validate_agent_group(id, channel_index, notifier_index)
      return if current_account.groups_from_cache.detect { |a| a.id == id }

      errors.add(:channels, :invalid_group, group: id, nested_field: "channels.[#{channel_index}].notifiers[#{notifier_index}].id")
    end

    def validate_agent(id, channel_index, notifier_index)
      return if current_account.agents_from_cache.detect { |a| a.user_id == id }

      errors.add(:channels, :invalid_agent, agent: id, nested_field: "channels.[#{channel_index}].notifiers[#{notifier_index}].id")
    end

    def validate_requester(id, channel_index, notifier_index)
      return if current_account.requesters.exists?(id: id)

      errors.add(:channels, :invalid_requester, requester: id, nested_field: "channels.[#{channel_index}].notifiers[#{notifier_index}].id")
    end

    def validate_notifier_id
      self[:channels].each_with_index do |channel, i|
        next if channel[:notifiers].blank?

        channel[:notifiers].each_with_index do |notifier, j|
          next if notifier[:type] == NOTIFIER_TYPES_BY_NAME['email']

          send("validate_#{notifier_type(notifier)}", notifier[:id], i, j)
        end
      end
    end

    def notifier_type(notifier)
      NOTIFIER_TYPES_BY_ID[notifier[:type]]
    end

    def set_current_context_user(user)
      @current_context_user ||= user
    end
  end
end
