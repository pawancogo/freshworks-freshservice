class Pom::TicketPurchaseOrdersController < Pom::ReverseAssociationController
  skip_before_action :load_object, only: :unassociated_pos
  before_action :validate_filter_params, only: :unassociated_pos

  def unassociated_pos
    @items = Pom::UnAssociatedPurchaseOrderScoper.new(parse_params).call
    log_and_render_404(params[:id]) && return if @items.nil?
    render_association({ view: :po_association, root: root_name, meta: ListMetaBuilder.new(@items) }, 200)
  end

  private

  def parse_params
    args = params.deep_dup
    args[:module_type] = :ticket
    args[:display_id] = args.delete(:id)
    args
  end

  def blueprint_name
    :private_api_assoc_with_po
  end

  def root_name
    :purchase_orders
  end

  def type_name
    :ticket
  end

  def additional_priv
    :edit_ticket_properties
  end
end
