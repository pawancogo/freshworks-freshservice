class Cmdb::ApiProductVendorsController < Cmdb::ApplicationController
  QUERY_PARAMS = %w(product_id vendor_id).freeze
  def index
    super
    @response_data = {product_vendors: @items}
    render '/response', status: 200
  end

  private

  def load_objects(items = scoper)
    super(product_vendors(params))
  end

  def product_vendors(params)
    condition = params.extract!(:product_id, :vendor_id).to_hash
    items = condition ? scoper.where(condition) : scoper.all
    arr = []
    items.each do |item|
      arr.push({
        vendor_id: item.vendor_id,
        product_id: item.product_id,
        price: item.price,
        quantity: item.quantity,
        warranty: item.warranty
    })
    end
    arr
  end

  def validate_filter_params
    params.permit( ApiConstants::DEFAULT_PARAMS + ApiConstants::PAGINATE_FIELDS + QUERY_PARAMS)
    @filter = FilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def scoper
    current_account.itil_product_vendors
  end
end
