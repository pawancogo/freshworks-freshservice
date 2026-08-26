# frozen_string_literal: true

module Itil
  module ItTaskStatusChoiceConcern
    include Task::Status

    def soft_deleted?
      # default status check can be cleanedup after choice option migration
      case id
      when OPEN, IN_PROGRESS, COMPLETED, BLOCKED
        false
      else
        choice_options.dig('deleted').to_s.eql?('true')
      end
    end

    def ola_timer_enabled?
      case id
      when COMPLETED, BLOCKED
        false
      when OPEN, IN_PROGRESS
        true
      else
        choice_options.dig('ola_timer').to_s.eql?('true')
      end
    end

    def active?
      !soft_deleted?
    end

    def modified?(old_choice)
      (value != old_choice[:value]) || (soft_deleted? != old_choice[:deleted])
    end

    def label_state_sndbx_updated?(sndbx_choice)
      sndbx_value = sndbx_choice&.dig(:value)
      return false unless value

      sndbx_choice_soft_deleted = DEFAULT_STATUS_VALUES.include?(sndbx_value) ? false : sndbx_choice[:choice_options]&.dig(:deleted)&.to_s.eql?('true')

      value != sndbx_value || soft_deleted? != sndbx_choice_soft_deleted
    end

    def ola_timer_sndbx_updated?(sndbx_choice)
      id = sndbx_choice&.dig(:id)
      return false unless id

      sandbox_ola_timer_enabled = case id
                                    when COMPLETED
                                      false
                                    when OPEN, IN_PROGRESS
                                      true
                                    else
                                      sndbx_choice[:choice_options]&.dig(:ola_timer)&.to_s.eql?('true')
      end

      ola_timer_enabled? != sandbox_ola_timer_enabled
    end
  end
end
