# frozen_string_literal: true
module Offboarding
  class RequestDelegator < BaseDelegator
    include Offboarding::Constants

    attr_accessor :offboarding_req, :action

    validate :validate_initiator_or_admin
    validate :validate_cancellation, if: -> { action.eql?(:cancel) || action.eql?(:cancel_multiple) }
    validate :validate_closeable, if: -> { action.eql?(:close) || action.eql?(:close_multiple) }

    def initialize(options)
      @offboarding_req = options[:offboarding_req]
      @action = options[:action]
    end

    def validate_cancellation
      offboarding_req.errors.add(:invalid_status, I18n.t('js_translations.employee_offboarding.errors.invalid_status.cancel')) unless offboarding_req.cancellable_status?
    end

    def validate_closeable
      offboarding_req.errors.add(:invalid_status, I18n.t('js_translations.employee_offboarding.errors.invalid_status.close')) unless offboarding_req.closeable_status?
    end

    def validate_initiator_or_admin
      offboarding_req.errors.add(:access_denied, I18n.t('js_translations.employee_offboarding.errors.access_denied')) unless offboarding_req.requester_id == User.current.id || User.current.privilege?(:admin_tasks)
    end
  end
end
