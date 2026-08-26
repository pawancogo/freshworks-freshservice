class Pom::PurchaseOrderTicketsController < Pom::PurchaseOrderAssociationsController

  private

  def blueprint_name
    :ticket_public_api_index
  end

  def root_name
    :tickets
  end

  def type_name
    :ticket
  end

  def scoper
    (Account.current.ticket_archival? && params['type'].eql?('archived')) ? @purchase_order.archive_tickets.exclude_archived_ws : @purchase_order.tickets.exclude_archived_ws
  end

  def validate_filter_params(additional_fields = [])
    super(additional_fields << 'type')
  end
end
