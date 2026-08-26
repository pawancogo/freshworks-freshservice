# frozen_string_literal: true
module Itil
  class ItilQuickUpdateDelegator < ::Ticket::TicketQuickUpdateDelegator
    private

    def validate_status
      status = Itil::Status.itil_status_ids(Account.current, @cname.to_sym).include?(value)
      errors.add(:status, I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.status'))) unless status
    end

    def validate_priority
      priority = "Itil::#{@cname.camelize}Constants::PRIORITY_NAMES_BY_KEY".constantize.key?(value)
      errors.add(:priority, I18n.t('api_error_messages.quick_update.invalid_fields', field: I18n.t('filter_options.priority'))) unless priority
    end

    def validate_agent_presence(key: :owner_id)
      super
    end

    def validate_agent_group_presence(key: :owner_group_id)
      super
    end
  end
end
