# frozen_string_literal: true
module TimeOff
  class RequestDelegator < BaseDelegator
    validate :valid_user?
    validate :start_and_end_date, on: [:create, :update]
    validate :valid_delete?, on: [:destroy]
    validate :valid_edit?, on: [:update]

    def initialize(request)
      super(request)
    end
    # @todo: Update the error messages.
    def valid_user?
      return if TimeOff::UserValidator.valid_user?(user_id)
      errors.add(:user_id, :invalid_agent_id)
    end

    def start_and_end_date
      return if start_date < end_date
      errors.add(:end_date, :invalid)
    end

    def valid_delete?
      return if (changed_attributes['start_date'] || start_date) >= Time.zone.now
      errors.add(:base, :cannot_destroy)
    end

    def valid_edit?
      return if (changed_attributes['start_date'] || start_date) >= Time.zone.now
      errors.add(:base, :cannot_edit) if end_date < Time.zone.now
    end
  end
end
