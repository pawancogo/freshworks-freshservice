class Pom::ReverseAssociationController < Pom::ApplicationController

  before_action :load_entity, only: [:create, :destroy]
  before_action :check_privilege
  before_action :sanitize_params, only: [:create, :destroy]
  before_action :delegator_validation, only: [:create]
  skip_before_action :load_object, :build_object, only: [:create, :destroy]
  attr_accessor :blueprint_name, :root_name, :type_name, :additional_priv

  def create
    purchase_order_ids = []
    purchase_order_ids << Pom::PurchaseOrderAssociation.create!(create_params).map { |assoc| assoc.purchase_order_id }
    @items = Pom::PurchaseOrder.where(id: purchase_order_ids)
    render_association({view: blueprint_name, root: root_name}, 201)
  end

  def destroy
    destroy_association(params[:item_ids])
  end

  private

  def sanitize_params
    params[:item_ids] = params[:purchase_order_ids].try(:split, ",").try(:flatten)
  end

  def load_entity
    @entity = Pom::PurchaseOrderAssociation::ASSOC_CLASS_NAMES[type_name].constantize.find_by(display_id: params["#{type_name}_id"])
    if type_name.equal?(:ticket)
      log_and_render_404(params["#{type_name}_id"]) if @entity && !@entity.service_request?
    end
    log_and_render_404(params["#{type_name}_id"]) unless @entity
  end

  def check_privilege
    return false unless super
    render_request_error :access_denied, 403 unless privilege?(additional_priv, @entity)
  end

  def create_params
    po_ids = Pom::PurchaseOrder.where(display_id: params[:item_ids]).pluck("id").flatten
    array = []
    po_ids.each do |po_id|
      array << {'module_id': Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name],
                'purchase_order_id': po_id,
                'item_id': @entity.id,}
    end
    array
  end

  def destroy_association(po_ids = [])
    ids = Pom::PurchaseOrder.where(display_id: po_ids).pluck("id").flatten
    Pom::PurchaseOrderAssociation.where("purchase_order_id in (?) AND item_id = ? AND module_id=?", ids, @entity.id, Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name]).destroy_all
    head 204
  end

  def render_association(options, status)
    render_view(::Pom::AssociationBlueprint, @items, status, options)
  end

  def delegator_validation
    delegator = Pom::ReverseAssocDelegator.new(params[cname], type_name, @entity)
    render_custom_errors(delegator, true) unless delegator.valid?
  end

  def validate_params
    validator = Pom::PurchaseOrderAssocValidation.new(params[cname])
    render_custom_errors(validator, true) unless validator.valid?
  end
end
