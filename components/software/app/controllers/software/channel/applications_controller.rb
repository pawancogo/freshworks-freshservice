class Software::Channel::ApplicationsController < Software::ApplicationsController
  include Software::RequireFeatureChecksConcern

  skip_before_action :check_privilege, :verify_authenticity_token, :check_day_pass_usage_with_user_time_zone, :set_msg_id, only: [:find_or_create, :bulk_destroy_by_config_id]
  before_action :set_field_mapping, :validate_params, :load_name_map, :load_reference_software, :sanitize_params, only: [:find_or_create]
  before_action :manipulate_name_with_inst_id, :load_object, :after_load_object, :fix_app_status, :fix_author_type, :build_object, :set_category_manufacturer, only: [:find_or_create]
  before_action :validate_bulk_delete_by_config_id_params, :load_objects_by_config_id, :check_contract_associations, only: [:bulk_destroy_by_config_id]

  def find_or_create
    if @item.new_record?
      render_custom_errors and return unless @item.save(validate: false)
      response_code = 201
    else
      render_custom_errors and return unless @item.save(validate: false)
      response_code = 200
    end
    render_view(Software::ApplicationBlueprint, @item, response_code, { view: :private_api_show, root: :application, meta: {} })
  end

  def bulk_destroy_by_config_id
    if @items.present?
      soft_delete_relationships(@items.map(&:id))
      deleted_at_time = Time.now.utc
      # This time used in condition to delete the applications.
      @items.update_all(deleted: true, updated_at: deleted_at_time)
      # Enqueue the job to delete the applications from CMDB and its related data
      SidekiqWorker.enqueue(Software::DestroyCmdbApplications, {deleted_at: deleted_at_time})
      Rails.logger.info("Bulk delete of applications with config_id: #{params[:config_id]} , account_id : #{current_account.id} is enqueued for deletion.")
    end
    head :accepted
  end

  private

  def load_objects_by_config_id
    # config_id is upserted by the SaaS Discovery Service
    @items = scoper.where(config_id: params[:config_id])
  end

  def software_scoper
    Directory::Software
  end

  def feature_name
    [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
  end

  def permittable_params
    Software::ApplicationConstants::DEFAULT_PRIVATE_FIELDS + Software::ApplicationConstants::SAAS_APP_MGMT_FIELDS + Software::ApplicationConstants::INTEGRATION_FIELDS - Software::ApplicationConstants::INTEGRATION_EXCLUDED_FIELDS
  end

  def validate_bulk_delete_by_config_id_params
    params.permit(Software::ApplicationConstants::BULK_DELETE_BY_CONFIG_ID_FIELDS, ApiConstants::DEFAULT_PARAMS)
    render_errors({config_id: 'missing_field'}) if params[:config_id].blank?
  end

  def sanitize_params
    super
    params[cname][:instance_identifier] = RailsFullSanitizer.sanitize(params[cname][:instance_identifier]) if params[cname][:instance_identifier].present?
  end

  def fix_app_status
    if params[cname].key? :status
      params[cname][:status_id] = Cmdb::Application::STATUS_KEYS_BY_LABELS[(params[cname].delete(:status).try(:split) || []).join('_').to_sym]
    else
      params[cname][:status_id] = Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered] if @item.nil? || @item.status_id.blank?
    end
  end

  def fix_author_type
    source_value = params[cname][:source_list].is_a?(Array) ? params[cname][:source_list].first : params[cname][:source_list]
    params[cname][:author_type] = (Cmdb::Application::AUTHOR_TYPE[source_value.downcase.to_sym] || 0) if source_value.present?
  end

  def load_name_map
    @software_id_vs_names = software_scoper.get_name_map
  end

  def load_reference_software
    software_name = params[cname][:name].strip.downcase
    @ref_software = software_scoper.find(@software_id_vs_names[software_name]) if @software_id_vs_names[software_name].present?
  end

  def load_applications(conditions)
    @items = scoper.includes([:sources, :application_category, :manufacturer, :manager]).where(conditions).order(:id)
  end

  def load_record_by(token)
    return if @item.present?
    @items.each do |item|
      next unless item.name.casecmp?(token)
      @item = item and return if item.instance_identifier.blank? || params[cname][:instance_identifier].nil? || item.instance_identifier.casecmp?(params[cname][:instance_identifier])
      params[cname][:name] = @name_with_inst_id and return
    end
  end

  def load_record_by_attribute(attribute, value)
    return unless value.present?
    @item = @items.detect { |item| item[attribute]&.casecmp?(value) }
    params[cname][:name] = @name_with_inst_id if @item&.name&.casecmp?(@name_with_inst_id)
  end

  def enrich_description
    params[cname][:description] = @ref_software.description if params[cname][:description].nil? && @item&.description.nil?
  end

  def enrich_category
    params[cname][:category_name] = @ref_software.category&.first if params[cname][:category_name].nil? && @item&.category_id.nil?
  end

  def enrich_manufacturer
    params[cname][:manufacturer_name] = @ref_software.publisher_name if @item&.manufacturer_id.nil?
  end

  def enrich_with_reference
    params[cname][:directory_ref_id] = @ref_software.id
    enrich_description
    enrich_category
    enrich_manufacturer
  end

  def manipulate_name_with_inst_id
    @name_with_inst_id = params[cname][:label].dup
    @name_with_inst_id << '-' + params[cname][:instance_identifier] if params[cname][:instance_identifier].present?
  end

  def load_applications_wrapper
    name_values = [ @name_with_inst_id, params[cname][:label], params[cname][:name] ]
    params[cname][:instance_identifier].present? ? load_applications(['instance_identifier = ? OR name IN (?)', params[cname][:instance_identifier], name_values]) : load_applications(['name IN (?)', name_values])
  end

  def load_object
    # loads record by matching either of the below attributes in the same order.
    # 1.(label + instance_identifier), 2.label, 3.name
    if @ref_software.present?
      load_applications(['directory_ref_id = ?', @ref_software.id])
      load_record_by_attribute(:instance_identifier, params[cname][:instance_identifier])
    end
    if @item.nil?
      load_applications_wrapper
      load_record_by_attribute(:name, @name_with_inst_id)
    end
    load_record_by(params[cname][:label])
    load_record_by(params[cname][:name])
  end

  def after_load_object
    enrich_with_reference if @ref_software
    label = params[cname].delete(:label)
    return if params[cname][:name].eql?(@name_with_inst_id)
    @item ? params[cname].delete(:name) : params[cname][:name] = label
  end

  def build_object
    super if @item.nil?
  end

  def set_category_manufacturer
    @item.attributes = params[cname] unless @item.new_record?
    @item.set_category
    @item.set_manufacturer
  end
end
