# frozen_string_literal: true
class Pom::PurchaseOrderAssocDelegator < BaseDelegator
  validate :validate_entities_exist
  validate :validate_tickets_assoc_permission, if: -> { @type == :ticket }
  validate :validate_device42_requirements, if: -> { [:device, :part].include?(@type) }
  validate :validate_unique_associations

  def initialize(params, type, purchase_order)
    @type = type
    @display_ids = params["#{type}_ids"] || []
    @purchase_order = purchase_order
    @model_id = extract_model_id(params)
  end

  private

  def validate_entities_exist
    if @display_ids.blank?
      case @type
      when :ticket
        add_formatted_error('ticket_ids', :at_least_one_id_required, type: @type)
      when :asset
        add_formatted_error('asset_ids', :at_least_one_id_required, type: @type)
      when :device
        add_formatted_error('device_ids', :at_least_one_id_required, type: @type)
      when :part
        add_formatted_error('part_ids', :at_least_one_id_required, type: @type)
      end
      return
    end

    @existing_data = fetch_existing_entity_ids
    return if @existing_data.size == @display_ids.count

    missing_ids = @display_ids - @existing_data
    missing_ids.each do |id|
      add_formatted_error("id #{id}", :invalid_type, type: @type)
    end
  end

  def validate_tickets_assoc_permission
    tickets = Account.current.tickets.permissible(User.current).where(display_id: @existing_data)
    errors.add('Service Request', "You don't have access to this SR") and return if tickets.size != @existing_data.length
    errors.add('Incident', 'Incidents are not allowed to be associated with Purchase Orders') if tickets.any? { |ticket| ticket.incident? }
  end

  def validate_device42_requirements
    validate_purchase_order_status
    validate_line_item_exists
    validate_received_quantity_limits
  end

  def validate_purchase_order_status
    return if  %w[partially_received received].any? { |status| @purchase_order.public_send("#{status}?") }

    add_formatted_error(@purchase_order.display_id.to_s, :invalid_status)
  end

  def validate_line_item_exists
    return if @model_id.present? && find_purchase_order_item_by_model_id

    add_formatted_error('invalid_model_type', :invalid_model_type, model_type: model_type_name)
  end

  def validate_received_quantity_limits
    return if @display_ids.blank?

    po_item = find_purchase_order_item_by_model_id
    return unless po_item

    existing_display_ids = fetch_existing_entity_ids
    items_to_associate_count = existing_display_ids.size
    remaining_quantity = (po_item.received || 0) - (po_item.added_to_inventory || 0)

    return unless items_to_associate_count > remaining_quantity

    type_name = @type.to_s.split('_').last
    add_formatted_error('quantity_exceeded', :quantity_exceeded,
                       count: items_to_associate_count,
                       type: type_name,
                       remaining: remaining_quantity)
  end

  def validate_unique_associations
    return if @display_ids.blank?

    existing_associated_ids = fetch_existing_associated_item_ids
    existing_display_ids = convert_item_ids_to_display_ids(existing_associated_ids)

    duplicate_ids = existing_display_ids & @display_ids
    duplicate_ids.each do |id|
      add_formatted_error('id #{id}', :duplicate_association, id: id)
    end
  end

  def fetch_existing_entity_ids
    klass = entity_class

    case @type
    when :ticket, :asset
      klass.where(display_id: @display_ids).pluck(:display_id)
    when :device, :part
      fetch_device42_entity_ids(@display_ids)
    else
      []
    end
  end

  def fetch_device42_entity_ids(display_ids)
    klass = entity_class

    filters = { id: display_ids }
    filters[model_filter_key] = @model_id if @model_id.present?
    klass.filter(filters: filters).filter_map(&:id)
  end

  def convert_item_ids_to_display_ids(item_ids)
    return [] if item_ids.blank?

    klass = entity_class

    case @type
    when :ticket, :asset
      klass.where(id: item_ids).pluck(:display_id)
    when :device, :part
      item_ids # Device and part IDs are already display IDs
    else
      []
    end
  end

  def fetch_existing_associated_item_ids
    ::Pom::PurchaseOrderAssociation
      .where(purchase_order_id: @purchase_order.id, module_id: ::Pom::PurchaseOrderAssociation::MODULE_TYPES[@type])
      .pluck(:item_id)
  end

  def find_purchase_order_item_by_model_id
    return nil unless @model_id

    item_type_id = item_type_mapping[@type]
    return nil unless item_type_id

    @purchase_order.items.find do |item|
      item.item_type_id == item_type_id && item.item_id == @model_id
    end
  end

  def extract_model_id(params)
    case @type
    when :device
      params[:hardware_model_id]&.to_i
    when :part
      params[:part_model_id]&.to_i
    end
  end

  def entity_class
    ::Pom::PurchaseOrderAssociation::ASSOC_CLASS_NAMES[@type].constantize
  end

  def model_filter_key
    case @type
    when :device
      'hardware.id'
    when :part
      'model.id'
    end
  end

  def item_type_mapping
    {
      device: ::Pom::PurchaseOrderItem::ITEM_TYPE[:hardware_model],
      part: ::Pom::PurchaseOrderItem::ITEM_TYPE[:part_model]
    }
  end

  def model_type_name
    case @type
    when :device
      'HardwareModel'
    when :part
      'PartModel'
    else
      @type.to_s.capitalize
    end
  end

  def add_formatted_error(field, message_key, **options)
    message = I18n.t("errors.messages.po_#{message_key}", **options)
    errors.add(field, message)
  end
end
