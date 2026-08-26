# frozen_string_literal: true
module Problem
  class TicketDelegator < BaseDelegator
    attr_accessor :item_ids, :ticket_ids, :ticket_id, :inaccessible_ticket_ids, :associated_ticket_ids

    validate :validate_item_ids, on: :associate
    validate :check_associated_ticket, on: :destroy

    private

    def initialize(params, record)
      @item_ids = params[:item_ids]
      @ticket_display_id = params[:ticket_display_id]
      @item = record
      @handle_partial_failure = params[:handle_partial_failure]
    end

    def validate_item_ids
      ticket_validator = association_validation(item_ids)
      ticket_error(:item_ids, I18n.t('api_error_messages.problem_association.ticket.invalid_tickets', list: ticket_validator.validation_handler.item_ids.join(', '))) and return unless ticket_validator.valid? || @handle_partial_failure
      permissible_tickets = ticket_validator.permitted_items
      permissible_ticket_ids = permissible_tickets.map(&:id)
      associated_tickets = Account.current.itil_module_mappings.where(primary_item_id: permissible_ticket_ids, primary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:ticket], secondary_item_type: Itil::ModuleMapping::MODULES_CLASS_MAP[:problem]).pluck(:primary_item_id)
      tickets_to_be_associated = permissible_ticket_ids - associated_tickets
      if @handle_partial_failure
        self.inaccessible_ticket_ids = (item_ids - permissible_tickets.map(&:display_id))
        self.associated_ticket_ids = Account.current.tickets.where(id: associated_tickets).pluck(:display_id)
      end
      ticket_error(:item_ids, I18n.t('api_error_messages.problem_association.ticket.already_associated')) and return if tickets_to_be_associated.blank? && !@handle_partial_failure
      self.ticket_ids = tickets_to_be_associated
    end

    def check_associated_ticket
      ticket_validator = association_validation(@ticket_display_id)
      ticket_error(:ticket_display_id, I18n.t('api_error_messages.problem_association.ticket.not_exist')) and return unless ticket_validator.valid?
      mod_mapping = @item.tickets_mapping.find_by(primary_item_id: ticket_validator.permitted_items.first.id)
      ticket_error(:ticket_display_id, I18n.t('api_error_messages.problem_association.ticket.not_associated')) and return if mod_mapping.blank?
      self.ticket_id = mod_mapping.primary_item_id
    end

    def association_validation(ticket_display_ids)
      Itil::MultiAssociationValidation.new(
        items: ticket_display_ids,
        item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket],
        item_column: :display_id,
        current_user: User.current
      )
    end

    def ticket_error(field, error)
      @errors.add(field, error.to_sym)
    end
  end
end
