# frozen_string_literal: true
module EmpOnboardingCatalogItemMethods
  PRELOAD_ITEM_LIMIT = 20

  include FormService::EmpOnboardingConstants
  include Catalog::FormservMethods
  include FormService::EmpOnboardingControllerMethods
  include Catalog::EmpOnboardingControllerMethods

  CATALOG_ITEM_DEFAULT_QUANTITY = 1.freeze

  def fetch_catalog_item_fields
    item = catalog_item_scoper.find(params[:item_id])
    # Strip new field types (formula, RTE, attachment) not supported in EOB / V1
    render json: { fields: filtered_item_fields(item, support_portal: true) }
  end

  private

  def construct_form_data(field_values)
    field_values.inject({}) do |result, field|
      field.symbolize_keys!
      result[field[:id]] = field[:value]
      result.merge!(construct_form_data(field[:options_meta])) if field[:options_meta]
      result
    end
  end

  def load_currency
    @currency_symbol = current_account.currency_symbol
  end

  def fetch_actor_items(bulk_import = false)
      bulk_import ? fetch_initiator_items_from_kits(bulk_import) : fetch_kit_items
  end

  def fetch_initiator_items_from_kits(bulk_import = false)
    @mandatory_item_ids = []
    prefill_item_hash = {}
    item_ids = current_account.onboarding_kits.initiator_kits.each_with_object([]) do |kit, res|
      kit.item_data.each do |elem|
        res << elem['id']
        @mandatory_item_ids << elem['id'] if elem['required']
        prefill_item_hash[elem['id']] = elem['prefillData']  if elem['prefillData'].present?
      end
    end

    item_ids, @mandatory_item_ids = [item_ids.uniq, @mandatory_item_ids.uniq]
    return [] if item_ids.blank?
    @items = items_info(get_items(current_user, item_ids), false, bulk_import).each do |item|
      item[:prefillData] = prefill_item_hash[item[:id]] || []
    end
  end

  # Called for Initiator & other actors - New form
  def fetch_kit_items(form_data = initiator_data)
    kit_item_ids, @mandatory_item_ids, prefill_item_hash = items_from_kits(form_data).values_at(:item_ids, :m_item_ids, :prefill_item_hash)

    # exclude the items that were already selected for other actor
    unless @actor_id == INITIATOR
      other_item_ids = get_other_actor_items(@actor_id)
      kit_item_ids -= other_item_ids if other_item_ids.present?
    end

    items_list = get_items(get_eob_current_user, kit_item_ids)
    @items = items_info(items_list, true).each do |item|
      item_field_values = Array(item[:item_fields]).map { |hash| hash[:name] }
      modified_prefill_data = Array(prefill_item_hash[item[:id]]).select { |hash| item_field_values.include?(hash["name"]) } # remove deleted catalog fields in prefill data
      item[:required] = @mandatory_item_ids.include?(item[:id])
      item[:prefillData] = modified_prefill_data || []
    end
  end

  def get_eob_current_user
    if @actor_id == INITIATOR
      current_user
    elsif @onboarding_request&.check_internal?(@actor_id)
      current_account.users.find_by(id: @onboarding_request.get_actor_field_value(@actor_id))
    end
  end

  def get_items(user = nil, item_ids)
    # be cautious incase '.select' is introduced below. All attr required for formserv should be selected
    catalog_item_user_scoper(user).where(id: item_ids).includes(:icon)
  end

  def items_list_item(item, options = {})
    item_hash = {
       id: item.id,
       name: item.name,
       cost: item.cost_for_portal,
       icon_url: item.icon_url,
       icon_name: item.icon_name,        # required for setting item icon in the UI via sprites
       item_fields: get_ci_custom_fields_data(item)
    }
    if Account.current.support_v2?
      is_quantity_visible = options[:quantity_visibility]
      additional_data = is_quantity_visible ? options[:additional_data] || {'quantity' => CATALOG_ITEM_DEFAULT_QUANTITY} : nil
      item_hash.merge!(quantity: is_quantity_visible, additional_data: additional_data) if is_quantity_visible
    end
    options[:with_fields] ? item_hash.merge!(fields: filtered_item_fields(item, options)) : item_hash
  end

  def filtered_item_fields(item, options = {})
    fields = get_fields(item, options[:support_portal])
    # Strip new field types (formula, RTE, attachment) not supported in Employee Onboarding
    # and static rich text for bulk import
    fields.reject! do |field|
      field.fields.reject! { |child| child.skip_field_type? || (options[:bulk_import] && static_rich_text?(child)) } if field.has_section?
      field.skip_field_type? || (options[:bulk_import] && static_rich_text?(field))
    end
    fields
  end

  def static_rich_text?(field)
    field.type.eql?(Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text])
  end

  def items_list(items, load_limit = 0, support_portal = false, item_add_data = nil, bulk_import = false)
    items.each_with_index.inject([]) do |items_arr, (item, index)|
      options = (index < load_limit) ? {with_fields: true, support_portal: support_portal} : {}
      options.merge!(additional_data: item_add_data&.dig('additional_data', item.id.to_s), quantity_visibility: item.quantity_visibility, bulk_import: bulk_import)
      items_arr.push(items_list_item(item, options))
    end
  end

  def load_form_items(bulk_import = false)
    # skip loading items for initiator :new form
    @items = [] and return if !current_account.service_catalog_enabled?
    item_list = fetch_actor_items(bulk_import)
  end

  def items_info (item_list, support_portal = false, bulk_import = false)
    fetch_limit = (@actor_id.eql?(ACTORS_BY_TOKEN[:employee]) || bulk_import) ? item_list.length : PRELOAD_ITEM_LIMIT
    @items = items_list(item_list, fetch_limit, support_portal, nil, bulk_import)
  end

  def catalog_item_scoper
    account.catalog_items.active.visible
  end

  def catalog_item_user_scoper(user)
    user ? catalog_item_scoper.visible_to_user(user) : catalog_item_scoper
  end

  def account
    @current_account ||= Account.current
  end

  def initiator_data
    if @actor_id == INITIATOR
      construct_form_data(decode_and_symbolize(sanitize_actor_data).first[:field_data])
    else
      construct_form_data(@onboarding_request.initiator_data.field_data)
    end
  end

  def items_from_kits(form_data, skip_conditions = false)
    item_ids = []
    mandatory_item_ids = []
    prefill_item_hash = {}
    cached_kits = current_account.kits_index_from_cache.key?(@actor_id) ? current_account.kits_index_from_cache[@actor_id] : []
    return items_hash if cached_kits.blank?
    form_data = transform_form_data(form_data)
    kits = current_account.onboarding_kits.where(id: kit_ids_by_skip_conditions_check(skip_conditions, form_data, cached_kits))
    kits.each do |kit|
      if kit.matches(form_data) || skip_conditions
        kit.item_data.each do |item|
          item_ids << item['id']
          mandatory_item_ids << item['id'] if item['required']
          if item['prefillData'].present?
            if prefill_item_hash[item['id']].present?
              prefill_item_hash[item['id']] = (prefill_item_hash[item['id']] + item['prefillData']).each_with_object({}) { |hash, new_hash| new_hash.merge!(hash['name'] => hash) }.values
            else
              prefill_item_hash[item['id']] = item['prefillData']
            end
          end
        end
      end
    end
    items_hash(item_ids.uniq, mandatory_item_ids.uniq, prefill_item_hash)
  end

  def transform_form_data(form_data, multiselect_field_values = {})
    @multiselect_fields ||= JSON.parse(current_account.reload.employee_onboarding_form.actor_form.active_fields.select { |field| field if field.multi_select_field? }.to_json)
    @multiselect_fields.each { |field| multiselect_field_values[field['id']] = field["choices"] }
    form_data.each { |id, choices| form_data[id] = get_choice_value(choices, multiselect_field_values[id]) if multiselect_field_values[id].present? }
    form_data
  end

  def get_choice_value(form_choices, multiselect_values, choices = [])
    multiselect_values.each { |choice| choices << choice['value'] if form_choices&.include?(choice['id']) || form_choices&.include?(choice['value']) }
    choices
  end

  def items_hash(item_ids = [], m_item_ids = [], prefill_item_hash = {})
    Hash.new.tap do |items_hash|
      items_hash[:item_ids] = item_ids
      items_hash[:m_item_ids] = m_item_ids
      items_hash[:prefill_item_hash] = prefill_item_hash
    end
  end

  def get_ids(value, cached_kits, field, ids = [])
    value.each do |val|
      id = cached_kits.dig(field, 1, val.to_s)
      ids << id if id.present?
    end
    ids
  end

  # rubocop:disable Style/EachWithObject
  def kit_ids_by_skip_conditions_check(skip_conditions, form_data, cached_kits)
    return current_account.onboarding_kits.where(actor_id: @actor_id).map(&:id) if skip_conditions
    kit_ids = form_data.inject([]) do |arr, (field, value)|
      ids = (value.is_a?(Array) ? get_ids(value, cached_kits, field) : cached_kits.dig(field, 1, value.to_s))
      arr << ids if ids.present?
      cached_kits.dig(field, 0).each { |val, ids| arr << ids if val != value }
      arr
    end

    # Add the default kit items
    kit_ids << cached_kits[:default]
    kit_ids.tap(&:flatten!).tap(&:uniq!)
  end
  # rubocop:enable Style/EachWithObject
end
