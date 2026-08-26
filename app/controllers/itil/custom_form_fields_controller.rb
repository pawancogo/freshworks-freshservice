class Itil::CustomFormFieldsController < CustomFieldsController
  
  include Cache::Memcache::Itil::CustomField

  before_action { |c| c.requires_feature :itil_modules }

  skip_before_action :check_ticket_field_count
  before_action :custom_field_data, only: [ :update ]

  def index
    static_field = Account.current.safe_send("#{module_name.downcase}_fields").where(field_type: 'default_workspace')
    @ws_field_json = field_to_json(static_field)
    respond_to do |format|
      @form_field_json = field_to_json
      format.html { @form_field_json }
      format.xml  { render :xml => scoper.to_xml }
      format.json { render :json => @form_field_json }
     end
   end

   def update
     existing_field_names
     super
     CustomTranslate.mark_outdated!
    ensure
      clear_mod_cache
   end

  private

    def form_fields_list
      scoper
    end

    def field_to_json(fields = form_fields_list)
      ActiveRecord::Associations::Preloader.new(records: Array(fields), associations: [:field_choice_ws_mappings, :ws_field_mappings]).call
      fields.map do |field|
        field_data = {
            :field_type             => field.field_type,
            :id                     => field.id,
            :name                   => field.name,
            :dom_type               => field.dom_type,
            :label                  => label_name(field),
            :description            => field.description,
            :position               => field.position,
            :active                 => field.active,
            :required               => field.required,
            :required_for_closure   => field.required_for_closure,
            :choices                => get_choices(field),
            :levels                 => field.levels,
            level_three_present:    field.level_three_present,
            field_options:          field.field_options,
            workspace_id:           field.workspace_id,
            disabled_global_field:  (field.workspace.try(:global_workspace?) || field.field_type.eql?('default_workspace')) && !Workspace.current.try(:global_workspace?) && !Account.current.workspaces.single_workspace_mode
        }.merge!(add_meta_info(field))
        field_data
      end
    end

    def label_name(field)
      ( field.is_default_field? ) ? (field.field_type.eql?("default_department") ? msp_content_change("#{field.class.name.split("::").second.underscore.pluralize}.fields.#{field.name}") :
                                       I18n.t("#{field.class.name.split("::").second.underscore.pluralize}.fields.#{field.name}")) : field.label
    end

    def field_name(label, account = current_account, prefix = nil)
      # Generate field name using the field name generator
      # unique_name is always false since suffix addition need not be done for PCR fields
      name_generator = ::Field::FieldNameGenerator.new(existing_field_names, { suffix: "_#{account.id}", prefix: prefix, unique_name: false })
      name_generator.generate(label)
    end

    def add_meta_info(field)
      # will be implemented while supporting placeholder for all modules
      {}
    end

    def module_name
     "CustomFormField"
    end

    def clear_mod_cache
      send("clear_#{module_name.downcase}_fields_cache")
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{module_name}Field", workspace_id: Workspace.current.display_id)
    end

    def create_field(field_details , account=current_account)
      field_details.delete(:id)
      type = field_details.delete(:type)
      nested_fields = nested_field_levels(field_details)
      if field_details[:field_type].eql?('planning_field')
        data_source = planning_scoper(account)
        prefix = 'cfp_'
      elsif Import::CustomField::PREFIX_KEY_FIELDS.key?(field_details[:field_type])
        return unless module_name.eql?('Change')

        data_source = scoper(account)
        prefix = Import::CustomField::PREFIX_KEY_FIELDS[field_details[:field_type]]
      else
        data_source = scoper(account)
        prefix = nil
      end
      name_prop = field_name(field_details[:label], account, prefix)
      custom_field = serialize_fields(field_details) if custom_field_serialize?
      custom_field = data_source.build(field_details.slice(*custom_field_accessible_keys))
      custom_field.name = name_prop
      custom_field.workspace_id = Workspace.current&.display_id
      custom_field.build_field_mapping(field_details)
      return unless validate_field_name_duplication(custom_field, field_details[:label])
      is_saved = custom_field.save
      is_saved ? append_saved_fields_for_uniquness(custom_field) : (@invalid_fields.push(custom_field) && return custom_field)
      if custom_field.send(:nested_field?)
        nested_fields.each do |nested_field|
          nested_field.symbolize_keys!
          nested_field.delete(:action)
          is_saved = create_nested_field(custom_field, nested_field, account)
          custom_field.destroy and return custom_field unless is_saved
        end
      end
      custom_field
    end

    def create_nested_field(custom_field, nested_field, account=current_account)
      incorrect_data = (nested_field[:label].blank? || nested_field[:type].blank? || nested_field[:level].blank?)
      @invalid_fields.push(custom_field) and custom_field.errors.add(:base, "Incorrect values for level 2 and level 3 for dependant field") and return false if incorrect_data
      nested_field.delete(:id)
      nested_field.delete(:position)
      nested_custom_field = custom_field.nested_fields.build(nested_field.slice(*nested_field_accessible_keys))
      nested_custom_field.name = field_name(nested_field[:label], account)
      nested_custom_field.account = account
      nested_custom_field.workspace_id = Workspace.current.display_id
      return nil unless validate_field_name_duplication(nested_custom_field, nested_field[:label])
      is_saved = nested_custom_field.save
      is_saved ? append_saved_fields_for_uniquness(custom_field) : @invalid_fields.push(nested_custom_field)
      is_saved
    end

    def update_custom_field(custom_field, field_params)
      custom_field.update(field_params.slice(*custom_field_accessible_keys))
    end

    def validate_field_name_duplication(field, label)
      if name_taken?(field, label)
        field.errors.add(:name, I18n.t('common_activities.custom_field_error'))
        @invalid_fields.push(field) and return false
      end
      return true
    end

    def name_taken?(field, label)
      name_labels_array = [field.name, label.downcase, field.name[0..(field.name.rindex("_#{Account.current.id}") - 1)]]
      (existing_field_names & name_labels_array).any?
    end

    def existing_field_names
      @existing_field_names ||= begin
            existing_field_names = Workspace.bound_identifier.safe_send("#{module_name.downcase}_fields_from_cache").each_with_object([]) do |field, sample_array|
                sample_array << field.name
                field.nested_fields.each { |nested_field| sample_array << nested_field.name } if field.nested_field? or field.category_field?
            end
            Workspace.bound_identifier.change_planning_fields_from_cache.each { |planning_field| existing_field_names << planning_field.name } if module_name.casecmp('change').zero?
            existing_field_names
        end
    end

    def append_saved_fields_for_uniquness(field)
        existing_field_names << field.name
    end

    def flash_message(err_str)
      unless err_str.empty?
        flash[:error] = err_str
      else
        flash[:notice] = t(:"#{module_name.downcase}_fields.update.success")
      end
    end

    def get_choices(field)
      case field.field_type
        when "nested_field" then
          field.nested_choices_hash
        when "default_category" then
          field.nested_choices_hash
        when "default_status" then
          field.status_values(module_name)
        when "default_change_window" then
          field.choices(nil, true)
        else
          field.choices(nil, true)
      end
    end

  def field_to_delete(field_details)
    if field_details[:field_type].in?(planning_fields)
      data_source = planning_scoper
      @field_type = :planning_field
    else
      data_source = scoper
    end
    data_source.find field_details[:id]
  end

  def field_info(field_details)
    data_source = if field_details[:field_type].in?(planning_fields)
      planning_scoper
    elsif field_details[:field_type].eql?('default_workspace')
      workspace_field
    else
      scoper
    end
    custom_field = data_source.find(field_details.delete(:id))
    field_details.delete(:label) if custom_field.is_default_field? && !(field_details[:field_type].in?(planning_fields) || custom_field.editable_label?)
    field_details.delete(:label_changed) if custom_field.editable_label?
    custom_field
  end

  def custom_field_accessible_keys
    Itil::CustomField::ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS
  end

  def nested_field_accessible_keys
    Itil::CustomField::ITIL_NESTED_FIELD_ACCESSIBLE_KEYS
  end

  def schedule_field_reset_job
    if @field_type == :planning_field
      SidekiqWorker.enqueue(UpdateAnalysisFieldValue, { custom_field_ids: @schedule_field_reset_field_id_name.keys, account_id: current_account.id, workspace_id: Workspace.current.display_id })
    else
      super
    end
  end

  def custom_field_data
    super
    @field_data.reject { |f_d| f_d.key?("planning_fields") || f_d["field_type"].include?("default_") }.compact
  end

  def planning_fields
    []
  end

  def planning_scoper(account = current_account)
    # will be impletement later
  end

  def workspace_field
    Account.current.safe_send("#{module_name.downcase}_fields").where(field_type: 'default_workspace')
  end

  def nested_field_levels(field_details)
    field_details.delete(:levels)
  end
end
