class Pom::PurchaseOrderAssociationsController < Pom::ApplicationController
  before_action :validate_params, only: [:create, :index]
  before_action :load_purchase_order, only: [:create, :index, :destroy]
  before_action :check_privilege
  before_action :delegator_validation, only: [:create]
  skip_before_action :load_object, :build_object, only: [:destroy, :create]
  before_action :sanitize_params, only: [:destroy, :create]

  attr_accessor :blueprint_name, :root_name, :type_name

  def create
    @items = Pom::PurchaseOrderAssociation.create!(create_params(Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name]))
    @items = @items.map { |item| item.send type_name }
    render_association({view: blueprint_name, root: root_name}, 201)
  end

  def index
    super
    render_association({view: blueprint_name, root: root_name}, 200)
  end

  def destroy
    destroy_association(@items, Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name])
  end

  def sanitize_params
    params[:item_ids] = (params[:ticket_ids] || params[:asset_ids] || params[:contract_ids] || params[:device_ids] || params[:part_ids]).try(:split, ',').try(:flatten)
    @items = params[:item_ids]
  end

  def load_purchase_order
    @purchase_order = Pom::PurchaseOrder.find_by(display_id: params[:purchase_order_id])
    log_and_render_404(params[:purchase_order_id]) unless @purchase_order
  end

  def create_params(module_id)
    item_ids = if [:ticket, :asset].include?(type_name)
      fetch_item_ids(params[:item_ids]) # Ticket and asset IDs are display IDs
    else
      params[:item_ids]
    end
    array = []
    item_ids.each do |item_id|
      array << {'module_id': module_id,
                'purchase_order_id': @purchase_order.id,
                'item_id': item_id, }
    end
    array
  end

  def validate_filter_params(additional_fields = [])
    super(additional_fields << 'purchase_order_id')
  end

  def destroy_association(display_ids = [], module_id)
    ids = (type_name.eql?(:ticket) || type_name.eql?(:asset)) ? fetch_item_ids(display_ids) : display_ids
    Pom::PurchaseOrderAssociation.where("purchase_order_id =? AND module_id=? AND item_id in (?) ", @purchase_order.id, module_id, ids).destroy_all
    head :no_content
  end

  def render_association(options, status)
    render_view(::Pom::AssociationBlueprint, @items, status, options)
  end

  def delegator_validation
    delegator = Pom::PurchaseOrderAssocDelegator.new(params[cname], type_name, @purchase_order)
    render_custom_errors(delegator, true) unless delegator.valid?
  end

  def validate_params
    return if action.eql?(:index) && !Account.current.ticket_archival?
    validator = Pom::PurchaseOrderAssocValidation.new(action.eql?(:index) ? params : params[cname])
    render_custom_errors(validator, true) unless validator.valid?
  end

  private

  def validatable_workspace_id
    @purchase_order.workspace_id
  end

  def fetch_item_ids(item_ids)
    klass = ::Pom::PurchaseOrderAssociation::ASSOC_CLASS_NAMES[type_name].constantize
    case type_name
    when :ticket, :asset
      klass.where(display_id: item_ids).ids.flatten
    when :device
      filters = { id: item_ids }
      filters['hardware.id'] = params[:hardware_model_id] if params[:hardware_model_id].present?
      klass.filter(filters: filters).filter_map(&:id)
    when :part
      filters = { id: item_ids }
      filters['model.id'] = params[:part_model_id] if params[:part_model_id].present?
      klass.filter(filters: filters).filter_map(&:id)
    else
      []
    end
  end

  def sufficient_inventory?(po_item)
    po_item.added_to_inventory >= params[:item_ids].size
  end

  def perform_destroy_operation(po_item)
    ::ActiveRecord::Base.transaction do
      deleted_associations_count = Pom::PurchaseOrderAssociation.where(purchase_order_id: @purchase_order.id, module_id: ::Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name], item_id: params[:item_ids]).destroy_all.size
      po_item.update!(added_to_inventory: po_item.added_to_inventory - deleted_associations_count)
    end
  end

  def model_po_line(item_id, item_type)
    return nil unless item_id
    @purchase_order.items.detect do |item|
      item.item_type_id == ::Pom::PurchaseOrderItem::ITEM_TYPE[item_type] &&
        item.item_id == item_id
    end
  end

  def find_po_item
    case type_name
    when :device
      model_po_line(params[:hardware_model_id].to_i, :hardware_model)
    when :part
      model_po_line(params[:part_model_id].to_i, :part_model)
    end
  end
end
