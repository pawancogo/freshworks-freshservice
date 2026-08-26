# frozen_string_literal: true
module BusinessRules::Executor
  # rubocop:disable Metrics/ClassLength
  class ServiceRequest < Base
    extend BusinessRules::Validator::ServiceRequest

    include BusinessRules::Helper::RequestedItemFieldHelper
    include BusinessRules::Helper::ServiceRequestExecutorHelper

    SERVICE_REQUEST_FIELDS = %w(attachment_ids)

    def initialize(entity, rule_filter, params, nscname, is_association, association_type, options)
      @params = @params_full = params
      @options = options

      @form_type = rule_filter[:form_type]
      @user_type = rule_filter[:user_type]

      @current_entity = entity
      RequestStore.store[:current_entity] = entity

      @entity = duplicate_entity

      @required_field_state = {}
      @priv_api_v2_errors = {}

      @rule_list = fetch_rules(add_item_id_filter(rule_filter, @entity))
    end

    private

    def run_rules
      @rule_list.each do |rule|
        if process_condition_block rule
          Rails.logger.debug "== Business Rules: Executing Actions: Validation=#{rule[:validation]}, == #{rule[:action]['action']} =="
          process_action_block rule
        elsif rule[:reverse]
          Rails.logger.debug "== Business Rules: Executing Reversal: Validation=#{rule[:validation]}, == #{rule[:action]['action']} =="
          process_actions(rule[:action]['action'], rule[:item_id], true) unless rule[:validation]
        end
      end
    end

    def process_condition_block(rule)
      any_or_all, condition_list = service_request_business_rules_conditions(rule)
      return true unless condition_list

      Rails.logger.debug "== Business Rules: Evaluating Condition : #{any_or_all} == #{condition_list} =="

      nested_condition = RuleEngine::NestedCondition.new(@entity, any_or_all.to_sym)
      nested_condition.process_block(condition_list)
    end

    def process_action_block(rule)
      action_block = rule[:action]['action']
      add_error(:validation, action_block[0]['name'][0], nil) and return if rule[:validation]
      process_actions(action_block, rule[:item_id])
    end

    # process_actions and validate iterations in service request executor are scoped to item requests in the service request as
    # opposed to other executors.

    # rubocop:disable Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/MethodLength
    def process_actions(action_list, item_id, reversal = false)
      action_list.each do |action|
        field_names = alter_field_names(action['name'])
        property = action['property'].to_sym

        field_names.each do |field_name|
          next if skip_field?(field_name, item_id)
          requested_item = requested_catalog_item_by_item_id(@entity, item_id)

          if custom_item_field?(field_name, requested_item)
            field = requested_item_field(field_name, requested_item)
            next if field.blank?
          end

          field_hash = item_field_hash(item_id, field_name)
          field_hash[:nested_field_names] ||= field.nested_fields.map(&:name) if field.try(:dependent?)

          case property
          when :enable
            field_hash[:editable] = true ^ reversal
          when :disable
            field_hash[:editable] = false ^ reversal
          when :mandate
            field_hash[:mandatory] = true ^ reversal
          when :unmandate
            field_hash[:mandatory] = false ^ reversal
          when :populate
            field_hash[:populate] = true ^ reversal
            field_hash[:dropdown_field_type] = dd_handler.dd_field_type(field_name, requested_item)

            if field_hash[:populate]
              field_hash[:remove] = false
              field_hash[:remove_values] = nil
              field_hash[:populate_values] = action['values']
            end
          when :remove
            field_hash[:remove] = true ^ reversal
            field_type = dd_handler.dd_field_type(field_name, requested_item)
            field_hash[:dropdown_field_type] = field_type

            field_hash[:remove_values] = dd_handler.reconcile_choices(field_type, (field_hash[:remove_values] || []), action['values']) if field_hash[:remove]
          end
        end
      end
    end
    # rubocop:enable Metrics/CyclomaticComplexity, Metrics/AbcSize, Metrics/MethodLength

    def validate
      @required_field_state.each do |item_id, item_fields|
        item_fields.each do |field_name, field_hash|
          requested_item = requested_catalog_item_by_item_id(@entity, item_id)
          value = field_value(field_name, requested_item, field_hash)

          return add_error(:mandatory, field_name, requested_item) if (field_hash[:mandatory] == true) && value_blank?(field_name, value, requested_item)
          return add_error(:disabled, field_name, requested_item) if (field_hash[:editable] == false) && value_changed?(field_name, value, requested_item)
          return add_error(:populate, field_name, requested_item) if (field_hash[:populate] == true) && !value_configured?(field_name, value, options_for_populate_validation(field_hash))
          return add_error(:populate, field_name, requested_item) if (field_hash[:remove] == true) && value_configured?(field_name, value, options_for_remove_validation(field_hash))
        end
      end
    end

    def alter_field_names(field_names)
      field_names.collect! { |f| (f == 'search_requester') ? 'requester' : f };
    end

    def field_value(field_name, requested_item, options = {})
      return @entity.try(field_name) if service_request_field?(field_name)
      return @params.dig(:attachments, requested_item.item.display_id) if field_name.eql?('attachment_ids')
      return requested_item.try(field_name) if default_item_field?(field_name)
      return bundleitem_included?(field_name) if bundled_item_field?(field_name)
      return @params['requested_for'] if field_name.eql?('requester')
      return @params['cc_emails'] if field_name.eql?('search_cc')

      return description_value if field_name == BusinessRules::Constants::DESCRIPTION_HTML # Handling it for only new forms

      return unless custom_item_field?(field_name, requested_item)

      value = requested_item.custom_field_values.dig(field_name)
      value = dd_handler.dd_value(field_name, options[:dropdown_field_type], requested_item) if options[:populate] || options[:remove]

      transform_values_for_special_cases(value, field_name, requested_item)
    end

    def desc_v1_value
      @params.dig("ticket_body_attributes", "description_html") || @params.dig("ticket_body_attributes", "description")
    end

    def desc_v2_value
      @params_full.dig("description") || @params_full['description_html']
    end

    def transform_values_for_special_cases(value, field_name, requested_item)
      return transform_checkbox_value(value, field_name, requested_item.item) if checkbox_field?(field_name, requested_item)
      value
    end

    def options_for_populate_validation(field_hash)
      { values: field_hash[:populate_values], dropdown_field_type: field_hash[:dropdown_field_type], property: :populate }
    end

    def options_for_remove_validation(field_hash)
      { values: field_hash[:remove_values], dropdown_field_type: field_hash[:dropdown_field_type], property: :remove }
    end

    def checkbox_field?(field_name, requested_item)
      requested_item_field(field_name, requested_item).field_type.eql?('custom_checkbox')
    end

    # checkbox fields are saved as false even if they are not given explicitly in API params.
    # hence check params to validate mandate action. checkbox values are transformed to 1 or 0.
    def transform_checkbox_value(value, field_name, item)
      return nil if @options[:api_version].present? && !checkbox_field_present_in_api?(item.display_id.to_s, field_name)
      value ? 1 : 0
    end

    def checkbox_field_present_in_api?(display_id, field_name)
      @params.dig('requested_item_values', display_id, 'requested_item_value_attributes').try(:key?, field_name)
    end

    # value of a bundled item will be 1 if its included and 0 otherwise
    def bundleitem_included?(field_name)
      @entity.requested_catalog_items.map(&:item_id).include?(field_name.split('_').last.to_i) ? 1 : 0
    end

    def value_blank?(field_name, value, requested_item)
      return false if sr_attachments?(field_name, requested_item.item.display_id)
      return value.blank? if field_name == BusinessRules::Constants::DESCRIPTION_HTML
      return value.eql?(0) if bundled_item_field?(field_name) || form_checkbox_field?(field_name, requested_item)
      value.blank?
    end

    def form_checkbox_field?(field_name, requested_item)
      @options[:api_version].blank? && checkbox_field?(field_name, requested_item)
    end

    def value_changed?(field_name, value, requested_item)
      return true if attachments?(field_name) && !Account.current.itsm_sr_item_attachment?
      if @form_type.eql?(:edit_form)
        exisiting_value = field_value(field_name, requested_catalog_item_by_id(@current_entity, current_requested_catalog_item_id))

        return false if (exisiting_value.blank? && value.blank?) || (exisiting_value == value)
        value != exisiting_value
      else
        value.present? && value != compute_default_value(field_name, requested_item)
      end
    end

    def add_mandatory_error(field_name, requested_item)
      @current_entity.errors.add(
        :business_rules,
        I18n.t(
          'js_translations.business_rules.error_messages.field_is_mandatory',
            label: field_label(field_name, requested_item)
        )
      )
    end

    def add_disabled_error(field_name, requested_item)
      @current_entity.errors.add(
        :business_rules,
        I18n.t(
          'js_translations.business_rules.error_messages.field_is_disabled',
            label: field_label(field_name, requested_item)
        )
      )
    end

    def add_populate_error(field_name, requested_item)
      @current_entity.errors.add(
        :business_rules,
        I18n.t(
          'js_translations.business_rules.error_messages.field_is_invalid',
          **{ label: field_label(field_name, requested_item) }
        )
      )
    end

    def add_error(error_name, field_name, requested_item)
      @priv_api_v2_errors[error_name] = field_name
      add_validation_error(field_name) and return if error_name.eql?(:validation)

      send("add_#{error_name}_error", field_name, requested_item)
    end

    def compute_default_value(field_name, requested_item)
      return 1 if field_name.eql?('quantity')
      return User.current.email if field_name.eql?('requester')
      return '' if field_name.eql?('search_cc')
      return [] if field_name.eql?('attachment_ids')
      return '' if field_name == BusinessRules::Constants::DESCRIPTION_HTML
      return 0 if bundled_item_field?(field_name) || checkbox_field?(field_name, requested_item)
    end

    def field_label(field_name, requested_item)
      field_name = 'bundleitem' if bundled_item_field?(field_name)
      requested_item_field(field_name, requested_item).try(:label) || I18n.t("js_translations.business_rules.fields.#{field_name}")
    end

    def duplicate_entity
      return duplicate_for_edit if @form_type.eql?(:edit_form)
      duplicate_for_new
    end

    # An exisitng service request may have multiple requests for the same catalog item.
    # we only copy the item request being edited to the duplicate service request such that the duplicate will have only one item request.

    def duplicate_for_edit
      duplicate_entity = @current_entity.dup

      duplicate_entity.build_requested_catalog_items(edit_form_item, edit_form_params(edit_form_item.id))
      duplicate_entity.requested_catalog_items.first.service_request = duplicate_entity # establish reverse relation

      duplicate_entity.id = RequestStore.store[:current_entity].id
      duplicate_entity
    end

    def edit_form_params(item_id)
      (@params[:catalog_requested_item] || @params[:requested_item] ).deep_dup.merge!(item_id: item_id, selected: true)
    end

    def edit_form_item
      @_edit_form_item ||= requested_catalog_item_by_id(@current_entity, current_requested_catalog_item_id).item
    end

    # All requested items in a new service request will be distinct.
    # duplicate of the service request will be created from the request params and will have all the item requests.

    def duplicate_for_new
      duplicate_entity = @current_entity.dup
      duplicate_entity.build_itil_ticket(requested_for: new_form_requested_for_user_id)

      build_new_item_requests(duplicate_entity)
      duplicate_entity.requested_catalog_items.each { |req_item| req_item.service_request = duplicate_entity } # establish reverse relation

      duplicate_entity
    end

    def build_new_item_requests(duplicate_entity)
      @params[:requested_item_values].deep_dup.each do |item_id, values|
        next unless values[:selected].to_s.eql?('true')
        values[:item] = @params[:requested_item_values][item_id][:item] # As deep_dup will remove item_id from item
        duplicate_entity.build_requested_catalog_items(values[:item] || Account.current.catalog_items.find(values[:item_id]), values)
      end
    end

    def new_form_requested_for_user_id
      @current_entity.service_requested_for.try(:id)
    end

    # maintain field states separately for each requested item
    def item_field_hash(item_id, field_name)
      @required_field_state[item_id.to_s] ||= {}
      @required_field_state[item_id.to_s][field_name] ||= {}
    end

    def requested_catalog_item_by_item_id(entity, id)
      entity.requested_catalog_items.detect { |rci| rci.item_id.eql?(id.to_i) }
    end

    def requested_catalog_item_by_id(entity, id)
      entity.requested_catalog_items.detect { |rci| rci.id.eql?(id.to_i) }
    end

    def service_request_field?(field_name)
      SERVICE_REQUEST_FIELDS.include?(field_name) && !Account.current.itsm_sr_item_attachment?
    end

    def skip_field?(field_name, item_id)
      (field_name == BusinessRules::Constants::DESCRIPTION_HTML && (eob_context? || @options[:skip_description])) || (field_name.eql?('attachment_ids') && skip_attachments?(item_id)) ||
        (bundled_item_field?(field_name) && edit_or_eob_form?)
    end

    def skip_attachments?(item_id)
      return true if edit_or_eob_form? && !Account.current.itsm_sr_item_attachment?
      return true if @options[:api_version].eql?(:v1)
      return true if attachment_invisible?(item_id)
    end

    def attachment_invisible?(item_id)
      !Account.current.catalog_items.find_by(id: item_id)&.attachment_visibility
    end

    def edit_or_eob_form?
      return @_edit_or_eob_form if defined? @_edit_or_eob_form
      @_edit_or_eob_form = @form_type.eql?(:edit_form) || eob_context?
    end

    def bundled_item_field?(field_name)
      field_name.match(/^bundleitem_([0-9]+)$/)
    end

    def sr_attachments?(field_name, item_id)
      return false unless field_name.eql?('attachment_ids')
      Account.current.itsm_sr_item_attachment? ? request_item_attachment_present?(item_id) : attachments?(field_name)
    end

    # request_item_file - agent and support v1 portal; ticket_file - support v2 portal; attachments - api v2
    def attachment_present?(param_hash)
      param_hash.keys.grep(/request_item_file|ticket_file|attachments/).present?
    end

    def request_item_attachment_present?(item_id)
      attachment_present?(@params) && (@params.dig(:attachments, item_id).present? || @params.dig(:cloud_attachments, item_id).present?)
    end

    def eob_context?
      return @_eob_context if defined? @_eob_context
      @eob_context = @options[:context].eql?(:employee_onboarding)
    end

    def module_type
      'ServiceRequest'
    end
  end
  # rubocop:enable Metrics/ClassLength
end
