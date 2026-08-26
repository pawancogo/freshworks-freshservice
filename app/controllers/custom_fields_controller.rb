class CustomFieldsController < Admin::AdminController

  include Sandbox::SandboxMapperUtil
  include Import::CustomField
  include CustomFieldValue
  include Itil::RouteHelper
  include CustomFieldsHelper
  include Helpdesk::ReorderUtility

  before_action :check_ticket_field_count, only: :update
  before_action :set_category_choices, only: :update_category_values
  before_action :get_ticket_field_count_by_type, only: [ :index ]

  layout false

  MAX_ALLOWED_COUNT = {
    :string => 80,
    :text => 10,
    :number => 20,
    :date => 10,
    :boolean => 10,
    :decimal => 10
  }

  TICKET_MODULE = 'Ticket'.freeze

  LOCAL_EDITABLE_DEFAULT_TYPES = %w(default_ticket_type default_workspace)

  def update #To Do - Sending proper status messages to UI.
    @invalid_fields = []
    @schedule_field_reset_field_id_name = {}
    @schedule_nested_child_reset_field_id_name = {}
    sec_handler_obj, sections_data = section_limit_validation if sec_validation_needed?
    store_deleted_field_ids(JSON.parse params[:jsonData]) if valid_reverse_sync?
    #processing ticket_field CRUD operations
    @field_data.each_with_index do |f_d, indx|
      f_d.symbolize_keys!
      # Check the position of the custom_field for PCR
      if !module_name.eql?(TICKET_MODULE) && position_update?(f_d, indx) # Update missing position for a field
        f_d[:position] = indx + 1
        f_d[:action] ||= 'edit'
      end
      process_meta_info(f_d)
      process_field_details f_d
    end

    schedule_field_reset_job unless @schedule_field_reset_field_id_name.blank? && @schedule_nested_child_reset_field_id_name.blank?
    # adding sections data...
    sec_handler_obj.process_sections(sections_data, Workspace.current) if sections_data.present?

    err_str = ""
    @invalid_fields.each do |tf|
      tf.errors.each do |error|
        attr = error.attribute
        msg = error.message
        error_message = attr.eql?(:label) ? msg : " #{tf.label} : #{msg} "
        err_str << error_message unless err_str.include?(error_message)
      end
    end

    enqueue_reverse_sync

    flash_message(err_str.to_s.html_safe)

    # save workspace order
    reorder(false) if params[:reorderlist].present?

    redirect_to after_update_url
  end

  def update_category_values
    category_field = current_account.ticket_fields.category_field
    @choices = enabled_nested_choices(category_field, @choices)
    update_category_picklists_and_clear_cache(category_field)
    if category_field.errors.full_messages.present?
      respond_to do |format|
          format.js { render json: { success: false, error: category_field.errors.full_messages.join(',') }, status: :bad_request }
      end
    else
      category_field.safe_send(:collect_nested_enabled_choices)
      category_field.populate_configuration
      json_resp = {choices: category_field.nested_choices_hash}
      json_resp.merge!({third_lvl: category_field.nested_ticket_fields.find_by(level: 3)}) if params[:level_change].eql?("true") && params[:form_type].to_sym.eql?(:ticket)
      respond_to do |format|
        format.js  { render json: json_resp.to_json }
      end
    end
  end

  def enqueue_reverse_sync
    return unless valid_reverse_sync?
    query_hsh = {
      account_id: Account.current.id,
      module_name: 'Itil::SharedPicklistValue'
    }
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
      module_name: 'Itil::SharedPicklistValue',
      table_name: 'Itil::SharedPicklistValue',
      user_id: User.current.id
    }) if execute_on_sandbox_mapper(:find, query_hsh).blank?
  end

  def valid_reverse_sync?
    Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
  end

  def ws_scoper
    User.current.user_workspaces_exclude_global(:view_admin, { order_by: 'position' })
	end
  alias_method :reorder_scoper, :ws_scoper

  def workspace_reorder
    reorder
  end

  private

    def process_meta_info(field_options)
      # will be implemented while supporting placeholder for all modules
    end

    def store_deleted_field_ids(fields)
      @deleted_field_ids = fields.select { |field| field['action'].eql?('delete') }
      @deleted_field_ids = @deleted_field_ids.map { |field| field['id'] }
    end

    def section_limit_validation
      sections_data = ActiveSupport::JSON.decode params[:jsonSectionData]
      sec_handler_obj = SectionHandler.new(module_name, @invalid_fields)
      sec_fields, @fields_id_with_sections = sec_handler_obj.fetch_fields_with_sections(sections_data, Workspace.current)
      @inv_sec_fields = sec_fields.reject { |id, s_arr| @fields_id_with_sections.include?(id) }.values.flatten!
      [sec_handler_obj, sections_data]
    end

    def sec_validation_needed?
      module_name.eql?(:Ticket.to_s) && (params[:jsonSectionData] && params[:jsonSectionData].length >= 2) && current_account.features_included?(:dynamic_sections)
    end

    def process_field_details f_det
      sanitize_content_field(f_det)
      action = f_det.delete(:action)
      f_det.delete(:state) if f_det[:field_type]&.starts_with?('default_')
      @choices = f_det[:choices] if f_det[:field_type].eql?("default_category".freeze)
      if f_det[:field_type].eql?("default_category".freeze) && action == 'create'
          begin
            ActiveRecord::Base.transaction do
              enabling_default_categories f_det
              update_category_picklists_and_clear_cache
              current_account.features.default_category.create
            end
          rescue => e
            NewRelic::Agent.notice_error(e, { description: "Error on default category creation - AccountID::#{Account.current.id}" })
          end
      elsif action.present?
         positional_update = f_det.delete(:update_position)
         update_field_position(f_det) and return if positional_update
         if f_det[:state] == Helpdesk::TicketField::FIELD_STATES[:archived]
          f_det.slice!(:id, :position, :state, :field_options)
         else
          if f_det[:field_type] == "custom_dropdown" && @fields_id_with_sections
            f_det[:field_options][:section_present.to_s] = @fields_id_with_sections.include?(f_det[:id]) ? true : false
          elsif Account.current.custom_lookup_supported_for?(module_name.downcase) && LOOKUP_TYPES.include?(f_det[:field_type]) && f_det[:field_options]['data_source'].starts_with?('bo_')
            f_det[:field_options]['bo_id'] = f_det[:field_options]['data_source'].split('_').last.to_i
          end
           f_det[:field_options].delete(:section.to_s) if @inv_sec_fields && @inv_sec_fields.include?(SectionHandler.normalize_section_label_for_lookup(f_det[:label]))
           update_category_picklists_and_clear_cache if f_det[:field_type].eql?("default_category".freeze) && action.eql?('edit'.freeze)
         end
         send("#{action}_field", f_det)
      end
    end

    def update_field_position(field_details)
      custom_field = optimized_scoper.find(field_details.delete(:id))
      custom_field.build_field_mapping(field_details)
      @invalid_fields.push(custom_field) unless update_custom_field(custom_field, field_details)
      true
    end

    def edit_field(field_details)
      custom_field = field_info(field_details.except!(:type, :dom_type))
      return false unless valid_custom_field_action?(custom_field, field_details)
      nested_fields = field_details.delete(:levels)
      if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(custom_field.field_type)
        field_details[:nested_fields_attributes] = process_nested_child_fields(nested_fields, custom_field, field_details[:field_type]) if nested_fields
      end
      field_details = serialize_fields(field_details) if custom_field_serialize?

      # To check if the payload from UI comes as hash as from model choices payload from UI comes as array
      # Payload from UI should be  :choices=>[{"value"=>"Changed Low", "id"=>1, "customer_display_name"=>"Low", "position"=>1, "_destroy"=>0},{..},..]
      # Payload from UI for model :choices=>[["Low",1],["Medium",2],..]
      if check_customized_ticket_hash(custom_field, field_details)
        field_type = field_details[:field_type].split('_').last.upcase
        meta_data = field_details[:field_options]['meta'] || {}
        field_details[:field_options] = populate_field_choices(field_details[:choices], field_type)
        field_details[:field_options]['meta'] = meta_data
      end
      if custom_field.field_type != 'default_workspace'
        field_details[:picklist_values_attributes] =  enabled_choices_list(custom_field, field_details[:picklist_values_attributes]) if (custom_field.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i) && (field_details[:field_type].eql?("custom_multi_select_dropdown") || field_details[:field_type].eql?("custom_dropdown"))

        # MI:ESM
        if account.features_included?(:major_incident)
          incident_choice_enabled, major_incident_choice_enabled = nil
          field_details[:picklist_values_attributes].each do |choice_hash|
            incident_choice_enabled = choice_hash["choice_enabled"] if choice_hash["value"] == TicketConstants::INCIDENT
            major_incident_choice_enabled = choice_hash["choice_enabled"] if choice_hash["value"] == TicketConstants::MAJOR_INCIDENT
            break if incident_choice_enabled && major_incident_choice_enabled
          end
          if major_incident_choice_enabled && !incident_choice_enabled
            @invalid_fields.push(custom_field)
            custom_field.errors.add(:base, I18n.t(:'flash.custom_fields.failure.major_incident_validation'))
            return
          end
          if field_details[:field_type] == 'default_ticket_type'
            mi_choice = field_details[:choices].detect { |choice| choice['value'] == 'Major Incident' }
            field_options = { 'meta' => { 'visible_in_approvals_page' => false }, 'section_present' => true }
            field_details[:field_options] = field_options if mi_choice['choice_enabled'] == true
          end
        end

        field_details[:choices] = enabled_choices_list(custom_field, field_details[:choices]) if %w(default_status default_ticket_type).include?(field_details[:field_type])
        field_details[:choices] = enabled_nested_choices(custom_field, field_details[:choices]) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(custom_field.field_type)
        custom_field.build_field_mapping(field_details)
      end
      # can be removed once all old accounts are migrated and new field limit flag is enabled
      if custom_field.non_filterable_field? && custom_field.prefered_ff_col.nil?
        prefix = custom_field.field_type.eql?('custom_text') ? Import::CustomField::NON_FF_VIR_COL_PREFIX[:text] : Import::CustomField::NON_FF_VIR_COL_PREFIX[:paragraph]
        field_details[:prefered_ff_col] = "#{prefix}#{custom_field.column_name.split(/ffs_|ff_text/).last}"
      end
      whitelist_picklist_attributes(field_details)
      return true if update_custom_field(custom_field, field_details)

      @invalid_fields.push(custom_field)
      false
    end

    def process_nested_child_fields(nested_fields, custom_field, field_type)
      nested_fields.delete_if do |nested_field|
        process_single_nested_field(nested_field, custom_field, field_type)
      end
    end

    def process_single_nested_field(nested_field, custom_field, field_type)
      nested_field.symbolize_keys!
      action = nested_field.delete(:action)
      if action.eql? "create".freeze
        # handling nested field creation separately for default_category field.
        if field_type.eql?("default_category")
          return unless create_category_field(custom_field, nested_field)
        else
          return unless create_nested_field(custom_field, nested_field)
        end
        true
      elsif action.eql?('delete'.freeze) && nested_field[:level] == 3 && !custom_field.field_type.eql?('default_category')
        handle_nested_field_deletion(nested_field, custom_field)
        true
      else
        handle_default_field_processing(nested_field, custom_field)
        false
      end
    end

    def handle_nested_field_deletion(nested_field, custom_field)
      f_to_del = custom_field.nested_fields.find_by(id: nested_field[:id])
      return unless f_to_del
      f_to_del.update(deleted: true)
      @schedule_nested_child_reset_field_id_name[f_to_del.id] = f_to_del.name
    end

    def handle_default_field_processing(nested_field, custom_field)
      nested_field.delete(:label) if custom_field.field_type.eql?("default_category")
      nested_field.delete(:type)
      nested_field.delete(:position)
    end

    def check_customized_ticket_hash(custom_field, field_details)
      (module_name.eql?('Ticket')) && (custom_field.customizable_dropdown_field?) && field_details[:choices].try(:first).is_a?(Hash) && field_details[:choices].detect { |f| f["id"] == 1 }["customer_display_name"].present?
    end

    # Returns only customized field choices ie.,{"agent_choices"=>[{:option_id=>2, :value=>"Changed Medium"}, {:option_id=>3, :value=>"Higher"}], "requester_choices"=>[{:option_id=>1, :value=>"Changed value of Low"}]}
    def populate_field_choices(field_choices, field_type)
      field_options = {}
      agent_choices = construct_field_choices(field_choices.map { |field| {id: field['id'], value: field['value']} }, field_type)
      requester_choices = construct_field_choices(field_choices.map { |field| {id: field['id'], value: field['customer_display_name']} }, field_type)
      field_options[:agent_choices] = agent_choices if agent_choices.present?
      field_options[:requester_choices] = requester_choices if requester_choices.present?
      field_options
    end

    def construct_field_choices(field_choices, field_type)
      item = TicketConstants.const_get("#{field_type}_NAMES_BY_KEY")
      field_choices.each_with_object([]) do |field, ticket_field_choices|
        if I18n.t(item[field[:id]]).camelize != field[:value]
          ticket_field_choices.push({
            option_id: field[:id],
            value: RailsSanitizer.full_sanitizer.sanitize(field[:value]),
          })
        end
      end
    end

    def delete_field(field_details)
      f_to_del = field_to_delete(field_details)
      return false unless valid_custom_field_action?(f_to_del)
      if f_to_del
        f_to_del.update_attribute(:deleted, true)
        @schedule_field_reset_field_id_name[f_to_del.id] = f_to_del.name
      end
    end

    def schedule_field_reset_job
      SidekiqWorker.enqueue(UpdateAnalysisFieldValue, { custom_field_ids: @schedule_field_reset_field_id_name.keys, account_id: current_account.id, workspace_id: Workspace.current.display_id }) and return if @field_type == :planning_field

      if module_name.eql?"Ticket".freeze
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: @schedule_field_reset_field_id_name.keys, nested_child_ids: @schedule_nested_child_reset_field_id_name.keys, workspace_id: Workspace.current.try(:display_id)})
      else
        enqueue_itil_field_values_nullification_worker
      end
    end

    def enqueue_itil_field_values_nullification_worker
      mod_type = module_name.downcase.to_sym
      itil_field_values_nullification_worker(mod_type)
    end

    def itil_field_values_nullification_worker(mod_type)
      SidekiqWorker.enqueue(UpdateItilFieldValueSidekiq, {
          custom_field_ids: @schedule_field_reset_field_id_name.keys,
          nested_child_ids: @schedule_nested_child_reset_field_id_name.keys,
          mod: mod_type,
          workspace_id: Workspace.current.try(:display_id)
      })
    end

    def flash_message(err_str)
      unless err_str.empty?
        flash[:error] = err_str
      else
        flash[:notice] = t(:'flash.custom_fields.update.success')
      end
    end

    def check_ticket_field_count
      field_data_group = custom_field_data.group_by { |c_f_d| c_f_d["type"]}
      field_data_count_by_type = {
                                :string =>  calculate_string_fields_count(field_data_group),
                                :text => field_data_group["paragraph"].length,
                                :number => field_data_group["number"].length,
                                :boolean => field_data_group["checkbox"].length,
                                :decimal => field_data_group["decimal"].length
                                }
      error_str = ""
      field_data_count_by_type.keys.each do |key|
        if field_data_count_by_type[key] > MAX_ALLOWED_COUNT[key]
          error_str << I18n.t("flash.custom_fields.failure.#{key}")
        end
      end
      unless error_str.blank?
        flash[:error] = error_str 
        redirect_back(fallback_location: root_path) and return
      end
    end

    def custom_field_data
      @field_data = ActiveSupport::JSON.decode params[:jsonData]
    end

    def enabling_default_categories field_details
      field_details.delete(:id)
      field_details.symbolize_keys!
      nested_fields = field_details.delete(:levels)

      unless module_name.to_sym.eql?(:Ticket)
        field_details.merge({:label_in_portal => field_details[:label], :visible_in_portal => false, :editable_in_portal => false,
                    :required_in_portal => false})
        nested_fields.map { |nf| nf[:label_in_portal.to_s] = nf[:label.to_s] }
      end
      generate_category_field(field_details, nested_fields)#ticket_category

      field_details.except!(:label_in_portal, :visible_in_portal, :editable_in_portal, :required_in_portal, :parent_id, :display_to_requesters)
      nested_fields.map { |nf| nf.delete(:label_in_portal) }
      [:problem,:change,:release].each do |mod|#itil_modules_category
        generate_category_field(field_details, nested_fields, mod)
        current_account.send("clear_#{mod}_fields_from_cache")
      end
    end

    def generate_category_field(field_details, nested_fields, mod = :ticket, account=current_account)
      attribute_details = (!mod.eql?(:ticket)) ? field_details.except(:visible_in_approvals_page) : field_details
      custom_field = build_category_level1_field(account, attribute_details, mod)
      custom_field.default = true if mod.eql?(:ticket)
      custom_field.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      @invalid_fields.push(custom_field) and return unless custom_field.save!
      Workspace::WsFormFieldHelper.create_workspace_field_mapping(custom_field)

      (nested_fields || []).each do |nested_field|
        nested_field.symbolize_keys!
        nested_field.delete(:action)
        is_saved = generate_category_nested_field(custom_field, nested_field, account, mod)
        custom_field.destroy and return unless is_saved
      end
    end

    def generate_category_nested_field(custom_field, nested_field, account=current_account, mod = :ticket)
      incorrect_data = (nested_field[:label].blank? || nested_field[:type].blank? || nested_field[:level].blank?)
      @invalid_fields.push(custom_field) and custom_field.errors.add_to_base("Incorrect values for level 2 and level 3 for dependant field") and return false if incorrect_data

      nested_field.delete(:id)
      nested_field.delete(:position)
      nested_custom_field = build_category_sub_level_field(custom_field, nested_field, mod)
      nested_custom_field.account = account
      nested_custom_field.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      is_saved = nested_custom_field.save!
      @invalid_fields.push(nested_custom_field) unless is_saved
      is_saved
    end

    def build_category_level1_field(account, field_params, mod)
      if mod.eql?(:ticket)
        account.ticket_fields.build(field_params.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
      else
        account.send("#{mod.to_s}_fields")
               .build(field_params.slice(*Itil::CustomField::ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS))
      end
    end

    def build_category_sub_level_field(custom_field, nested_field_params, mod)
      if mod.eql?(:ticket)
        permitted_keys = nested_field_params.slice(*Import::CustomField::TICKET_NESTED_FIELD_ACCESSIBLE_KEYS)
        custom_field.nested_ticket_fields.build(permitted_keys)
      else
        permitted_keys = nested_field_params.slice(*Itil::CustomField::ITIL_NESTED_FIELD_ACCESSIBLE_KEYS)
        custom_field.nested_fields.build(permitted_keys)
      end
    end

    def get_ticket_field_count_by_type
      @field_types_count = module_fields_count( Workspace.current.safe_send("all_#{module_name.downcase}_fields_from_cache").select { |f| !f.is_default_field? && f.workspace_id == Workspace.current.display_id }, "Itil::#{module_name}" )
    end

    def set_category_choices
      @choices = ActiveSupport::JSON.decode(params[:choices])
    end

    def calculate_string_fields_count field_data_group
      field_data_group["dropdown"].length + field_data_group["text"].length + 
        (field_data_group["dropdown"] || []).map{|x| x["levels"]}.flatten.compact.length
    end

    def after_update_url
      resource_locator('form_fields', :index, module_name: module_name.downcase)
    end

    def create_category_field(mod_field, field_details)
      nested_field_association = mod_field.instance_of?(Helpdesk::TicketField) ? :nested_ticket_fields : :nested_fields
      mod_field.send(nested_field_association).build(field_details.slice(:label, :label_in_portal, :description, :level, :name))
      mod_field.save
    end

    def handle_field_modification
      @field_data.each_with_index do |f_d, i|
        f_d.symbolize_keys!
        #Fields with edit action are updated to db.
        unless f_d[:position] && (f_d[:position] == (i+1)) #Update missing position for a field
          f_d[:position] = i+1
          f_d[:action] ||= 'edit'
        end
        process_meta_info(f_d)
        process_field_details f_d
      end
    end

    def field_info(field_details)
      if field_details[:field_type].eql?('default_workspace')
        field = Account.current.ticket_fields.find_by(field_type: 'default_workspace')
      else
        field = scoper.find(field_details.delete(:id))
      end
      customisable_field = Account.current.ticket_field_custom_label? && field.custom_label?
      field_details.delete(:label) if field.is_default_field? && !customisable_field
      field
    end

    def field_to_delete(field_details)
      scoper.find field_details[:id]
    end

    def custom_field_serialize?
      false
    end

    def update_category_picklists_and_clear_cache(category_field = nil)
      return unless @choices.present?
      category_field ||= current_account.send("#{module_name.downcase}_fields").category_field
      return handle_limit_exceed(category_field) if nested_field_choice_limit_exceeded?
      picklists = current_account.category_picklist_values.includes(sub_picklist_values: :item_picklist_values)
      run_through_picklists(@choices, picklists, current_account, true)
      handle_level_change(category_field) if params[:level_change].eql?('true')# on change of levels, third level ll be destroyed & created correspondingly
      current_account.safe_send(:clear_shared_picklist_value_from_cache)
    end

    def serialize_fields(field_details)
      # Method to override parent callback
    end

    # Used only for ticket and change form fields module
    def process_public_attachment_option
      return unless params['public_attachment_json_data']
      fld_obj = module_name.eql?('Ticket'.freeze) ? Helpdesk::TicketField : Itil::ChangeField
      params['public_attachment_json_data'].eql?('true') ? fld_obj.enable_approval_page_attachments : fld_obj.disable_approval_page_attachments
    end

    def enabled_choices_list(custom_field, choice_array)
      enabled_choices = []
      added_choices = []
      key = custom_field.status_field? ? 'name' : 'value'
      choice_array.each do |choice|
        added_choices << choice[key] if choice.delete('new_added_choice').eql?(true) && Workspace.current.global_workspace?
        enabled_choices << choice[key] if choice.delete('choice_enabled').eql?(true)
        choice.delete('choice_enabled')
        choice.delete('new_added_choice')
      end
      custom_field.enabled_choices = enabled_choices
      custom_field.added_choices = added_choices
      return choice_array
    end
    def enabled_nested_choices(custom_field, nested_choice_array)
      added_choices = {}
      enabled_choices = {}
      nested_choice_array.each do |choice|
        added_choices.merge!(choice['label'] => {added: true}) if !choice.key?('id') && Workspace.current.global_workspace?
        enabled_choices.merge!(choice['label'] => {enabled: true}) if choice.delete('choice_enabled').eql?(true)
        add_enabled_choices_levels(added_choices, enabled_choices, choice['label'], choice['nested_options']) if choice['nested_options'].present?
      end
      custom_field.enabled_choices = enabled_choices
      custom_field.added_choices = added_choices
      nested_choice_array
    end

    def add_enabled_choices_levels(added_choices, enabled_choices, label, nested_choice_array)
      added_choices[label] ||= {added: false}
      enabled_choices[label] ||= {enabled: false}
      nested_choice_array.each do |choice|
        added_choices[label].merge!(choice['label'] => {added: true}) if !choice.key?('id') && Workspace.current.global_workspace?
        enabled_choices[label].merge!(choice['label'] => {enabled: true}) if choice.delete('choice_enabled').eql?(true)
        add_enabled_choices_levels(added_choices[label], enabled_choices[label], choice['label'], choice['nested_options']) if choice['nested_options'].present?
      end
    end
  def position_update?(field_details, indx)
    field_details[:field_type].eql?('default_workspace') ? false : field_details[:position] && (field_details[:position] != (indx + 1))
  end

  def valid_custom_field_action?(field, field_details = nil)
    return true unless LOCAL_EDITABLE_DEFAULT_TYPES.exclude?(field.field_type)
    return true if Workspace.single_workspace_mode || (field.workspace_id == Workspace.current.display_id)
    field_details.slice!(*[:id, :position, :type, :field_options]) and return true if field_details.present? && field.global_field?
    return false
  end

  def handle_limit_exceed(category_field)
    @invalid_fields.push(category_field) if @invalid_fields
    category_field.errors.add(:base, I18n.t('ticket_fields.formfield_props.nested_field_choice_limit_exceeded'))
  end

  def handle_level_change(category_field)
    [:ticket, :problem, :change, :release].each do |mod|
      if mod.eql?(module_name.downcase.to_sym)
        field = category_field
      else
        field = current_account.send("#{mod}_fields").category_field
      end
      nest_field = (mod == :ticket) ? :nested_ticket_fields : :nested_fields
      if field.level_three_present
        field.send(nest_field).last.destroy
      else
        third_lvl = {name: "item_category", label: "Item", level: 3}
        field.send(nest_field).build(third_lvl)
        field.save!
      end
      current_account.send("clear_#{mod}_fields_from_cache") unless mod.eql?(:ticket)
    end
  end

  def sanitize_content_field(field_data)
    return unless field_data.present? && field_data[:type].eql?('content') && field_data.dig(:field_options, 'content_details').present?
    field_data[:field_options]['content_details'] = CGI.escape_html(Helpdesk::HtmlSanitizer.clean(CGI.unescape_html(field_data[:field_options]['content_details']))).strip
  end
end
