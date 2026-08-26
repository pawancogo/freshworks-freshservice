module Bot::ItemMethods
  include Catalog::LoanedAssetHelper
  include Support::Catalog::Items::Access
  include Support::Catalog::Items::PlaceOrder
  include LookupFields::HandlerMethods

  private

  # Additional Item Methods
  def additional_items_scoper
    @additional_items ||= (@item || item).additional_items.visible.active.visible_to_user(current_user).includes(:icon)
    @additional_items = @additional_items.accessible_to_client(params[:applicable_to_workspace_id]) if params[:applicable_to_workspace_id].present?
    @additional_items = @additional_items.from_portal_workspaces if support_portal_context?

    @additional_items = @additional_items.select('catalog_items.*, catalog_additional_items.mandatory as mandatory')
      .order('catalog_additional_items.position, catalog_additional_items.id')
      .paginate(page_params)
  end

  def support_portal_context?
    defined?(@is_support_portal) && @is_support_portal
  end
  # Additional Item Methods
end
