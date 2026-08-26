# frozen_string_literal: true

class Pom::PurchaseOrdersController < Pom::ApplicationController
  include ActionController::DataStreaming
  include DateTimeFormatter
  include FormatDates
  include DefaultLocaleConcern
  include PrimaryWorkspaceConcern
  include Pom::PurchaseOrderHelperMethods
  include Workspace::MoveWsHelper
  include Workspace::ApiHelper

  alias :permit_asset_params :permit_params

  around_replica_for(actions: %i[show index])

  before_action :set_locale, only: [:generate_pdf]
  before_action :delegator_validation, only: [:create, :update]
  before_action :load_approval, only: [:resend_approval, :cancel_approval]
  before_action :parse_expected_delivery_date, only: [:create, :update]
  include Itil::ApprovalHelperMethods
  skip_before_action :load_object, only: [:search_po, :po_feedback, :status]
  before_action :load_asset, only: :update_asset
  before_action :permit_asset_params, only: [:add_assets, :update_asset]
  before_action :validate_assets_params, only: [:add_assets]
  before_action :validate_workspace_permission, only: [:add_assets]
  before_action :set_pos, :validate_status_params, :po_by_display_id, :eligible_status_change?, only: [:status]

  before_action :validate_receive_params, only: [:receive]
  before_action :load_receive_items, only: [:receive]
  before_action :receive_delegator_validation, only: [:receive]
  before_action :validate_move_ws_params, :sanitize_move_ws_params, only: [:move_workspace]
  before_action :validate_url_include_params, only: [:index]

  def create
    @item = scoper.create!(params[cname])
    render_purchase_order(201)
  end

  def update
    build_deleted_params
    @item.update(params[cname])
    render_purchase_order
  end

  def move_workspace
    @item.update(params[cname])
    render_purchase_order
  end

  def show
    render_purchase_order
  end

  def products
    products = []
    purchase_order = @item
    purchase_order.items.includes(:product).where('item_type_id = 1 and added_to_inventory < received').each do |po_item|
      asset_type = ""
      asset_root_ref_id = ""
      asset_type_id = " "
      if po_item.product.is_hardware?
        asset_type = "hardware"
        asset_root_ref_id = Account.current.ci_types.hardware.ref_id
        asset_type_id = po_item.product.ci_type_id
      elsif po_item.product.is_consumable?
        asset_type = "consumable"
        asset_root_ref_id = Account.current.ci_types.consumable.ref_id
        asset_type_id = po_item.product.ci_type_id
      end
      products << product_hash(po_item, asset_type, asset_root_ref_id, asset_type_id)
    end
    options = {view: :products, root: :products}
    render_view(Pom::PurchaseOrderBlueprint, products, 200, options);
  end

  def receive
    @item.update_received_status @payload
    render_purchase_order
  end

  def generate_pdf
      po_form = current_account.purchase_order_form
      po_fields = po_form.active_fields.select { |f| (f.deleted == false && f.custom == true && f.field_options[:pdf]  == 'true')}
      currency_field=po_form.active_fields.select{|f| (f.name=="currency_code")}.first;
      po_number_field_visible = po_form.active_fields.select { |f| (f.name == "po_number") }.first.field_options[:pdf] == 'true'
      currency_field_visible = currency_field.field_options[:pdf]=="true"
      department_field_visible = po_form.active_fields.select { |f| (f.name == "department_id") }.first.field_options[:pdf] == "true"
      po_workspace_field_visible = Workspace.multi_workspace_mode? ? po_form.active_fields.select { |f| (f.name == "workspace_id") }.first.field_options[:pdf] == 'true' : false
      po_sub_total
      pdf_html = render_to_string(template: 'cmdb/purchase_orders/po_pdf_view',
                                  formats: [:html], handlers: :erb, layout: 'po_pdf',
       locals: {po: @item,
        po_sub_total: @po_sub_total,
        current_account: current_account,
        po_fields: po_fields,
        logo_url: current_portal.logo_url_from_cache,
        currency_field_visible: currency_field_visible,
        po_number_field_visible: po_number_field_visible,
        department_field_visible: department_field_visible,
        po_workspace_field_visible: po_workspace_field_visible,
        approvals: Pom::Approvals.new(@item, true).call
        })
      pdf = WickedPdf.new.pdf_from_string(pdf_html, encoding: 'utf8', footer: { right: '[page] of [topage]' })

      send_data pdf,
               type: 'application/pdf',
               disposition: "attachment; filename=#{@item.po_number.gsub(",", "_")}.pdf"
  end

  def index
    super
    options = {view: :public_api_index, root: :purchase_orders}
    options.merge!({meta: construct_meta}) if private_api?
    options.merge!({include: params[:include]}) unless private_api?
    render_view(Pom::PurchaseOrderBlueprint, @items, 200, options)
  end

  def search_po
    @po = po_list
    render_view(::Pom::PurchaseOrderBlueprint, @po, 200, {view: :public_api_search, root: :purchase_order})
  end

  def assets_summary
    products = []
    @item.items.where(item_type_id:1).each do |po_item|
      products << po_item if po_item.product.is_hardware? || po_item.product.is_consumable?
    end
    options = {view: :assets_summary, root: :assets}
    render_view(Pom::PurchaseOrderBlueprint, products, 200, options);
  end

  def inventory_summary
    inventory = []
    @item.items.where(item_type_id: [Pom::PurchaseOrderItem::ITEM_TYPE[:hardware_model], Pom::PurchaseOrderItem::ITEM_TYPE[:part_model]]).each do |po_item|
      inventory << po_item
    end
    options = {view: :inventory_summary, root: :inventory}
    render_view(::Pom::PoItemBlueprint, inventory, 200, options)
  end

  def send_for_approval
    params[cname] = params[cname].permit(%w(approvers_ids approval_type).freeze)
    validator = Pom::PurchaseOrderAddApprovalValidation.new(params[cname], @item)
    return render_custom_errors(validator, true) unless validator.valid?
    handle_approval(params[cname][:approvers_ids], params[cname][:approval_type])
    @item.reload
    render_approvals
  end


  def resend_approval
    @approval.update({approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
                                 remainder: true})
    render_view(Pom::PurchaseOrderApprovalBlueprint, @approval.approvable, 200, {view: :approval_index})
  end

  def cancel_approval
    @approval.cancel!
    render_view(Pom::PurchaseOrderApprovalBlueprint, @approval.approvable, 200, {view: :approval_index})
  end

  def approvals
    render_approvals
  end

  # Method for feedback - need to remove after GA
  def po_feedback
    params[:feedback][:feedback_subject] = "[Purchase Order]: "
    params[:feedback][:feedback_mail_type] = "Purchase Order Feedback"
    SubscriptionNotifier.get_feedback(current_account, current_user, params[:feedback]).deliver_custom
    @response_data = {status_code: "200"}
    render '/response'
  end

  def add_assets
    if(params[:type] == 'hardware')
      assets = prepare_assets_params(params[:asset])
      @redis_key = Redis::RedisKeys.multi_key(:po_assets, current_account.id, "#{@item.id}:#{assets[0]['level_field_attributes']["product_#{current_account.ci_types.hardware.id}"]}")
      enqueue_job(params, assets)
    elsif params[:type] == 'consumable'
      item = current_account.config_items.build(params[:asset])
      ActiveRecord::Base.transaction do
        item.save!
        product_id = item.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.product_field)
        associate_with_po(item.id)
        update_added_to_inventory(product_id, params[:asset][:level_field_attributes]["quantity_#{current_account.ci_types.consumable.id}"])
      end
    end
    render_purchase_order
  end

  def update_asset
    ParamsHelper.assign_and_clean_params({ type_fields: :level_field_attributes }, params[:asset])
    existing_count = @asset_item.quantity.to_i
    params[:asset][:from_po] = true # to skip mandtory field validation
    ActiveRecord::Base.transaction do
      @asset_item.update(params[:asset])
      product_id = @asset_item.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.product_field)
      associate_with_po(@asset_item.id)
      update_added_to_inventory(product_id, params[:asset][:level_field_attributes]["quantity_#{current_account.ci_types.consumable.id}"] - existing_count)
    end
    render_purchase_order
  end

  def error_options_mappings
    @name_mapping
  end

  def validate_params
    ParamsHelper.modify_custom_fields(params[cname][:custom_fields], @name_mapping.invert)
    validator = Pom::PurchaseOrderValidation.new(params[cname], @item, action)
    render_custom_errors(validator, true) unless validator.valid?
    assign_and_clean_params
  end

  def set_custom_errors(item = @item)
    @name_mapping ||= Hash.new
    ErrorHelper.rename_error_fields(Pom::Constant::FIELD_MAPPINGS.merge(@name_mapping), item)
  end

  def load_approval
    @approval = current_account.approvals.find(params[:approvals_id])
  end

  def status
    @response_data = {}
    status_id = Pom::PurchaseOrder.status_ids[params[cname][:purchase_orders][:status]]
    @purchase_orders.each do |po|
      next if !po[:valid]
      item = @po_by_display_id[po[:data]]
      if item.update( { status_id: status_id } )
        build_response(po, HTTP::Status::OK, @http_statuses)
      else
        build_response(po, ErrorConstants::DEFAULT_HTTP_CODE, @http_statuses, build_errors(item.errors))
      end
    end
    @response_data.merge!( ( @http_statuses.size == 1 && @http_statuses[HTTP::Status::OK] ) ? { success: true } : { purchase_orders: @purchase_orders.map { |po| po[:response] } } )
    status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
    render '/response', status: status
  end

  private

  def accessible_permit_keys
    if action_name.eql?('update_asset')
      fields = [type_fields: Cmdb::CiType.level_field_attributes_permit_keys(@asset_item.ci_type_id)]
    elsif action_name.eql?('add_assets')
      fields = Asset::AssetConstants.default_fields | [:asset_type_id, type_fields: Cmdb::CiType.level_field_attributes_permit_keys(params[:asset][:asset_type_id])]
      fields |= [assets: [:name, :serial_number, :asset_tag]] if params[:type].eql?('hardware')
    else # POM create and update flow
      @name_mapping = name_mapping(current_account.purchase_order_form.custom_fields)
      custom_fields = @name_mapping.empty? ? [nil] : @name_mapping.values
      fields = Pom::Constant.general_fields | ['custom_fields' => custom_fields] | [purchase_items: Pom::Constant::ORDER_ITEM_FIELDS]
    end
    fields
  end

  def permit_cname
    return super if create? || update?
    :asset
  end

  def load_asset
    @asset_item = current_account.config_items.active.find_by(display_id: params[:asset_id])
    return unless @asset_item.nil? || @asset_item.roots_ref_id != Cmdb::CmdbConstants::CI_TYPES[:consumable]
    render_request_error(:incorrect_data, 400)
  end

  def validate_receive_params
    params[cname][:purchase_items].each do |line_item|
      validator = Pom::ReceiveItemValidation.new(line_item)
      render_custom_errors(validator, true) unless validator.valid?
    end
  end

  def validate_status_params
    params[cname][:purchase_orders].permit(*ApiConstants::DEFAULT_PARAMS, Pom::Constant::STATUS_BULK_UPDATE_FIELDS)
    render_request_error(:max_purchase_orders, 400) and return if params[cname][:purchase_orders][:ids].size > Pom::Constant::MAX_PO
    user_workspaces_display_ids = User.current.user_workspace_ids(:create_and_edit_purchase_orders)
    @items = scoper.where(display_id: params[cname][:purchase_orders][:ids], workspace_id: user_workspaces_display_ids)
    validator = Pom::PurchaseOrderStatusValidation.new(params[cname], @purchase_orders, @items.map(&:display_id), @http_statuses = {})
    return render_custom_errors(validator, true) unless validator.valid?
  end

  def eligible_status_change?
    status = params[cname][:purchase_orders][:status]
    @purchase_orders.each do |po|
      next if !po[:valid]
      if !(@po_by_display_id[po[:data]].eligible_status_change?(Pom::PurchaseOrder.status_ids[status]))
        po[:valid] = false
        build_response(po, ErrorConstants::DEFAULT_HTTP_CODE, @http_statuses, build_errors( { status: "Invalid status" } ))
      end
    end
  end

  def po_by_display_id
    @po_by_display_id = @items.index_by(&:display_id)
  end

  def render_approvals
    render_view(Pom::PurchaseOrderApprovalBlueprint, @item, 200, {view: :approval_index})
  end

  def render_purchase_order(status = 200)
    options = {view: :public_api_show, root: :purchase_order}
    po_status = ::Pom::PurchaseOrder.po_actions_by_status[::Pom::PurchaseOrder.status_ids[@item.status_id]]
    actions = po_status[:actions].dup
    # Hiding add_to_inventory and associate_inventory action if all items are added to inventory based on ITAM powered from Device42 or not
    options[:meta] = {
        actions: actions.delete_if { |action| (action == :add_to_inventory || action == :associate_inventory) && check_ati_button },
        next_eligible: po_status[:manual_next_eligible]
    } if private_api?

    render_view(Pom::PurchaseOrderBlueprint, @item, status, options)
  end

  def po_list
    Pom::PurchaseOrder.search(current_account.id, params[:v], params[:page], nil, request.try(:uuid))
  end

  def feature_name
    :purchase_order
  end

  def delegator_validation
    purchase_order_delegator = Pom::PurchaseOrderDelegator.new(params[cname], @item, [action])
    render_custom_errors(purchase_order_delegator, true) unless purchase_order_delegator.valid?
  end

  def receive_delegator_validation
    receive_item_delegator = Pom::ReceiveItemDelegator.new(@item, @line_items, @payload, [action])
    render_custom_errors(receive_item_delegator, true) unless receive_item_delegator.valid?
  end

  def assign_and_clean_params
    ParamsHelper.assign_and_clean_params({purchase_items: :items_attributes, status: :status_id, custom_fields: :custom_field}, params[cname])
  params[cname][:items_attributes].each do |purchase_item|
      ParamsHelper.assign_and_clean_params({item_name: :name, quantity: :ordered, tax_percentage: :tax, item_type: :item_type_id}, purchase_item)
    end
    ParamsHelper.assign_checkbox_value(
        params[cname][:custom_fields],
        current_account.purchase_order_form.custom_checkbox_fields.map(&:name)
    ) if params[cname][:custom_fields]
  end

  def name_mapping(fields)
    fields.each_with_object({}) { |cf, hash| hash[cf.name] = cf.name.starts_with?('cf_') ? cf.name[3..-1] : cf }
  end

  def po_sub_total
    @po_sub_total ||= @item.items.sum(:total)
  end

  def scoper
    current_account.purchase_orders
  end

  def load_object(items = permissible_scoper)
    @item = items.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def load_objects(items = permissible_scoper)
    items = items.where(workspace_id: params[:workspace_id]) if !private_api? && validatable_workspace_id.present?
    order_by = params[:order_by].try(:to_sym)
    order_type = params[:order_type].try(:to_sym)
    filter_params = {
      wf_page: 		page,
      wf_per_page: 	per_page,
      order_type: 	Pom::Constant::ORDER_TYPE_MAPPING.fetch(order_type, Pom::Constant::DEFAULT_ORDER_TYPE),
      order_by: 		Pom::Constant::ORDER_BY_MAPPING.fetch(order_by, Pom::Constant::DEFAULT_ORDER_BY),
    }
    filter_params[:filter] = ActiveSupport::JSON.decode(params[:filter]) if params[:filter].present? && params[:filter] != 'all'
    # Pass device_id and part_id to filter for association-based filtering
    filter_params[:device_id] = params[:device_id] if params[:device_id].present?
    filter_params[:part_id] = params[:part_id] if params[:part_id].present?
    @items = items.filter_records(params: filter_params,  filter: 'Pom::PurchaseOrderFilter')
    add_link_header(page: (page + 1)) if @items.next_page.present?
  end

  def set_pos
    @purchase_orders = []
    params[cname][:purchase_orders][:ids].each do |id|
      @purchase_orders << { valid: true, data: id }
    end
  end

  def load_receive_items
    @payload = {}
    params[cname][:purchase_items].each do |item|
      @payload.merge!({item[:line_item_id] => item[:received]})
    end
    @line_items = @item.items.where(id: @payload.keys)
  end

  def construct_meta
    meta_hash = {}
    # we have total_count and total_items both representing @items.total_entries because
    # total_count was consumed by some consumer before total_items was introduced.
    # total_items is added to keep pagination meta consistent across v2 apis.
    meta_hash[:total_count] = @items.total_entries
    meta_hash[:total_items] = @items.total_entries
    meta_hash[:total_pages] = @items.total_pages
    meta_hash[:current_page] = @items.current_page
    meta_hash
  end

  def build_deleted_params
    existing_items = {}
    if params[cname][:items_attributes] && Current.private_api?
      items_id = params[cname][:items_attributes].map { |item| item[:id] }
      @item.items.each do |purchase_order_item|
        params[cname][:items_attributes] << {id: purchase_order_item.id, _destroy: 1} unless items_id.include? purchase_order_item.id
      end
    elsif params[cname][:items_attributes]
      @item.items.each do |po_item|
        existing_items["#{po_item.item_type_id}_#{po_item.item_id || po_item.name}"] = po_item.id
      end
      params[cname][:items_attributes].each do |po_item|
        identifier = "#{po_item[:item_type_id]}_#{po_item[:item_id] || po_item[:name]}"
        (po_item[:id] = existing_items[identifier]) and existing_items.delete(identifier) if existing_items[identifier].present?
      end
      existing_items.each { |_k, v| params[cname][:items_attributes] << {id: v, _destroy: 1} }
    end
  end

  def parse_expected_delivery_date
    params[cname][:expected_delivery_date] = parse_date(params[cname][:expected_delivery_date], '00:00:01', false) if params[cname][:expected_delivery_date].present?
  end

  def validate_filter_params
    permitted_fields = Pom::Constant::ADDITIONAL_INDEX_FIELDS
    permitted_fields |= Pom::Constant::INVENTORY_INDEX_FIELDS if Account.current.itam_powered_from_device42?
    permitted_fields |= ApiConstants::WORKSPACE_FIELD
    params.permit(*ApiConstants::DEFAULT_INDEX_FIELDS, *permitted_fields)
    @filter = Pom::PurchaseOrderFilterValidation.new(params, nil, true)
    render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
  end

  def validate_url_include_params
    return unless params.include?('include')
    allowed_include = Pom::Constant::ALLOWED_INCLUDE_PARAMS
    include_validation = ApiIncludeValidation.new(params, allowed_include)
    render_errors include_validation.errors, include_validation.error_options unless include_validation.valid?
  end

  def product_hash(po_item, asset_type, asset_root_ref_id, asset_type_id)
    product = {}
    product[:associated_assets_count] = po_item.added_to_inventory
    product[:total_count] = po_item.ordered
    product[:cost] = po_item.cost
    product[:asset_type] = asset_type
    product[:asset_type_id] = asset_type_id
    product[:received] = po_item.received
    product[:asset_type_root_ref_id] = asset_root_ref_id
    if(po_item.received == po_item.ordered)
      product[:status] = 'all_item_received'
    elsif(po_item.received == 0)
      product[:status] = 'not_received'
    else
      product[:status] = 'partially_received'
    end
    product[:id] = po_item.item_id
    product[:name] = po_item.name
    product[:in_progress] = get_others_redis_key(Redis::RedisKeys.multi_key(:po_assets, current_account.id, "#{@item.id}:#{po_item.item_id}")) || false
    product
  end

  def enqueue_job(params, assets)
    items_params = {
        assets: assets,
        po_id: @item.id,
        user_id: current_user.id
    }
    SidekiqWorker.enqueue(Pom::PurchaseOrderAssetWorker , items_params)
    set_others_redis_key(@redis_key, true)
  end

  def validate_assets_params
    clean_and_assign_asset
    if(params['type'] == 'hardware')
      asset_validator = Pom::PurchaseOrderAssetValidation.new(params_hash(params[:asset]).merge({ po_id: @item.id }))
    elsif(params[:type] == 'consumable')
      asset_validator = Pom::PurchaseOrderAssetValidation.new(params_hash(prepare_consumable_params).merge({ po_id: @item.id }))
    end
    render_custom_errors(asset_validator, true) unless asset_validator.valid?
    params[:asset][:impact] = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY.key(params[:asset][:impact]) if params[:asset][:impact]
  end

  def clean_and_assign_asset
    ParamsHelper.assign_and_clean_params({ asset_type_id: :ci_type_id, type_fields: :level_field_attributes }, params[:asset])
  end

  def prepare_assets_params(params)
    assets = []
    hardware_type_id = current_account.ci_types.hardware.id
    asset_cost = (params['level_field_attributes']["cost_#{hardware_type_id}"].to_f / (@item.conversion_rate || 1)) if params.dig('level_field_attributes', "cost_#{hardware_type_id}").present?
    params['assets'].each do |asset|
      item = {
          name: asset['name'],
          asset_tag: asset['asset_tag']
      }
      item.merge!(Marshal.load(Marshal.dump(params.except('assets'))))
      item['level_field_attributes']["serial_number_#{hardware_type_id}"] = asset['serial_number']
      item['level_field_attributes']["cost_#{hardware_type_id}"] = asset_cost if asset_cost.present?
      assets << item
    end
    assets
  end

  def associate_with_po(item)
    po_asset = {
        module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:asset],
        purchase_order_id: @item.id,
        item_id: item}
    Pom::PurchaseOrderAssociation.create!(po_asset) if Pom::PurchaseOrderAssociation.find_by(po_asset).nil?
  end

  def update_added_to_inventory(product_id, qunatity)
    po_item = Pom::PurchaseOrderItem.where(item_type_id: 1, item_id: product_id, purchase_order_id: @item.id).first
    po_item.update!(added_to_inventory: po_item.added_to_inventory + qunatity)
  end

  def check_ati_button
    item_type_ids = ::Account.current&.itam_powered_from_device42? ? [::Pom::PurchaseOrderItem::ITEM_TYPE[:hardware_model], ::Pom::PurchaseOrderItem::ITEM_TYPE[:part_model]] : [::Pom::PurchaseOrderItem::ITEM_TYPE[:product]]
    return true if @item.items.where(item_type_id: item_type_ids).where('received > added_to_inventory').empty?
  end

  def prepare_consumable_params
    consumable_param = params[:asset].clone
    temp_hash = {name: consumable_param[:name], asset_tag: consumable_param[:asset_tag]}
    consumable_param[:assets] = [temp_hash]
    if consumable_param[:workspace_id]
      consumable_param[:assets][0][:workspace_id] = consumable_param[:workspace_id]
      consumable_param.delete(:workspace_id)
    end
    consumable_param.delete(:name)
    consumable_param.delete(:asset_tag)
    consumable_param
  end

  def set_locale
    super if Current.private_api? && !(%w[ja-JP ko zh-CN].include? current_user.language)
  end

  def permissible_scoper
    scoper.permissible(current_user)
  end

  def sanitize_move_ws_params
    sanitize_ws_move_parameters(:create_and_edit_purchase_orders, module_name: :purchase_order)
  end

  def validate_workspace_permission
    privilege?(:create_and_edit_purchase_orders, nil, options: { workspace_id: @item.workspace_id}) ? @item : log_and_render_404
  end
end
