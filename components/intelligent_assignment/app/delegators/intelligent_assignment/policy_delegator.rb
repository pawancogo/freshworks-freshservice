# frozen_string_literal: true
module IntelligentAssignment
  class PolicyDelegator < ::BaseDelegator
    attr_accessor :scoper, :action, :ticket_id
    validate :name_uniqueness, if: -> { %i[create update].include?(action.to_sym) }
    validate :policy_limit, if: -> { action.to_sym.eql?(:create) }
    validate :validate_ticket_permission, if: -> { action.to_sym.eql?(:preview) }

    def initialize(record, options)
      @scoper = options[:scoper]
      @action = options[:action]
      @ticket_id = options[:params][:ticket_id] if action.to_sym.eql?(:preview)
      super(record)
    end

    def policy_limit
      errors.add(:base, I18n.t('activerecord.errors.models.assignment_policy.max_limit_reached',  module_type: I18n.t("modules.#{module_type}") )) if scoper.count >= IntelligentAssignment::Public::Constants::MAX_POLICIES
    end

    def name_uniqueness
      errors.add(:name, I18n.t('js_translations.employee_onboarding.errors.name_already_exists', field_name: name.strip)) if scoper.where.not(id: id).exists?(name: name.strip)
    end

    def validate_ticket_permission
      errors.add(:ticket_id, I18n.t('api_error_messages.problem_association.ticket.not_exist')) unless Account.current.tickets.permissible(User.current).where(display_id: ticket_id).exists?
    end
  end
end
