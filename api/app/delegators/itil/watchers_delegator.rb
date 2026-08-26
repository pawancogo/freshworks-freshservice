# frozen_string_literal: true
module Itil
  class WatchersDelegator < BaseDelegator
    attr_accessor :user_id

    validate :validate_user_id

    private

    def initialize(record, params)
      @user_id = params[:user_id]
      @record = record
      super(record)
    end

    def validate_user_id
      errors.add(:user_id, :user_not_found) and return unless Account.current.technicians.exists?(id: user_id)
      return unless @record.watchers.find_by(user_id: user_id)
      errors.add(:user_id, :invalid_user_id)
      @error_options.merge!({code: 'user_already_subscribed'})
    end
  end
end
