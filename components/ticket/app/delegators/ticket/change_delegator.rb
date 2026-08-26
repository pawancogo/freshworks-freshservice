# frozen_string_literal: true

module Ticket
  class ChangeDelegator < BaseDelegator
    attr_accessor :change , :change_ids, :type
    validate :ticket_type
    validate :change_presence
    validate :check_associated_change, if: -> { change && type.eql?(Ticket::ItilCommonConstants::LINK) }
    validate :duplicate_change_association, if: -> { change && type.eql?(Ticket::ItilCommonConstants::LINK) }

    def initialize(record, options)
      @ticket = record
      @change_type = options[:change_type]
      @change_display_ids = options[:change_display_ids]
      @type = options[:type]
      super record
    end

    private

    def change_presence
      change_validator = Itil::MultiAssociationValidation.new(items: @change_display_ids, item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], item_column: :display_id)
      change_validator.valid? ? ( @change = change_validator.permitted_items ) : (change_error(:change_display_id, I18n.t('validation.ticket_association.change.change_not_exist')) and return)
      @change_ids = @change.map(&:id)
    end

    def valid_change?(change_ids_to_be_associated , change_ids_already_associated)
      (change_ids_to_be_associated & change_ids_already_associated).blank?
    end

    def check_associated_change
      @associated_changes = @ticket.changes_attribute_for_getter
      @associated_change_causes = @ticket.change_causes_attribute_for_getter
      @same_change_type_validation = true
      if @change_type.eql?(Ticket::ChangeConstants::CHANGE_TYPE)
        change_error(:change_display_id, I18n.t('validation.ticket_association.change.already_associated_change')) unless valid_change?(@change_ids, @associated_changes)
      elsif @change_type.eql?(Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)
        change_error(:change_display_id, I18n.t('validation.ticket_association.change.already_associated_change_cause')) unless valid_change?(@change_ids, @associated_change_causes)
      end
    end

    def ticket_type
      if @change_type.eql?(Ticket::ChangeConstants::CHANGE_TYPE)
        change_error(:ticket_display_id, I18n.t('validation.ticket_association.change.both_association')) unless @ticket.incident? || @ticket.service_request? || @ticket.alert? || @ticket.major_incident?
      elsif @change_type.eql?(Ticket::ChangeConstants::CHANGE_CAUSE_TYPE)
        change_error(:ticket_display_id, I18n.t('validation.ticket_association.change.incident_association')) unless @ticket.incident? || @ticket.alert? || @ticket.major_incident? || (@ticket.service_request? && @type.eql?(Ticket::ItilCommonConstants::UNLINK))
      end
    end

    def duplicate_change_association
      @same_change_type_validation = false
      duplicate_error and return if @change_type.eql?(Ticket::ChangeConstants::CHANGE_TYPE) && !valid_change?(@change_ids, @associated_change_causes)
      duplicate_error and return if @change_type.eql?(Ticket::ChangeConstants::CHANGE_CAUSE_TYPE) && !valid_change?(@change_ids, @associated_changes)
    end

    def duplicate_error
      change_error(:change_display_id, I18n.t('validation.ticket_association.change.dublicate_association'))
    end

    def change_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
