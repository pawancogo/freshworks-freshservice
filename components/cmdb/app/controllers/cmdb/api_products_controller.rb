class Cmdb::ApiProductsController < Cmdb::ApplicationController
	include Cmdb::ProductConstants

	before_action :validate_filter_params, only: [:index, :search, :list]
  before_action :validate_include_param, only: [:show], if: :private_api?

  def create
    if @item.save
      render_view(Cmdb::ProductBlueprint, @item, 201, {view: :public_api, root: :product}, true)
    else
      render_custom_errors
    end
  end

  def index
    super
    render_view(Cmdb::ProductBlueprint, @items, :ok, {view: :public_api, root: :products})
  end

  def show
    super
		options = {view: :public_api, root: :product}
		options[:vendors] = fetch_vendors_for_a_product if private_api? && include_vendors?
    render_view(Cmdb::ProductBlueprint, @item, :ok, options)
  end

  def update
    if @item.update(params[cname])
      render_view(Cmdb::ProductBlueprint, @item, :ok, {view: :public_api, root: :product})
    else
      render_custom_errors
    end
  end

	def list
		search_term = params[:q].try(:strip)
		per_page = params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
		if search_term.present?
			products = scoper.search(current_account.id, search_term, params[:page], request.try(:uuid), per_page, true)
			products = apply_filters(products)
		else
			products = apply_filters(scoper).order(:name)
		end

		render_view(Cmdb::ProductBlueprint, paginate_items(products), :ok, { view: :list, root: :products })
	end

	def search
		search_term = params[:q].try(:strip)
		products = scoper.search(current_account.id, search_term, params[:page], request.try(:uuid), params[:per_page])
		@response_data = {
				products: products.map do |product|
					{
							id: product.id,
							name: product.name,
							descriptionText: product.description
					}
				end
		}
		render "/response"
	end

	private

	def apply_filters(scope)
		scope = filter_by_type_and_status(scope)
		scope = filter_without_vendor(scope) if params[:exclude_vendor].present?
		scope
	end

	def filter_by_type_and_status(scope)
		scope = scope.where.not(status: Itil::Product::STATUS_KEYS_BY_TOKEN[:retired])

		if params[:item_type].present?
			values = if params[:ci_type_id].present?
								 params[:ci_type_id]
							 else
								 (params[:item_type] == Cmdb::ProductConstants::ITEM_TYPE[:loaner]) ? current_account.ci_types.hardware.visible_subtree_ids : nil
   end
			scope = scope.where(ci_type_id: values) if values.present?
		elsif params[:ci_type_id].present?
			ci_type = Cmdb::CiType.find_from_cache({ id: params[:ci_type_id] }, true)
			scope = scope.where(category_id: ci_type.root_id) if ci_type.present?
		end

		scope
	end

	def filter_without_vendor(scope)
		join_sql = 'LEFT JOIN itil_product_vendors ON itil_product_vendors.product_id = itil_products.id'
		where_condition = ActiveRecord::Base.send(:sanitize_sql_array,
																							['itil_product_vendors.vendor_id IS NULL OR itil_product_vendors.vendor_id != ?', params[:exclude_vendor]]
		)
		scope.joins(join_sql).where(where_condition)
	end

		def scoper
			current_account.itil_products
		end

		def feature_name
			:cmdb
		end

	def accessible_permit_keys
		FIELDS | ((create? && partner_migration?) ? ['created_at'] : [])
	end
	def validate_filter_params
    permitted_fields = ApiConstants::DEFAULT_PARAMS + ApiConstants::PAGINATE_FIELDS
    permitted_fields += case @action
                        when :search
                          Cmdb::ProductConstants::SEARCH_FIELDS
                        when :list
                          Cmdb::ProductConstants::LIST_FIELDS
                        else
                          []
    end
    params.permit(permitted_fields)
    product_filter = Cmdb::ProductFilterValidation.new(params, nil, true)
    render_custom_errors(product_filter, true) unless product_filter.valid?
  end

	def validate_include_param
		return unless params.include?('include')
		allowed_include = Cmdb::ProductConstants::INCLUDE_OPTIONS
		include_validation = ApiIncludeValidation.new(params, allowed_include)
		render_custom_errors(include_validation, true) unless include_validation.valid?
	end

	def validate_params
		ParamsHelper.assign_and_clean_params(FIELD_MAPPINGS.invert, params[cname])
		product_filter = Cmdb::ProductFilterValidation.new(params)
		render_custom_errors(product_filter, true) unless product_filter.valid?
	end

	def sanitize_params
		set_status_and_acq_mode_params
		product_delegator = Cmdb::ProductDelegator.new(params[cname])
		render_custom_errors(product_delegator, true) unless product_delegator.valid?
	end

	def set_status_and_acq_mode_params
		status = params[cname]['status']
		acq_mode = params[cname]['acq_mode']
		params[cname]['status'] = Itil::Product::STATUS_NAMES_BY_KEY.invert[status] if status
		params[cname]['acq_mode'] = Itil::Product::MODE_NAMES_BY_KEY.invert[acq_mode] if acq_mode
	end

		def nscname
			:product
		end

		def set_custom_errors(item = @item)
			ErrorHelper.rename_error_fields(FIELD_MAPPINGS, item)
		end

		def error_options_mappings
			FIELD_MAPPINGS
		end

	def include_vendors?
		params[:include]&.include?(Cmdb::ProductConstants::INCLUDE_OPTION_VENDORS)
	end

	def fetch_vendors_for_a_product
		@item.vendors.order(updated_at: :desc).limit(Cmdb::ProductConstants::MAX_PRODUCT_VENDORS)
	end
end
