# frozen_string_literal: true
module Onboarding
  class RequestDelegator < BaseDelegator
    include FormService::EmpOnboardingConstants

    attr_accessor :onboarding_req, :action

    validate :validate_initiator_or_admin
    validate :validate_cancellation, if: -> { action.eql?(:cancel) || action.eql?(:cancel_multiple) }
    validate :validate_closeable, if: -> { action.eql?(:close) || action.eql?(:close_multiple) }

    def initialize(options)
      @onboarding_req = options[:onboarding_req]
      @action = options[:action]
    end

    def validate_cancellation
      onboarding_req.errors.add(:invalid_status , I18n.t('js_translations.employee_onboarding.errors.invalid_status.cancel')) unless onboarding_req.cancellable_status?
    end

    def validate_closeable
      onboarding_req.errors.add(:invalid_status , I18n.t('js_translations.employee_onboarding.errors.invalid_status.close')) unless onboarding_req.closeable_status?
    end

    def validate_initiator_or_admin
      onboarding_req.errors.add(:access_denied , I18n.t('js_translations.employee_onboarding.errors.access_denied')) unless onboarding_req.requester_id == User.current.id || User.current.privilege?(:admin_tasks)
    end
  end
end
