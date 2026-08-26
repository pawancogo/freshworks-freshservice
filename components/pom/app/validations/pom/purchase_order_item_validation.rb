class Pom::PurchaseOrderItemValidation < ApiValidation
  attr_accessor :item_name, :description, :cost, :tax_percentage, :quantity, :item_type, :item_id

  validates :description, data_type: {rules: String}, custom_length: {maximum: Pom::Constant::TITLE_MAX_LENGTH, message: :too_long_too_short}, allow_nil: true, required: false
  validates :cost, custom_numericality: {only_integer: false, greater_than_or_equal_to: 0, message: :positive_number}, required: true
  validates :item_type, custom_numericality: {only_integer: true, greater_than: 0}, required: true
  validates :item_type, inclusion: { in: :allowed_item_types, message: :inclusion }
  validates :tax_percentage, custom_numericality: {only_integer: false, greater_than_or_equal_to: 0, message: :positive_number}
  validates :quantity, custom_numericality: {only_integer: true, greater_than: 0}, required: true
  validates :item_name, data_type: {rules: String}, custom_length: {maximum: Pom::Constant::TITLE_MAX_LENGTH, message: :too_long_too_short}
  validates :item_id, custom_numericality: {only_integer: true, greater_than: 0}
  validates :item_id, required: true, if: -> { item_type != Pom::PurchaseOrderItem::ITEM_TYPE[:other] }
  validates :item_name, required: true

  private

  def allowed_item_types
    if Account.current.itam_powered_from_device42?
      @allowed_item_types ||= Pom::PurchaseOrderItem::DEVICE42_ITEM_TYPES
    else
      @allowed_item_types ||= Pom::PurchaseOrderItem::FRESHSERVICE_ITEM_TYPES
    end
  end
end
