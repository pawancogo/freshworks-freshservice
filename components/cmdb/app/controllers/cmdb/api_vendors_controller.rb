class Cmdb::ApiVendorsController < Cmdb::ApplicationController
	include Cmdb::VendorConstants

	before_action :validate_filter_params, only: [:index, :search, :list]

  def show
    render_view(Cmdb::VendorBlueprint, @item, 200, { view: :public_api_show, root: :vendor })
  end

  def index
    super
    render_view(Cmdb::VendorBlueprint, @items, 200, { view: :public_api_show, root: :vendors })
  end

 	def create
		if @item.save
      render_view(Cmdb::VendorBlueprint, @item, 201, { view: :public_api_show, root: :vendor })
		else
			render_custom_errors
		end
	end

 	def update
		if @item.update(params[cname])
      render_view(Cmdb::VendorBlueprint, @item, 200, { view: :public_api_show, root: :vendor })
		else
			render_custom_errors
		end
	end

	def search
		search_term = params[:q].try(:strip)
		vendors = scoper.search(current_account.id, search_term, params[:page], request.try(:uuid), params[:per_page])
		@response_data = { 
			vendors: vendors.map { |vendor|
				{
					id: vendor.id,
					name: vendor.name
				}
			}
		}
		render "/response"
	end

	def list
		search_term = params[:q].try(:strip)
		per_page = params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
		if params[:product_id].present? && params[:product_id].to_i == 0 # Added for case where we need to select product before loading vendors ( Inventory -> create/edit form )
			vendors = []
		elsif search_term.present?
			vendors = scoper.search(current_account.id, search_term, params[:page], request.try(:uuid), per_page, true)
			vendors = apply_filters(vendors)
		else
			vendors = apply_filters(scoper).order(:name)
		end
		render_view(Cmdb::VendorBlueprint, paginate_items(vendors), :ok, { view: :list, root: :vendors })
	end

 	private

 	  def apply_filters(scope)
		scope = products_filter(scope) if params[:product_id].present?
		scope = exclude_vendors(scope) if params[:exclude_vendors].present?
		scope
	end

	def products_filter(scope)
		join_sql = 'INNER JOIN itil_product_vendors ON itil_product_vendors.vendor_id = itil_vendors.id'
		where_condition = ActiveRecord::Base.send(:sanitize_sql_array,
																							['itil_product_vendors.product_id = ?', params[:product_id].to_i]
		)
		scope.joins(join_sql).where(where_condition).select('itil_vendors.*').group('itil_vendors.id')
	end

	def exclude_vendors(scope)
		exclude_vendors = params[:exclude_vendors].to_s.split(',').map(&:to_i).uniq
		where_condition = ActiveRecord::Base.send(:sanitize_sql_array,
																							['itil_vendors.id not in (?)', exclude_vendors]
		)
		scope.where(where_condition)
	end

	
		def scoper
			current_account.itil_vendors
		end

		def load_objects
			items = scoper.includes(:address, :flexifield_0, :flexifield_1).order(order_clause)
			super(items)
		end

		def validate_filter_params
			permitted_fields = ApiConstants::DEFAULT_PARAMS + ApiConstants::PAGINATE_FIELDS
      permitted_fields += case @action
                        when :search
                          Cmdb::VendorConstants::SEARCH_FIELDS
                        when :list
                          Cmdb::VendorConstants::LIST_FIELDS
                        else
                          []
      end
      params.permit(permitted_fields)
			vendor_filter = Cmdb::VendorFilterValidation.new(params, nil, true)
			render_custom_errors(vendor_filter, true) unless vendor_filter.valid?
		end

 		def permit_params
			ParamsHelper.assign_and_clean_params(ADDRESS_FIELD_MAPPINGS.invert, params[cname][:address]) unless params[cname][:address].blank?
			ParamsHelper.assign_and_clean_params(FIELD_MAPPINGS.invert, params[cname])
			super
		end

		def custom_fields
			current_account.vendor_form.custom_fields.map(&:name).each_with_object([]) do |cf, res|
				field = cf.starts_with?('cf_') ? cf[3..-1] : cf
				res.push(field)
			end
		end

		def accessible_permit_keys
			fields = ApiConstants::DEFAULT_INDEX_FIELDS | FIELDS | [ 'address_attributes' => ADDRESS_FIELDS ] | [ 'custom_fields' => custom_fields ]
			fields |= ['created_at'] if create? && partner_migration?
			fields
		end

		def validate_params
			vendor_filter = Cmdb::VendorFilterValidation.new(params)
			render_custom_errors(vendor_filter, true) unless vendor_filter.valid?
		end

 		def sanitize_params
    params[cname].delete(:primary_contact_id)
			param_cust_fields = params[cname][:custom_fields]
			params[cname][:custom_fields] = {}.tap{ |h| param_cust_fields.each {|key,value| h["cf_#{key}"] = value}} if param_cust_fields.present?
			ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field},params[cname])
		end

		def set_custom_errors(item = @item)
			ErrorHelper.rename_error_fields(FIELD_MAPPINGS.merge(ADDRESS_FIELD_MAPPINGS), item)
		end

		def error_options_mappings
			FIELD_MAPPINGS.merge(ADDRESS_FIELD_MAPPINGS)
		end

		def order_clause
			{ DEFAULT_ORDER_BY => DEFAULT_ORDER_TYPE }
		end
		
		def feature_name 
			:cmdb
		end

end
