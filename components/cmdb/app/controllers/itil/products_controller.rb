class Itil::ProductsController < Admin::AdminController
   include GlobalOnlyModuleValidationConcern
   include HelpdeskControllerMethods
   include CurrencyMethods
   include FormatDates
   
   skip_before_action :load_item
   alias :load_product :load_item

   before_action { |c| c.requires_feature :cmdb }
   
   before_action :load_product, except: [:index, :new, :create, :fetch_vendor_details, :fetch_product_vendor_info, :create_product]
   before_action :load_product_vendor, only: [:edit_vendor_form, :update_vendor, :remove_vendor]
   before_action :load_attachments, only: [:update]
   before_action :load_current_vendors, only: [:remove_vendor, :vendors]
   before_action :select_currency, only: [:show, :edit_vendor_form, :add_vendor, :update_vendor, :load_asset_fields, :vendors]
   before_action :has_associated_cis?, only: [:edit]
   before_action :load_assets_info , only: [:paginate, :assets]
   before_action :set_active, only: [:add_product_asset, :assets]
  before_action :validate_asset_privilege, only: [:add_product_asset]

   WORKSPACE_ALLOWED_ACTIONS = [:fetch_product_vendor_info, :fetch_vendor_details, :paginate, :add_product_asset, :load_asset_fields].freeze

   def index
      @items = scoper.includes(:ci_type).order(:name)
   end

   def destroy
      if @item.destroy
         flash[:notice] = render_to_string(:partial => '/helpdesk/shared/flash/delete_notice')
      else
         flash[:error] = @item.errors.full_messages.to_sentence
      end
      redirect_to itil_products_path
   end

   def edit_vendor_form
     render :partial => "edit_vendor_form"
   end

   def add_vendor
      product_vendor = @item.product_vendors.create(params[:itil_product_vendor])
      if product_vendor && product_vendor.valid?
         fetch_vendors
         respond_to do |format|
            format.js {render(:partial => "add_vendor", :locals => {:product_vendor => product_vendor})}
         end
      else
         render :json => { :failure => true, :errors => product_vendor.errors }.to_json
      end
   end

   def update_vendor
      if @product_vendor.update(params[:itil_product_vendor_edit])
         respond_to do |format|
            format.js {render(:partial => "update_vendor", :locals => {:product_vendor => @product_vendor})}
         end
      else
         render :json => { :failure => true, :errors => @product_vendor.errors }.to_json
      end
   end

   def remove_vendor
      fetch_vendors if @product_vendor.destroy
      render :partial => "remove_vendor", :locals => {:product_vendor => @product_vendor}
   end

   def add_product_asset
      params[:cmdb_config_item].merge!({ :ci_type_id => @item.ci_type_id })
      params[:cmdb_config_item][:level_field_attributes] ||= {}
      params[:cmdb_config_item][:level_field_attributes].merge!({"product_#{@item.category_id}" => @item.id} )
      params[:cmdb_config_item][:end_of_life] = default_date_format(params[:cmdb_config_item][:end_of_life]) if params[:cmdb_config_item][:end_of_life]
      @config_item = current_account.config_items.build(params[:cmdb_config_item])
      @config_item.author = current_user
      if @config_item.save
         load_assets
         load_assets_info
      end
      render :partial => "add_product_asset"
   end

   def load_asset_fields
      @field_hash = @item.ci_fields
      # Populates available vendors for the product only if "vendor" field is marked as required! - used in ItemsHelper
      @list_product_vendors = @item.vendors if @field_hash.values.flatten.detect {|f| f.field_type == "default_vendor" }
      render :partial => "add_asset_form"
   end

   def vendors
      @vendors = current_account.itil_vendors - ( @product_vendors ? @product_vendors.flat_map(&:vendor) : @item.vendors )
      render :partial => "vendors"
   end

   def assets
      load_assets
      render :partial => "assets"
   end

   def paginate
      @assets = @item.assets(params[:page], current_filter == 'deleted')
      render :partial => "product_assets", :locals => {:product => @item}
   end

   def fetch_vendor_details
      @product = scoper.find(params[:product_id])
      render :json => {:depreciation => @product.depreciation_id, :result => @product.vendors }
   end

   def fetch_product_vendor_info
      @product =scoper.find(params[:product_id])
      @product_vendor = @product.product_vendors.find_by(vendor_id: params[:vendor_id])
      render :json => @product_vendor
   end

   def create_product
      ci_type = current_account.ci_types.find_from_cache({id: params[:cmdb_ci_type_id]})
      product = ci_type.products.build(params[:itil_product])
      if product.save
         render :json => {:status => true,:item => product}.to_json
      else
         render :json => { :status => false, :errors => product.errors}.to_json
      end
   end

   def update
      super
      return unless @item.errors.messages.empty? && ((params[:update_ci].eql? "yes".freeze) && current_user.update_ci_type?)
      flash[:notice] << I18n.t("itil.product.ci_type_update_message")
      SidekiqWorker.enqueue(Cmdb::UpdateProductAssets, { product_id: @item.id, ci_type_id: @item.ci_type_id })
   end

   protected
      def scoper
         eval "Itil::Product"
      end

      def load_product_vendor
      	@product_vendor = @item.product_vendors.find(params[:product_vendor_id])
      end

      def fetch_vendors
         @vendors = current_account.itil_vendors - @item.vendors
      end

      def load_attachments
         build_attachments @item, :itil_product
      end

      def load_current_vendors
         @product_vendors = @item.product_vendors.includes(:vendor)
      end

      def permissible(workspace_id, permissible_workspace_ids)
         return super unless WORKSPACE_ALLOWED_ACTIONS.include?(action)
         (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
       end

   private

      def has_associated_cis?
         @has_ci = @item.has_ci? ? true : false
      end

      def load_assets_info
         @total_assets = @item.count_assets
         @root_ref_id = @item.root_ref_id
         if @root_ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware]
            @asset_states = {}
            current_account.ci_asset_states.each { |s| @asset_states[s.state_id] = s.name }
         end   
      end

      def load_assets
         @assets = @item.assets
      end

      def set_active
         params[:filter_name] = 'active'
         current_filter
      end

      def current_filter
         cookies[:assets_filter] = params[:filter_name] || cookies[:assets_filter] || 'active'
      end

      def allowed_permit_action?
         [:create, :update, :create_product, :add_vendor, :update_vendor, :add_product_asset].include?(action_name.to_sym)
      end

      def accessible_permit_keys
         if add_product_asset?
            load_product
            fields = Asset::AssetConstants.default_fields | [:assigned_on_date, :assigned_on_time]
            fields |= [level_field_attributes: Cmdb::CiType.level_field_attributes_permit_keys(@item.ci_type_id)] if @item.ci_type_id
            fields
         else
            return [:name, :manufacturer, :description, :description_html, :depreciation_id, :acq_mode, :ci_type_id, :status] if create? || update? || create_product?
            keys = [:price, :warranty_years, :warranty_months, :quantity]
            return keys if update_vendor?
            keys |= [:vendor_id]
            keys if add_vendor?
         end
      end

  def validate_asset_privilege
    workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : params.dig(:cmdb_config_item, :workspace_id)
    return if User.current.privileged_workspaces_cache(:manage_ci).include?(workspace_id.to_i)
    load_assets
    load_assets_info
    render(partial: 'add_product_asset', locals: {error_msg: t('flash.general.access_denied')})
  end

      def permit_cname
         return super if update? || create? || create_product?
         return :cmdb_config_item if add_product_asset?
         return :itil_product_vendor if add_vendor?
         :itil_product_vendor_edit
      end

      def add_vendor?
         action_name.eql?('add_vendor')
      end

      def update_vendor?
         action_name.eql?('update_vendor')
      end

      def add_product_asset?
         action_name.eql?('add_product_asset')
      end

      def create?
         action_name.eql?('create')
      end

      def update?
         action_name.eql?('update')
      end

      def create_product?
         action_name.eql?('create_product')
      end
end
