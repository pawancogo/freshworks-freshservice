class Pom::ReverseAssocDelegator < BaseDelegator
  validate :validate_type
  validate :validate_uniq_association

  def validate_type
    existing_data = Pom::PurchaseOrder.permissible(User.current).where(display_id: @ids).pluck(:display_id)
    if existing_data.size != @ids.count
      (@ids - existing_data).each do |key|
        errors.add("id #{key}", "Invalid #{@type}")
      end
    end
  end

  def validate_uniq_association
    existing_po_ids = Pom::PurchaseOrderAssociation.where(item_id: @item.id,
                                                          module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[@type]).pluck("purchase_order_id")
    existing_display_ids = Pom::PurchaseOrder.where(id: existing_po_ids).pluck("display_id").flatten
    (existing_display_ids & @ids).each do |id|
      errors.add("id #{id}", 'Duplicate association') if existing_display_ids.include?(id)
    end
  end

  def initialize(params, type, item)
    @type = type
    @ids = params["purchase_order_ids"]
    @item = item
  end
end