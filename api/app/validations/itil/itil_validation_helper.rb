module Itil::ItilValidationHelper
  include ParserUtil

  DROP_FIELDS = %w[custom_dropdown nested_field custom_multi_select_dropdown custom_lookup custom_multi_lookup]

  def initialize(request_params, item , allow_string_param = false) #todo
    @status_ids = request_params[:statuses]
    @change_type_ids = request_params[:change_types]
    super(request_params, item, allow_string_param)
    @description = item.description_html if !request_params.key?(:description) && item
    department ||= item.department_id if item
    @item = item
    fill_custom_fields(request_params, item.custom_field_via_mapping) if item && item.custom_field_via_mapping.present?
    @email = extract_email(@email) if @email && private_api?
  end

  def required_default_fields
    closure_status = required_based_on_status?
    default_fields.select { |x| (x.required || (x.required_for_closure && closure_status)) }
  end
  
  def custom_non_dropdown_fields
    cust_fields.select { |c| (!c.is_default_field? && DROP_FIELDS.exclude?(c.field_type)) }
  end

  def custom_multi_select_fields
    cust_fields.select { |c| c.multi_select_field? }
  end

  def custom_lookup_fields
    cust_fields.select { |c| c.all_lookup_field? }
  end
end