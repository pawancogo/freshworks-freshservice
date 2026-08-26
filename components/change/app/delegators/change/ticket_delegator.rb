# frozen_string_literal: true

module Change
  class TicketDelegator < BaseDelegator
    attr_accessor :item_ids, :ticket_id, :ticket_ids, :ticket_type

    validate :ticket_presence
    validate :validate_item_ids, on: :associate
    validate :check_associated_ticket, on: :destroy

    def initialize(params, record)
      @change = record
      @ticket_type = params[:module_type]
      @item_ids = params[:item_ids]
      @ticket_display_id = params[:ticket_display_id]
    end

    private

    def ticket_presence
      ticket_display_ids = validation_context.eql?(:destroy) ? @ticket_display_id : @item_ids
      ticket_validator = Itil::MultiAssociationValidation.new(items: ticket_display_ids, item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[@ticket_type.to_sym], item_column: :display_id)
      unless ticket_validator.valid?
        ticket_error(:ticket_display_id, I18n.t('api_error_messages.change_association.ticket.not_exist')) and return if validation_context.eql?(:destroy)
        ticket_error(:item_ids, I18n.t('api_error_messages.change_association.ticket.invalid_tickets', list: ticket_validator.validation_handler.item_ids.join(', '))) and return
      end
      @ticket_ids = ticket_validator.permitted_items.map(&:id)
    end

    def validate_item_ids
      return if @errors.present?
      tickets_to_be_associated = @ticket_ids - already_associated_changes
      ticket_error(:item_ids, I18n.t('api_error_messages.change_association.ticket.already_associated')) and return if tickets_to_be_associated.blank?
      self.ticket_ids = tickets_to_be_associated
    end

    def already_associated_changes
      return @change.incidents_caused_attribute_for_getter if ticket_caused?
      @change.incidents_attribute_for_getter
    end

    def check_associated_ticket
      return if @errors.present?
      mod_mapping = scoper.find_by(primary_item_id: @ticket_ids.first)
      ticket_error(:ticket_display_id, I18n.t('api_error_messages.change_association.ticket.not_associated')) and return if mod_mapping.blank?
      self.ticket_id = @ticket_ids.first
    end

    def scoper
      return @change.tickets_caused_mapping if ticket_caused?
      @change.tickets_mapping
    end

    def ticket_caused?
      @ticket_type.eql?(Itil::ApiItilConstants::TICKET_CAUSE_TYPE)
    end

    def ticket_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
