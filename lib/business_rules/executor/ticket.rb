# frozen_string_literal: true
module BusinessRules::Executor
class Ticket < Base
  extend BusinessRules::Validator::Ticket
  include BusinessRules::Helper::AssetsHelper
  include FormatDates
  # Field map is required for special cases where attribute contains different value for new/edit scenario.
  # Example: The requester field is refereed as <b><i>email-text</i></b> in new ticket;
  # and Requester is referred as an <b><i>id</i></b> in edit scenario.
  FIELD_MAP = {
    'email' => 'requester_id'
  }

  # :nocov:
  def pre_process
    if @form_type == :edit_form
      @entity.id = RequestStore.store[:current_entity].id
      @params = (@params.nil? && @params_full.key?(:helpdesk)) ? @params_full.slice(:helpdesk) : @params
      consolidated_params = @params.dup
      consolidated_params[:custom_field] = @current_entity.retrieve_ff_values.merge(consolidated_params[:custom_field] || {})
      ignorable_cust_fields = @entity.workspace.memoized_all_ticket_fields_by_name.map { |k, v| k if !v.global_field? && !v.is_default_field? }.compact if ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
      consolidated_params.extract!("ticket_body_attributes", 'helpdesk', 'tag_names')
      consolidated_params[:custom_field].extract!(*ignorable_cust_fields) if ignorable_cust_fields.present?
      @entity.assign_attributes(consolidated_params)
      @entity.assign_ff_values(@entity.custom_field, @entity) if @entity.custom_field.present?
      RequestStore.store[:entity_to_move] = @entity if ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
    elsif @form_type == :new_form
      @entity.build_flexifield
      @entity.build_non_filterable_data
      @entity.ff_def = FlexifieldDef.find_by(name: "Ticket_#{Account.current.id}").id
      @entity.assign_ff_values(@entity.custom_field, @entity) if @entity.custom_field.present?
      @entity.ticket_type = 'Incident'
      @entity.requester_id ||= set_requester_id
    end
    build_planning_attributes if Account.current.workload_management_enabled?
    @entity.tags = RequestStore.store[:current_entity].tags
    pre_process_section_fields
    populate_fields_properties_to_skip if @options[:is_mobile]
  end
  # :nocov:

  private

  # TODO - Not needed as of now. Preserving this for future (MS2/MS3)
  # def populate_nested_fields field, field_states
  #   parent_field_hash = field_states[field.field_name]
  #   parent_field_hash[:nested_details][:allow_level_2] = []
  #   parent_field_hash[:nested_details][:allow_level_3] = []
  #   field.picklist_values.each do |pl|
  #     parent_field_hash[:nested_details][:allow_level_2] << pl.value if pl.sub_picklist_values.present?
  #     pl.sub_picklist_values.each do |sub_pl|
  #       parent_field_hash[:nested_details][:allow_level_3] << pl.value+"_"+sub_pl.value if sub_pl.sub_picklist_values.present?
  #     end
  #   end
  #   field.nested_ticket_fields.each do |f|
  #     field_states[f.name] = {}
  #     field_hash = field_states[f.field_name]
  #     field_hash[:visible] = false
  #     field_hash[:editable] = true
  #     field_hash[:mandatory] = false
  #     key = f.level == 2 ? :level_2_name : (:level_3_name)
  #     parent_field_hash[:nested_details][key] = f.name
  #   end
  # end

  def set_requester_id
    name_email = parse_email @entity.email
    requester = Account.current.all_users.find_by_an_unique_id({ email: name_email[:email]})
    requester.id if requester
  end

  def requester_portal?
    @user_type == :requester
  end

  def build_planning_attributes
    permitted_params = PlanningConcern::WLM_FIELDS | %w(planned_start_date_date planned_start_date_time planned_end_date_date planned_end_date_time)
    return if permitted_params.blank?
    params = {}
    permitted_params.each do |key|
      params[key] = @params[key] if @params[key].present?
    end
    return if params.empty?
    params['planned_start_date'] = parse_date(params['planned_start_date_date'], params['planned_start_date_time']) if params['planned_start_date_date'].present? && params['planned_start_date'].blank?
    params['planned_end_date'] = parse_date(params['planned_end_date_date'], params['planned_end_date_time']) if params['planned_end_date_date'].present? && params['planned_end_date'].blank?
    (@form_type == :new_form) ? @entity.build_schema_less_ticket(params) : @entity.assign_attributes(params)
  end

  def pre_process_section_fields
    @required_field_state.each do |key, value|
      if value[:section]
        attr_value = field_value(key, @entity)
        value[:section_details][attr_value].each do |field_name|
          @required_field_state[field_name][:visible] = true
        end
        # TODO - May be needed for nested fields. To be validated in MS2/MS3
        # elsif v[:nested]
        #   @required_state[v[:nested_details][:level_2_name]][:visible] if attr_value.in?(v[:nested_details][:allow_level_2])
        #   level_2_attr_value = @item.safe_send(v[:nested_details][:level_2_name])
        #   @required_state[v[:nested_details][:level_3_name]][:visible] if level_2_attr_value && (level_2_attr_value+"_"+attr_value).in?(v[:nested_details][:allow_level_3])
      end
    end
  end

  def alter_field_names(field_names)
    if field_names.include?('search_requester')
      field_names.delete('search_requester')
      field_names << 'email'
    end
    if field_names.include?('search_cc')
      field_names.delete('search_cc')
      field_names << 'cc_email'
    end
    field_names
  end

  def load_field_props(field_name)
    Account.current.ticket_fields_from_cache.detect { |f| f.field_name.eql?(field_name) }
  end

  def desc_v1_value
    @params.dig("ticket_body_attributes", "description_html") || @params.dig("ticket_body_attributes", "description")
  end

  def desc_v2_value
    @params_full.dig("description")
  end

  def res_notes_value
    @params.dig("resolution_notes_attributes", "notes_html")
  end

  def cc_email_param_value
    return @params_full['cc_emails'] if @form_type != :edit_form
    # During update of ticket, cc_email will come as an array. During Add cc edit, it comes as string, so this code.
    @entity.cc_email[:cc_emails].is_a?(Array) ? @entity.cc_email[:cc_emails].join(',') : @entity.cc_email[:cc_emails]
  end

  def populate_fields_properties_to_skip
    @skip_fields = []
    @skip_properties = []

    @skip_fields.concat(MOBILE_FIELDS_PROPERTIES_TO_SKIP[:ticket_fields])
    @skip_properties.concat(MOBILE_FIELDS_PROPERTIES_TO_SKIP[:ticket_properties])

    return unless @form_type.eql?(:edit_form)
    @skip_fields.concat(MOBILE_FIELDS_PROPERTIES_TO_SKIP[:ticket_fields_edit])
  end

  def attachment_keys_to_grep
    /ticket_file|attachments/
  end

  def attachment_present?(param_hash)
    (param_hash.keys.grep /#{attachment_keys_to_grep}/).present? && (param_hash.dig("ticket_file").present? || param_hash.dig("attachments").present?)
  end
end
end
