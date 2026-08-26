# frozen_string_literal: true
module BusinessRules::Executor
  class Base
    include ParserUtil
    include BusinessRules::ModelHelper
    include BusinessRules::Constants
    include Itil::LookupMultiselectCommonMethods

    attr_reader :required_field_state

    # Initialize business rules with required properties
    # :nocov:
    def initialize(entity, rule_filter, params, nscname, is_association, association_type, options = {})
      @entity = entity.dup
      @entity.flexifield = entity.flexifield.dup if entity.is_a?(Helpdesk::Ticket)
      @params = nscname.nil? ? params : params[nscname]
      @params_full = params
      @bypass_mandatory = params[:bypass_mandatory].present? && params[:bypass_mandatory].to_bool
      @form_type = rule_filter[:form_type]
      RequestStore.store[:current_entity] = entity
      @current_entity = entity
      @required_field_state = {}
      @init_field_hash = Proc.new { |field_name| @required_field_state[field_name] = {} }
      @user_type = rule_filter[:user_type]
      if ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(options[:current_action])
        rule_filter[:workspace_id] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
          RequestStore.store[:default_entity] = entity
          rule_filter[:workspace_id] << params[:workspace_id]
          rule_filter[:filter_by_move_form_action] = true
      else
        rule_filter[:workspace_id] = entity.workspace.workspace_condition
        rule_filter[:filter_by_default_form_action] = true
      end
      @rule_list = fetch_rules rule_filter
      @is_association = is_association
      @association_type = association_type
      @priv_api_v2_errors = {}
      @options = options
    end
    # :nocov:

    FIELD_MAP = {}

    def pre_process
    end

    def execute
      # return when no backend business rules are configured
      return if @rule_list.empty?
      pre_process
      run_rules
      validate
    end

    private

    def run_rules
      @rule_list.each do |rule|
        if process_condition_block rule
          Rails.logger.debug "== Business Rules: Executing Actions: Validation=#{rule[:validation]}, == #{rule[:action]["action"]} =="
          process_action_block rule
        elsif rule[:reverse]
          Rails.logger.debug "== Business Rules: Executing Reversal: Validation=#{rule[:validation]}, == #{rule[:action]["action"]} =="
          process_actions(rule[:action]['action'], true) unless rule[:validation]
        end
      end
    end

    def process_condition_block(rule)
      any_or_all, simple_condition_list = rule[:condition].first # when we support multiple nested conditions this area should to be modified.
      return true unless simple_condition_list

      # portal conditions are to be considered only for UI execution and skipped in backend execution. hence removing them.
      remove_portal_conditions(simple_condition_list)

      # Return true if there are no conditions after removing portal conditions, similar to an empty condition list
      return true unless simple_condition_list.present?

      Rails.logger.debug "== Business Rules: Evaluating Condition : #{any_or_all} == #{simple_condition_list} =="

      nested_condition = RuleEngine::NestedCondition.new(@entity, any_or_all.to_sym)
      nested_condition.process_block(simple_condition_list)
    end

    def process_action_block(rule)
      action_block = rule[:action]['action']
      add_error(:validation, action_block[0]['name'][0]) and return if rule[:validation]
      process_actions action_block
    end

    # Invoked after evaluation of business rule conditions.
    # Reversal flag indicates, we need to perform the reversal operation. It will be true, when condition evaluates to false.
    #
    # Performs actions when a BusinessRule condition evaluate to true.
    #   Ex: Mandate action makes a field mandatory.
    #
    # Performs reversal when a BusinessRule condition evaluates to false.
    #   Ex: Mandate action reverses the field property to un-mandatory.
    #
    # An XOR operator is used to toggle the expected behaviour upon reversal.
    # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
    def process_actions(action_list, reversal = false)
      # iterate through each action and set needed dimensions for the field
      current_action = ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action]) ? MOVE_FORM_ACTION : DEFAULT_FORM_ACTION
      action_list.each do |action|
        field_names = alter_field_names(action['name'])
        property = action['property'].to_sym
        field_names.each do |field_name|
          next if @skip_fields&.include?(field_name) || @skip_properties&.include?(property) ||
            skip_lookup_action(field_name) || (!field_valid_for_action?(field_name, action, current_action))
          field_hash = @required_field_state[field_name] || @init_field_hash.call(field_name)
          case property
          when :enable
            field_hash[:editable] = true ^ reversal
          when :disable
            field_hash[:editable] = false ^ reversal
          when :mandate
            field_hash[:mandatory ] = @bypass_mandatory ? false : (true ^ reversal)
          when :unmandate
            field_hash[:mandatory ] = @bypass_mandatory ? false : (false ^ reversal)
          when :populate
            field_hash[:populate] = true ^ reversal

            field_hash[:dropdown_field_type] = dd_handler.dd_field_type(field_name)

            if field_hash[:populate]
              field_hash[:remove] = false

              field_hash[:remove_values] = nil

              field_hash[:populate_values] = action['values']
            end
          when :remove
            field_hash[:remove] = true ^ reversal

            field_type = dd_handler.dd_field_type(field_name)

            field_hash[:dropdown_field_type] = field_type

            field_hash[:remove_values] = dd_handler.reconcile_choices(field_type, (field_hash[:remove_values] || []), action["values"]) if field_hash[:remove]
          end
        end
      end
    end

    def validate
      @required_field_state.each do |field_name, field_hash|
        attr_value = field_value(field_name, @entity, false, field_hash)
        attr_value.reject!(&:blank?) if attr_value.is_a?(Array)
        add_error(:mandatory, field_name) and return if (field_hash[:mandatory] == true) && value_blank?(field_name, attr_value)
        add_error(:disabled, field_name) and return if (field_hash[:editable] == false) && action_based_br_validation?(field_name)
        add_error(:disabled, field_name) and return if (field_hash[:editable] == false) && value_changed?(field_name, attr_value, field_hash)

        opts = {values: field_hash[:populate_values], dropdown_field_type: field_hash[:dropdown_field_type], property: :populate}
        add_error(:populate, field_name) and return if (field_hash[:populate] == true) && !value_configured?(field_name, attr_value, opts)

        opts = {values: field_hash[:remove_values], dropdown_field_type: field_hash[:dropdown_field_type], property: :remove}
        add_error(:populate, field_name) and return if (field_hash[:remove] == true) && value_configured?(field_name, attr_value, opts)
      end
    end
    # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity
    def action_based_br?(field_name)
      EXPLICIT_BR_ACTION_VALIDATION.include?(field_name) ||
        task_action_based_br?(field_name) ||
        field_name.in?(['move_entity_ws'])
    end

    def action_based_br_validation?(field_name)
      field_name.in?(['move_entity_ws']) && ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action]) ||
        (EXPLICIT_BR_ACTION_VALIDATION.include?(field_name) || task_action_based_br?(field_name)) &&
        @options[:br_action_explicit_verify]&.eql?(field_name)
    end

    def task_action_based_br?(field_name)
      TASK_BR_ACTIONS.include?(field_name) && Account.current.itsm_task_business_rule?
    end

    def alter_field_names(field_names)
      field_names
    end

    def field_value(field_name, entity_obj, db_fetch = false, options = {})
      return "" if action_based_br?(field_name)

      value = entity_obj.field_value(field_name, :id)

      value = cc_email_value(value, db_fetch) if field_name == "cc_email"

      value = description_value(value, db_fetch) if field_name.eql?('description_html')

      value = resolution_notes_value(value, db_fetch) if field_name.eql?('resolution_notes_data')

      return tags_value(value) if field_name.eql?('tags') && !db_fetch

      value = assets_value(field_name, db_fetch) if field_name.eql?('config_item_ids')

      value = dd_handler.dd_value(field_name, options[:dropdown_field_type], entity_obj) if options[:populate] || options[:remove]

      value
    end

    def description_value(value = nil, db_fetch = false)
      desc_html_value = db_fetch ? value : (desc_v1_value || desc_v2_value || value)
      (desc_html_value.present? && desc_html_value.match(Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG).present?) ? Helpdesk::HtmlSanitizer.clean(desc_html_value).strip : RailsFullSanitizer.sanitize(desc_html_value)&.strip
    end

    def cc_email_value(value = nil, db_fetch = false)
      return nil if value.nil?
      return value[:cc_emails]&.join(',') if db_fetch
      cc_email_param_value
    end

    def resolution_notes_value(value = nil, db_fetch = false)
      res_notes_html_value = db_fetch ? value : (res_notes_value || value)
      RailsFullSanitizer.sanitize(res_notes_html_value)&.strip
    end

    def field_valid_for_action?(field_name, action, current_action)
      # skip action in following conditions
      # if execute_on is move and action is move and field is not in move fields
      # execute_on is default and action is move and field is not in move fields

      # execute_on is default and action is edit and move form fields
      # execute_on is move and action is edit and move form fields
      return current_action == MOVE_FORM_ACTION if field_name == 'move_entity_ws'

      allowed_actions = action.dig('execute_on', field_name) || [DEFAULT_FORM_ACTION]
      allowed_actions.include?(current_action)
    end

    def skip_lookup_action(field_name)
      field = all_lookup_fields[field_name]
      (!User.current && module_type.eql?('Ticket') && field.present?)
    end

    def add_error(error_name, field_name)
      return add_error_api(error_name, field_name) if !!@options[:api_layer]
      send("add_#{error_name}_error", field_name)
    end

    def add_error_api(error_name, field_name)
      @current_entity.errors.add(:business_rules, message: { error_name.to_sym => load_field_props(field_name)&.field_display_name || field_name })
    end

    def add_mandatory_error(field_name)
      @current_entity.errors.add(:business_rules, message: I18n.t('js_translations.business_rules.error_messages.field_is_mandatory', label: field_label(field_name)))
    end

    def add_disabled_error(field_name)
      if action_based_br?(field_name)
        @current_entity.errors.add(:business_rules, message: I18n.t('js_translations.business_rules.error_messages.' + field_name + '_disabled', label: field_label(field_name)))
      else
        @current_entity.errors.add(:business_rules, message: I18n.t('js_translations.business_rules.error_messages.field_is_disabled', label: field_label(field_name)))
      end
    end

    def add_populate_error(field_name)
      @current_entity.errors.add(:business_rules, message: I18n.t('js_translations.business_rules.error_messages.field_is_invalid', label: field_label(field_name)))
    end

    def add_validation_error(err_msg)
      @current_entity.errors.add(:business_rules, message: err_msg.gsub(/'/, '&#39;'))
    end

    def field_label(field_name)
      field_props = load_field_props(field_name)
      field_props&.label || I18n.t("js_translations.business_rules.fields.#{field_name}")
    end

    # Invoked for mandate validation
    # Returns true when the attribute value is blank
    # Has special handling for attachment ids and description.
    def value_blank?(field_name, attr_value)
      return false if attachments? field_name || action_based_br?(field_name)
      return false if support_portal?(@params_full) && field_name.eql?('tags')
      return attr_value.blank?
    end

    def attachments?(field_name)
      field_name.eql?("attachment_ids") && (attachment_present?(@params) || attachment_present?(@params_full))
    end

    def tags_value(value)
      @params_full.dig('ticket', 'tag_names') || @params_full.dig('helpdesk', 'tags') || value
    end

    def value_changed?(field_name, curr_val, options = {})
      return (BusinessRules::Constants::SUPPORTED_ASSOCIATIONS[@association_type]&.include?(field_name) == true) if @is_association
      return true if attachments?(field_name)
      return false if action_based_br?(field_name)
      if @form_type == :edit_form
        field_props = load_field_props field_name
        saved_val = field_value(field_name, @current_entity, true, options)
        # For custom_decimal fields, saved value is big decimal and current value is float for ticket module.
        return false if (curr_val.blank? && saved_val.blank?) || ((field_props&.field_type == 'custom_decimal') ? (curr_val.to_f == saved_val.to_f) : (curr_val == saved_val))
        # handling custom checkbox
        saved_val, curr_val = compute_disabled_values(saved_val, curr_val, field_name) unless field_name.eql?('resolution_notes_data') || field_name.eql?("cc_email")
        return (saved_val - curr_val).present? || (curr_val - saved_val).present? if field_name.eql?('config_item_ids')
        return curr_val != saved_val
      else
        field_props = load_field_props field_name
        return false if blank_value?(field_props, field_name, curr_val)
        return curr_val != compute_default_value(field_props, field_name)
      end
    end

    def compute_default_value(field_props, field_name)
      return '' if field_name == 'cc_email'
      return '0' if field_props&.field_type.eql?('custom_checkbox')
      return '' if !field_props&.is_default_field?

      case field_name
        when 'group_id', 'responder_id', 'department_id', 'category', 'owner_id'
          return nil
        when 'email'
          return User.current.email
        else
          return field_props.choices_hash.first.nil? ? nil : field_props.choices_hash.first[0]
      end
    end

     def compute_disabled_values(saved_val, curr_val, field_name)
      field_props = load_field_props field_name
      if field_name.eql?('tags')
        saved_val = saved_val.collect(&:name).join(',') if saved_val.is_a?(ActiveRecord::Associations::CollectionProxy)
        if curr_val.is_a?(Array)
          curr_val = curr_val.join(',')
        elsif curr_val.is_a?(ActiveRecord::Associations::CollectionProxy)
          curr_val = curr_val.collect(&:name).join(',')
        end
      elsif field_name.eql?('config_item_ids')
        return saved_val, curr_val
      elsif field_props.field_type.eql?('custom_checkbox')
        saved_val = saved_val ? '1' : '0'
      elsif %w[custom_number custom_decimal].include?(field_props.field_type)
        saved_val = saved_val.to_s
      elsif field_props.field_type.eql?('custom_date')
        saved_val = saved_val.to_date
        curr_val = curr_val.to_date
      end
      return saved_val, curr_val
    end

    def blank_value?(field_props, field_name, curr_val)
      if field_name.eql?('tags')
        return true if support_portal?(@params_full)
        return tags_value(curr_val).blank?
      elsif field_name.eql?('config_item_ids')
        return assets_value(field_name).blank?
      elsif field_name.eql?('cc_email')
        return curr_val.blank?
      end
      curr_val.blank? || (field_props.is_default_field? ? (field_name.eql?("description_html") ? description_value.blank? : @params[field_name].blank?) : custom_field?(field_name))
    end

    def custom_field?(field_name)
      @params.dig('custom_field', field_name).blank?
    end

    def value_configured?(field_name, attr_value, options = {})
      dd_handler.configured_dd_value?(attr_value, options[:values], options[:dropdown_field_type], options[:property])
    end

    def dd_handler
      @dd_handler ||= "BusinessRules::#{module_type}DropdownHandler".constantize.new(@entity)
    end

    # To be overridden in the corresponding executor
    def module_type
      'Ticket' # default type
    end

    def set_requester_id
      name_email = parse_email @entity.email
      requester = Account.current.all_users.find_by_an_unique_id({ email: name_email[:email]})
      requester.id if requester
    end

    def remove_portal_conditions(condition_list)
      condition_list.reject! do |cond|
        cond['evaluate_on'].eql?('system') && UI_ONLY_COND_FIELDS[:system].include?(cond['name'])
      end
    end

    def support_portal?(args)
      args['controller'] == 'support/tickets' || args['controller'] == 'support/v2/tickets'
    end
  end
end
