class Sandbox::Validation::CatalogItemHandler

  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::Formserv::Utils

  def perform_validation(model_data)
    @validation_message = {}

    modified_data = model_data[OPERATION_MODIFIED]
    if modified_data.present?
      validate(modified_data,[:check_type_conversion]) 
      validate_limit(modified_data)
      validate_uniqueness(modified_data)
    end
  end

  private


  def validate(model_data,validation_callbacks,options={})
    catalog_items = load_catalog_items(model_data)
    catalog_items.each do |catalog_item|
      validation_callbacks.each { |validation_callback| catalog_item.send(validation_callback) }
      if catalog_item.errors.any?
        @validation_error ||= true
        add_to_validation_message(catalog_item, :validation_callback_errors, catalog_item.errors.full_messages)
      end
    end
  end

  def validate_limit(data)
    objects = load_catalog_items(data)
    objects.each do |object|
      diff_details = data[:"#{object.id}.txt"]
      limit_exceeded_field_names = validate_field_limit(diff_details, CATALOG_ITEM_MODEL)
      @validation_error ||= true
      add_to_validation_message(object, :count_error, limit_exceeded_field_names) if limit_exceeded_field_names.present?
    end
  end

  def validate_uniqueness(data)
    objects = load_catalog_items(data)
    objects.each do |object|
      diff_details = data[:"#{object.id}.txt"]
      uniqueness_mismatches = validate_field_uniqueness(diff_details)
      add_to_validation_message(object, :uniq_error, uniqueness_mismatches) if uniqueness_mismatches.present?
    end
  end

  def scoper
    Workspace.current.catalog_items
  end

  def load_catalog_items(model_data)
    obj_ids = model_data.keys.map { |file_name| get_id_from_file(file_name.to_s) }
    scoper.where(id: obj_ids)
  end

  def add_to_validation_message(object, error_type, error_info)
    service_catalog_symbol = :service_catalog
    @validation_message[service_catalog_symbol] ||= {}
    @validation_message[service_catalog_symbol][object.name] ||= {}
    @validation_message[service_catalog_symbol][object.name].merge!({
      error_type.to_sym => error_info
    })
  end
end