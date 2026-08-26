class Pom::PurchaseOrderAssociation < ApplicationRecord
  include ::UtilityConcerns::CentralService
  self.table_name = "purchase_order_associations"
  belongs_to :purchase_order, class_name: 'Pom::PurchaseOrder', foreign_key: :purchase_order_id
  belongs_to :ticket, -> { where(ticket_type: TicketConstants::SR_TYPES_BY_NAME.keys, deleted: false, spam: false) }, class_name: 'Helpdesk::Ticket', foreign_key: :item_id
  belongs_to :contract, class_name: 'Cmdb::Contract', foreign_key: :item_id
  belongs_to :asset, class_name: 'Cmdb::ConfigItem', foreign_key: :item_id
  belongs_to :archive_ticket, -> { where(ticket_type: TicketConstants::SR_TYPES_BY_NAME.keys) }, class_name: 'Helpdesk::ArchivedDB::Ticket', foreign_key: :item_id
  belongs_to_account

  # central_publishable on: [:create, :destroy], skip_model_tracking: true
  central_publishable on: [:create, :destroy], central_target: :purchase_order_association, blueprint: Pom::PurchaseOrderAssociationBlueprint
  after_create :notify_association
  after_destroy :store_po_data

  MODULE_TYPES =
      { "ticket": 1,
        "contract": 2,
        "asset": 3,
        "device": 11,
        "part": 12
      }.freeze

  ARCHIVED_MODULE_TYPES = {
    archived_device: 13
  }.freeze

  INVENTORY_MODULE_TYPES = {
    "device": 11,
    "part": 12
  }.freeze

  ASSOC_CLASS_NAMES =
      { "ticket": 'Helpdesk::Ticket',
        "contract": 'Cmdb::Contract',
        "asset": 'Cmdb::ConfigItem',
        "device": 'Itam::Device',
        "part": 'Itam::Part',
        "archived_device": 'Itam::Archived::Device'
      }.freeze

  def ticket_association_changes
    {
        membership_operation => association_payload,
       "#{membership_operation.to_s}_association".to_sym => [association_payload]
    }
  end

  def association_payload
    association_hash = {}
    association_hash[:type] = 'Pom::PurchaseOrder'
    association_hash[:id] = purchase_order.display_id || @po_data[:display_id]
    association_hash[:po_number] = purchase_order.po_number || @po_data[:po_number]
    association_hash[:name] = purchase_order.name || @po_data[:name]
    association_hash
  end

  def pom_association_changes
    if module_id == MODULE_TYPES[:ticket]
      attached_type = ASSOC_CLASS_NAMES[:ticket]
      return {
        "tickets": {
          membership_operation => {
            type: attached_type,
            id: id,
            ticket_id: ticket&.display_id,
            subject: ticket&.subject
          }
        }
      }
    # elsif contract
    #   attached_type = 'Cmdb::Contract'
    elsif module_id == MODULE_TYPES[:asset]
      attached_type = ASSOC_CLASS_NAMES[:asset]
      return {
        "assets": {
          membership_operation => {
            type: attached_type,
            id: id,
            item_id: asset.id,
            name: asset.name
          }
        }
      }
    elsif module_id == MODULE_TYPES[:device]
      attached_type = ASSOC_CLASS_NAMES[:device]
      {
        "devices": {
          membership_operation => {
            type: attached_type,
            id: id,
            item_id: item_id
          }
        }
      }
    elsif module_id == MODULE_TYPES[:part]
      attached_type = ASSOC_CLASS_NAMES[:part]
      {
        "parts": {
          membership_operation => {
            type: attached_type,
            id: id,
            item_id: item_id
          }
        }
      }
    end
  end

  def membership_operation
    transaction_include_any_action?([:create]) ? :attached : :detached
  end

  def push_to_central_v2
    super(collect_properties_v2)
    if module_id == MODULE_TYPES[:ticket] && !destroyed_by_association
      pom_ticket_association_params = ticket_association_changes
      params = ticket.collect_properties_v2
      params[:central_changes][:model_changes] = pom_ticket_association_params
      super(params)
    end

    pom_association_params = pom_association_changes
    params = purchase_order.collect_properties_v2
    params[:central_changes][:model_changes] = pom_association_params
    super(params)
  end

  def push_to_central_v2?
    ((module_id == MODULE_TYPES[:ticket] && (destroyed_by_association.present? || ticket&.service_request?)) || (module_id == MODULE_TYPES[:asset]) || (module_id == MODULE_TYPES[:device]) || (module_id == MODULE_TYPES[:part]))
  end

  def notify_association
    return unless module_id == MODULE_TYPES[:ticket] && ticket_eligible_for_notification?
    email_notification = Itil::EmailNotificationConstants::PURCHASE_ORDER_ASSOCIATED_TO_SR
    return unless account.email_notifications.find_by(notification_type: email_notification).agent_notification?
    Itil::Notifier.send_with_sidekiq(:purchase_order_sr_notification, purchase_order, ticket, email_notification)
  end

  def store_po_data
    @po_data = {}
    @po_data[:display_id] = purchase_order.display_id
    @po_data[:po_number] = purchase_order.po_number
    @po_data[:name] = purchase_order.name
  end

  def ticket
    @_ticket ||= account.tickets.visible.request_type_tickets.find_by(id: item_id)
  end

  private

  def archived_item_type?
    ARCHIVED_MODULE_TYPES.values.include?(module_id)
  end

  def ticket_eligible_for_notification?
    ticket.responder_id.present? && !ticket.resolved? && !ticket.closed? && ticket.updated_at > 1.month.ago
  end
end
