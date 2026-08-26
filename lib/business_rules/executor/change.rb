# frozen_string_literal: true
module BusinessRules::Executor
  class Change < Base
    extend BusinessRules::Validator::Change # here the validator methods added as self which will be called before the execution
    include BusinessRules::Helper::AssetsHelper

    def pre_process
      @params[:owner_id] = @params[:agent_id] if @params[:agent_id]
      @params[:custom_field_attributes] = @params[:custom_fields] if @params[:custom_fields]
      @entity.send('build_change_body', @params['change_body_attributes'] ) if @params['change_body_attributes']
      skip_fields
      if @form_type == :edit_form
        pre_process_edit
      elsif  @form_type == :new_form
        pre_process_new
      end
    end

    private

    # :nocov:
    def pre_process_edit # We need to update the params manually in edit form
      @entity.id = RequestStore.store[:current_entity].id
      consolidated_params = @params.dup
      consolidated_params[:custom_field_attributes] = @current_entity.custom_field_values.merge(consolidated_params[:custom_field_attributes] || {})
      ignorable_cust_fields = @entity.workspace.all_change_fields_from_cache.map { |field| field.name if !field.is_default_field? && !field.global_field? }.compact if ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
      consolidated_params.extract!(:change_body_attributes, :agent_id) # Skipping Agent Id (agent_id => owner_id)
      consolidated_params[:custom_field_attributes].extract!(*ignorable_cust_fields) if ignorable_cust_fields.present?
      assign_custom_fields(consolidated_params)
      # Skipping Default Planning Fields Assignment here (API v2 only).
      consolidated_params.extract!(*Itil::ChangeConstants::ANALYSIS_LIST)
      @entity.assign_attributes(consolidated_params.except(:custom_field_attributes, :custom_fields))
      RequestStore.store[:entity_to_move] = @entity if ::Ticket::ApiTicketConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
      identify_lifecycle_collision_fields
    end
    # :nocov:

    def pre_process_new # in create the data will be already populated to the object and passsed to the executor
      assign_custom_fields(@params)
      @entity.requester_id ||= set_requester_id
    end

    def identify_lifecycle_collision_fields
      return unless @entity.state_flow_id
      ActsAsTenant.with_tenant Account.current do # here we are calculating both and skipping it during business rule execution in base class
        @skip_fields.merge(populate_lifecycle_lock_fields + populate_lifecycle_mandatory_fields - [nil])
      end
    end

    def populate_lifecycle_lock_fields # here we are calculating the lock fields for each state for the associated lifecycle
      return [] unless freeze_enabled?
      fields_from_cache.map { |f|  f.name if @curr_state_freeze_fields.include?(f.id) } + planning_fields_from_cache.map { |f| f.name if @curr_state_freeze_fields.include?(f.lock_field_id) }
    end

    def freeze_enabled?
      @freeze_enabled = curr_state_freeze_fields.present?
    end

    def curr_state_freeze_fields
      @curr_state_freeze_fields = (@entity.life_cycle.state_properties&.[]('field_lock_config')&.[](calc_change_status[0].to_s) || [])
    end

    def populate_lifecycle_mandatory_fields # here we are calculating mandatory fields for the particular lifecycle state. And it will execute only during the state change of lifecycle
      return [] unless calc_change_status[1] && (state_flow_id = @entity.state_flow_id)
      current_state_flow = Account.current.stateflows.find_by(id: state_flow_id)
      criteria_list = current_state_flow.state_transitions.detect { |st| st.to_state == @entity.status }&.entry_criteria
      return [] if criteria_list.blank?
      criteria_list.find { |f| f.key?('fields') }['fields']&.values.map { |f| f['name'] } + criteria_list.select { |f| f.key?('name') }&.map { |f| f['name'] if planning_field?(f['name']) }
    end

    def calc_change_status
      @change_status ||= if @current_entity.changes.key?('status') # api
                           [@current_entity.changes['status'][0], true]
                         else
                           status_id = @current_entity.status
                           @params[:status] ? ((status_id != @params[:status].to_i) ? [status_id, true] : [@params[:status].to_i, false]) : [status_id, false]
                         end
    end

    def assign_custom_fields(params)
      @entity.custom_field_attributes = params[:custom_field_attributes] if params[:custom_field_attributes]
    end

    def load_field_props(field_name)
      planning_field?(field_name) ? planning_fields_from_cache.detect { |f| f.field_name.eql?(field_name) } : fields_from_cache.detect { |f| f.field_name.eql?(field_name) }
    end

    def field_value(field_name, entity_obj, db_fetch = false, options = {})
      if planning_field?(field_name)
        value = entity_obj.field_value(field_name)
        planning_fields_value(field_name, value, db_fetch)
      else
        super
      end
    end

    def desc_v1_value
      @params.dig('change_body_attributes', 'description_html') || @params.dig('change_body_attributes', 'description')
    end

    def desc_v2_value
      @params_full.dig('description')
    end

    def planning_fields_value(type, value = nil, db_fetch = false)
      if db_fetch
        description = value&.description_html
      else
        description = @params.dig("#{type}_attributes", 'description_html') || @params.dig(type.to_sym, 'description_html') || value&.description_html
      end
      RailsFullSanitizer.sanitize(description)&.strip
    end

    def fields_from_cache
      @field_from_cache ||= Account.current.change_fields_from_cache
    end

    def planning_fields_from_cache
      @planning_fields ||= Account.current.change_planning_fields_from_cache
    end

    def blank_value?(field_props, field_name, curr_val)
      planning_field?(field_name) ? planning_fields_value(field_name).blank? : super
    end

    def custom_field?(field_name)
      @params.dig('custom_field_attributes', field_name).blank?
    end

    def planning_field?(field_name)
      Itil::ChangeConstants::ANALYSIS_LIST.include?(field_name.to_sym) || field_name.starts_with?('cfp_')
    end

    def module_type
      'Change'
    end

    def skip_fields
      @skip_fields = Set.new
      @options[:skip_field_type].each do |type|
        case type
        when :planning_fields
          @skip_fields.merge(planning_fields_from_cache.map(&:name))
        end
      end
    end

    def attachment_keys_to_grep
      /change_file|attachments/
    end

    def attachment_present?(param_hash)
      (param_hash.keys.grep /#{attachment_keys_to_grep}/).present? && (param_hash.dig("change_file").present? || param_hash.dig("attachments").present?)
    end
  end
end
