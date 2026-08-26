class Itil::CustomReports::CmdbController < Itil::CustomReportsController

	before_action { |c| c.requires_feature MODULE_VS_FEATURE["cmdb"] }

	include Itil::CustomReports::Constants::CmdbConstants
	include Itil::CustomReports::Cmdb::PropertiesHelper
	
	around_action :run_with_privilege, only: [:update, :destroy], if: :privileged_user?

	def current_module
		@current_module = MODULE_NAME_BY_KEY[5]
	end

	def handle_failure
		@ci_data = [@filter_list.find{|i| i[:fieldtype] == "default_ci_type"}]
		super({:ci_type_id => @ci_data.first[:value]})
		@edit_filter_data =  @edit_filter_data - @ci_data
	end
	
  	#vel -  this  method can be moved to CmdbController - DONE
	def fetch_cmdb_ci_type_property_set
		respond_to do |format|
			format.js {
				@properties_obj =  Itil::CustomReports::ConstantFactory.get_properties_class(:cmdb).new()
				@properties_obj.fetch_properties({:ci_type_id => params[:ci_type_id].to_i})
				render :partial => 'itil/custom_reports/cmdb/set_ci_type_properties.rjs'
			}
		end
	end

	
	def fetch_option_list 
		list= [["-1", I18n.t('none')]]
		if FILTER_AJAX_DOMTYPE_BY_FIELDTYPE.keys.include?(params[:field_type].to_sym)
			case params[:field_type].to_sym
				when :general_department
					list += get_department_list
				when :general_location
					list += get_location_list
				when :default_product
					ci_type = Account.current.ci_types.find_by(id: params[:ci_type_id])
					list += get_product_list(ci_type) 
				when :default_vendor
					list += get_vendor_list
				when :default_domain
					list += get_domain_list
			end
		end
		render :json => list.to_json
	end

	def get_mandatory_fields
		[{:name => "name", :label => I18n.t('custom_reports.cmdb.field.name'),    :field_type => "general_name"}]
	end

	private
	
	def get_prefetch_filter
		selected_filters = super
		if params[:ci_filter].present?  
			selected_ci = decode_and_symbolize(params[:ci_filter])
			if params[:id].present? #Edit case
				ci_filter = selected_filters.find{|i| i[:fieldtype].eql?("default_ci_type")}
				selected_filters = PREFETCH_FILTER + selected_ci if ci_filter[:value] != selected_ci.first[:value]
			else # New case
				selected_filters +=  selected_ci 
			end
		end
		selected_filters
	end

	def privileged_user?
		current_user.privilege?(:admin_tasks) or current_user.owns_object?(@c_report)
	end

	def run_with_privilege
		yield
	end

end