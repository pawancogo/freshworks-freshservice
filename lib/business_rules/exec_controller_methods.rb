# frozen_string_literal: true
module BusinessRules::ExecControllerMethods
  def render_business_rule_error
    render_errors(@br_object.errors)
  end

  # options[:api_layer] = true, Ex: @item.errors = {:business_rules=>[{:validation=>"customized error message"}, {:disabled=>"priority"}]}
  # options[:api_layer] = false, Ex: @item.errors = {:business_rules=>["customized error message", "Business Rules Violated - Priority cannot be edited"]}
  def validate_business_rules(user_type, form_type, parameters, nscname, obj = (@item || @ticket), is_association = false, association_type = nil, options = {})
    if ::Current::PartnerMigration.partner_migration_enabled?
      Rails.logger.info("Skipping Business Rules in bulk APIs for account - #{Account.current.id} - #{user_type} - #{form_type} - #{obj}")
      return
    end
    @br_object = obj

    module_type = obj_module_type(options)
    module_br_klass = BusinessRules::Executor.const_get("#{capitalized_module_type(module_type)}")
    Rails.logger.debug "== Business Rules: UserType: #{user_type}, FormType: #{form_type} =="
    Rails.logger.info "Business Rules : UserType: #{user_type}, ModuleType: #{module_type} , FormType: #{form_type}, BrKlass: #{module_br_klass}"

    scope_begin_rescue do
      @executor = module_br_klass.new(
        obj,
        {module_type: module_type,
          form_type: form_type,
          user_type: user_type,
          rule_type: :both},
        parameters,
        nscname,
        is_association,
        association_type,
        options.merge(is_mobile: mobile_br_request?))
      # Here we are trying to hold the validation value aross multiple entities in a single request
      return unless instance_variable_defined?("@br_valid_#{module_type}") ? instance_variable_get("@br_valid_#{module_type}") : br_valid?(module_br_klass, module_type, is_association, association_type)

      @executor.execute
    end
    return unless obj.errors.include?(:business_rules)

    @br_err_msg = if obj.errors.is_a?(ActiveModel::Errors)
      obj.errors.where(:business_rules).first.message
    else
      obj.errors[:business_rules].first
    end
    Rails.logger.debug "== Business Rules: Has Error #{@br_err_msg} =="
    Rails.logger.info "Business Rules has error #{@br_err_msg} and object value #{@br_object}"

    render_business_rule_error if options.fetch(:render, true)
  end

  def br_unmandate_list # This is used for removing the mandated errors in API
    field_list = []
    required_field_state = @executor.present? ? @executor.required_field_state : {}
    required_field_state.each do |field_name, field_hash|
      field_list << field_name if field_hash[:mandatory] == false
    end
    field_list
  end

  def init_business_rules_hidden_fields(entity, user_type)
    req_catalog_items = run_show_hide_rules?(entity) ? entity.requested_catalog_items : []

    @hidden_req_item_fields = req_catalog_items.each_with_object({}) do |rci, output|
      output[rci.id.to_s] = requested_item_hidden_fields(entity, rci, user_type)
    end
  end

  def sr_br_executor(entity, user_type)
    BusinessRules::Executor::ServiceRequestFields.new(entity, user_type).tap(&:execute)
  end

  def service_request_field_unmandate_list
    @_item_field_unmandate_list ||= executor_req_field_state.each_with_object({}) do |(item_id, item_fields), output|
      item_fields.each do |field_name, field_hash|
        if field_hash[:mandatory].eql?(false)
          output[item_id] ||= []
          output[item_id] << field_name
          output[item_id].concat(field_hash[:nested_field_names] || [])
        end
      end
    end
  end

  def service_request_item_unmandate_list
    @_item_unmandate_list ||= executor_req_field_state.each_with_object([]) do |(_, item_fields), output|
      item_fields.each do |field_name, field_hash|
        output << field_name.split('_').last.to_i if field_name.match(/bundleitem_[0-9]+/) && field_hash[:mandatory].eql?(false)
      end
    end
  end

  def eob_item_hidden_fields(item_id, item_values)
    rule_filter = { module_type: :service_request, form_type: :edit_form, user_type: :requester, rule_type: :client_side }
    scope_begin_rescue do
      Rails.logger.debug "== EOB Show Hide Business Rules: UserType: :requester =="

      # Employee Onboarding requests will not have an exisitng service request. we will have to create a stand in service request
      # with the values for the item fields from the onboarding request.

      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(
        nil,
        rule_filter,
        nil,
        item_id: item_id, context: :employee_onboarding, rci_values: item_values
      )
      return ( show_hide_executor.hidden_item_fields.dig(item_id) || [] )
    end
    []
  end

  def requested_item_hidden_fields(entity, req_item, user_type)
    rule_filter = { module_type: :service_request, form_type: :edit_form, user_type: user_type, rule_type: :client_side }
    scope_begin_rescue do
      Rails.logger.debug "== Show Hide Business Rules: UserType: #{user_type} =="

      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(entity, rule_filter, req_item.id)
      return ( show_hide_executor.hidden_item_fields.dig(req_item.item_id.to_s) || [] )
    end
    []
  end

  private

  def br_valid?(module_br_klass, module_type, is_association, association_type)
    instance_variable_set("@br_valid_#{module_type}", module_br_klass.validate({module_type: module_type, is_association: is_association, association_type: association_type, is_mobile: mobile_br_request? }))
  end

  def mobile_br_request?
    is_native_mobile? if defined? is_native_mobile?
  end

  def populate_private_api_br_errors(errors) # Handled for Ember
    error_hash = { errors: [message: ErrorConstants::ERROR_MESSAGES[:violated_business_rules], description: {}, code: 'violated_business_rules'], status: :bad_request }
    errors.each do |error|
      k = error.keys.first
      if k == :validation
        error_hash[:errors][0][:description][:custom_validation] = error.values.first
      elsif k == :populate
        error_hash[:errors][0][:description][:field_is_invalid] = error.values.first
      else
        error_hash[:errors][0][:description]["field_is_#{k}"] = error.values.first
      end
    end
    error_hash
  end

  def scope_begin_rescue
    begin
      yield
    rescue => e
      NewRelic::Agent.notice_error(e, description: "Error while executing Business Rules for AccountID = #{Account.current.id}")
      Rails.logger.error("== Error while executing Business Rules - Exception Trace : #{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")} ==")
    end

    Rails.logger.debug '== Business Rules Executed Successfully =='
  end

  def obj_module_type(options)
    return :service_request if service_request_module?(options)
    @br_object.class.name.demodulize.downcase.to_sym
  end

  def service_request_module?(options)
    %i(catalog_item employee_onboarding).include?(options[:context])
  end

  def run_show_hide_rules?(entity)
    BusinessRules::Executor::ServiceRequest.validate_show_hide(entity)
  end

  def capitalized_module_type(module_type)
    return 'ServiceRequest' if module_type.eql?(:service_request)
    module_type.capitalize
  end

  def executor_req_field_state
    @executor&.required_field_state || {}
  end
end
