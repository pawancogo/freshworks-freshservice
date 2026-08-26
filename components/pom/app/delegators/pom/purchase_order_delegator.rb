class Pom::PurchaseOrderDelegator < BaseDelegator
  include Pom::CurrencyFormatter
  ## to be uncommented after beta release
  validate :validate_vendor_id
  validate :validate_product_id
  validate :action_validation
  validate :department_validation
  validate :currency_country_validation
  validate :validate_global_workspace
  validate :validate_workspace_visibility
  validate :validate_workspace_access, if: -> { @workspace_id.present? && @actions.include?(:update) }

  def initialize(params, existing_order, actions=[])
    @vendor_id = params[:vendor_id]
    @purchase_items = params[:items_attributes]
    check_params_set(params[:custom_fields]) if ParamsHelper.hash_like?(params[:custom_fields])
    @existing_order =  existing_order
    @department_id = params[:department_id]
    @workspace_id = params[:workspace_id] || existing_order.workspace_id
    @params = params
    if  !actions.include?(:create) && @params[:status_id] && @existing_order.status_code != @params[:status_id]
      @actions = [:status_update]
    else
      @actions = actions
    end
    super(existing_order)
  end

  def validate_vendor_id
    return unless @vendor_id
    if account.itam_powered_from_device42?
      vendor = Itam::Vendor.find(@vendor_id)
      errors.add(:vendor_id, 'Invalid vendor') if vendor.blank? || !vendor.is_vendor
    else
      errors.add(:vendor_id, 'Invalid vendor') unless Account.current.itil_vendors.exists?(id: @vendor_id)
    end
  end

  def validate_global_workspace
    return unless @workspace_id == Account.current.global_workspace_from_cache.display_id
    errors.add(:workspace_id, 'Invalid Workspace')
  end

  def validate_workspace_visibility
    return if errors[:workspace_id].present?
    active_workspace = Account.current.workspaces.where(state: Workspace::WORKSPACE_STATE[:active], display_id: @workspace_id).exists?
    errors.add(:workspace_id, message: :inactive_workspace_id, module_name: 'Purchase Order') unless active_workspace
  end

  def validate_workspace_access
    return if errors[:workspace_id].present?
    return if User.current.privilege?(:create_and_edit_purchase_orders, nil, options: { workspace_id: @workspace_id })
    errors.add(:workspace_id, message: :unaccessible_workspace_id)
  end

  def validate_product_id
    return if @purchase_items.nil?

    account.itam_powered_from_device42? ? validate_d42_items : validate_fs_items
  end

  def validate_fs_items
    product_id_name_map, software_id_name_map = build_fs_item_maps
    validate_fs_products(product_id_name_map)
    validate_fs_softwares(software_id_name_map)
  end

  def build_fs_item_maps
    product_id_name_map = Hash.new
    software_id_name_map = Hash.new

    @purchase_items.each_with_index do |purchase_item, index|
      item_data = {name: purchase_item[:name], index: index}

      if purchase_item[:item_type_id].equal?(Pom::PurchaseOrderItem::ITEM_TYPE[:product])
        product_id_name_map[purchase_item[:item_id]] = item_data
      elsif purchase_item[:item_type_id].equal?(Pom::PurchaseOrderItem::ITEM_TYPE[:software])
        software_id_name_map[purchase_item[:item_id]] = item_data
      end
    end

    [product_id_name_map, software_id_name_map]
  end

  def validate_fs_products(product_id_name_map)
    return if product_id_name_map.empty?
    return if Itil::Product.where(id: product_id_name_map.keys).count == product_id_name_map.keys.count

    existing_products = Itil::Product.where(id: product_id_name_map.keys).all
    product_id_name_map.each do |key, value|
      errors.add("purchase_items_#{value[:index]}", 'Invalid product') unless existing_products.detect { |existing| existing.id == key }
    end
  end

  def validate_fs_softwares(software_id_name_map)
    return if software_id_name_map.empty?

    user_workspaces_display_ids = User.current.user_workspace_ids(:view_ci)
    existing_softwares_query = Cmdb::Application.where(
      id: software_id_name_map.keys,
      status_id: Cmdb::Application::STATUS_CODES.key(:managed),
      workspace_id: user_workspaces_display_ids
    )

    return if existing_softwares_query.count == software_id_name_map.keys.count

    existing_softwares = existing_softwares_query.all
    software_id_name_map.each do |key, value|
      errors.add("purchase_items_#{value[:index]}", 'Invalid software') unless existing_softwares.detect { |existing| existing.id == key }
    end
  end

  def validate_d42_items
    hardware_model_ids_map, part_model_ids_map, software_component_ids_map = build_d42_item_maps
    validate_hardware_models(hardware_model_ids_map)
    validate_part_models(part_model_ids_map)
    validate_software_components(software_component_ids_map)
  end

  def build_d42_item_maps
    hardware_model_ids_map = {}
    part_model_ids_map = {}
    software_component_ids_map = {}

    index = 0
    while index < @purchase_items.length
      purchase_item = @purchase_items[index]
      item_data = {name: purchase_item[:name], index: index}

      case purchase_item[:item_type_id]
      when Pom::PurchaseOrderItem::ITEM_TYPE[:hardware_model]
        hardware_model_ids_map[purchase_item[:item_id]] = item_data
      when Pom::PurchaseOrderItem::ITEM_TYPE[:part_model]
        part_model_ids_map[purchase_item[:item_id]] = item_data
      when Pom::PurchaseOrderItem::ITEM_TYPE[:software_component]
        software_component_ids_map[purchase_item[:item_id]] = item_data
      end

      index += 1
    end

    [hardware_model_ids_map, part_model_ids_map, software_component_ids_map]
  end

  def validate_hardware_models(hardware_model_ids_map)
    validate_d42_model_type(hardware_model_ids_map, :hardware_model)
  end

  def validate_part_models(part_model_ids_map)
    validate_d42_model_type(part_model_ids_map, :part_model)
  end

  def validate_software_components(software_component_ids_map)
    validate_d42_model_type(software_component_ids_map, :software_component)
  end

  def validate_d42_model_type(ids_map, model_type)
    return if ids_map.empty?

    config = Itam::Constants::D42_MODEL_VALIDATIONS[model_type]
    input_ids = ids_map.keys
    response = config[:reader_class].constantize.new.filter(filters: { id: input_ids })
    valid_ids = response&.dig(config[:response_key])&.map { |item| item[config[:id_key]] } || []

    (input_ids - valid_ids).each do |missing_id|
      errors.add("purchase_items_#{ids_map[missing_id][:index]}", "Invalid #{config[:model_name]} ID: #{missing_id}")
    end
  end

  def department_validation
    return unless @department_id
    errors.add(:department_id, 'Invalid department') unless Account.current.departments.exists?(id: @department_id)
  end

  def action_validation
    return if @actions.include?(:create)
    if @params[:vendor_id] && @existing_order.vendor_id != @params[:vendor_id]
      @actions << :vendor_update
    end

    ## check for valid actions
    @actions.each do |action|
      unless @existing_order.eligible_next_action?(action)
        errors.add(:base, 'Invalid action')
      end
    end

    ## check for valid status changes
    if @params[:status_id]
    unless @existing_order.eligible_status_change?(@params[:status_id])
        errors.add(:base, 'Invalid status')
    end
      end

  end

  def currency_country_validation
    return unless @params[:currency_country]
    errors.add(@params[:currency_country], 'Invalid country') unless valid_country?( @params[:currency_country])
  end
end
