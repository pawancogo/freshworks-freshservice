class Pom::PurchaseOrderAssocValidation < ApiValidation
  attr_accessor :item_ids, :type
  validates :item_ids, required: true, if: -> { @action == :create }, data_type: {rules: Array, allow_nil: false}, array: {custom_numericality: {only_integer: true, greater_than: 0}}, custom_length: {maximum: 50, message: :array_too_long, element_type: "IDs"}
  validates :type, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: %w(archived active) }, if: -> { @action.eql?('index') }

  def initialize(request_params)
    super(request_params, nil, false)
  end
end
