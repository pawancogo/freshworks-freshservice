class Itil::VendorsController < Admin::AdminController

  include CurrencyMethods
  include HelpdeskControllerMethods
  include ApplicationHelper
  include Itil::VendorsHelper
  include GlobalOnlyModuleValidationConcern

  rescue_from ActiveRecord::RecordNotUnique, with: :duplicate_vendor
  skip_before_action :load_item

  before_action { |c| c.requires_feature :cmdb }

  before_action :load_item, except: [:index, :create, :autocomplete, :new] # need to remove the autocomplete.  Since it is a dead code.  Commit for reference: https://github.com/freshdesk/itildesk/commit/74db56305c2140daa3f63a300e6d75df5ffbcb24
  before_action :load_product_vendor, only: [:remove_product, :update_product, :edit_product_form]
  before_action :select_currency, only: [:show, :edit_product_form, :update_product, :add_product, :remove_product]

  def index
    @items = scoper.includes(:products)
  end

  def new
    respond_to do |format|
      format.html { render(partial: "vendor_form")}
    end
  end

  def create
    @item.save!
    respond_to do |format|
      # While adding vendor form Asset/contract Page, it needs only that vendor detail
      from_list = params.delete(:from_list)
      if from_list&.to_bool
        @items = scoper
        format.html { render(partial: "vendors")}
      else
        format.json { render json: {status: true, item: @item} }
      end
    end
  end

  def show
    @product_vendors = @item.product_vendors.includes(:product)
    @contracts = @item.contracts.exclude_archived_ws.joins(:renewals).where('cmdb_contract_renewals.history_type = ?', Contract::ContractConstants::HISTORY_KEYS_BY_TOKEN[:current]).includes(:current_data, :current_renewal, :type).permissible(current_user)
    @vendor_page = true
    @address = @item.address
    vendor_data
    fetch_products
  end

  def update
    remove_empty_address_attributes
    update_from = params[nscname].delete(:update_from)
    @item.attributes = (params[nscname])
    @item.save!
    if update_from == "list"
      @items = scoper
      render_data = render(partial: "vendors")
    else
      vendor_data
      @product_vendors = @item.product_vendors.includes(:product)
      render_data = render(partial: "detail")
    end
    respond_to do |format|
      format.html {render_data}
    end
  end

  def add_product
    @product_vendors = @item.product_vendors.includes(:product)
    product_vendor = @item.product_vendors.create(params[:itil_product_vendor])
    if product_vendor && product_vendor.valid?
      fetch_products
      respond_to do |format|
        format.js {render(partial: "add_product", locals: {product_vendor: product_vendor})}
      end
    else
      render json: { failure: true, errors: product_vendor.errors}.to_json
    end
  end

  def update_product
    @product_vendors = @item.product_vendors.includes(:product)
    if @product_vendor.update(params[:itil_product_vendor_edit])
      respond_to do |format|
        format.js {render(partial: "update_product", locals: {product_vendor: @product_vendor})}
      end
    else
      render json: {failure: true, errors: @product_vendor.errors}.to_json
    end
  end

  def edit_product_form
    respond_to do |format|
      format.html {render(partial: "edit_product_form", locals: {product_vendor: @product_vendor})}
    end
  end

  def edit
    respond_to do |format|
      format.html { render partial: "vendor_form"}
    end
  end

  def remove_product
    fetch_products if @product_vendor.destroy
    @product_vendors = @item.product_vendors.includes(:product)
    render partial: "remove_product", locals: {product_vendor: @product_vendor}
  end


  def destroy
    if @item.destroy
      @items = scoper
      if params[:from_page] == "index"
        respond_to do |format|
          format.html { render(partial: "vendors")}
        end
      else 
        redirect_to(itil_vendors_path)
      end
    else
      respond_to do |format|
        format.json {render json: {error: @item.errors}, status: 400}
        format.html do 
          error_msg = @item.errors.messages[:base].join(",")
          flash[:error] = error_msg
          redirect_to(itil_vendors_path, :error => flash)
        end 
      end
    end

  end

  private

  def scoper
    current_account.itil_vendors
  end

  def nscname
    @nscname ||= "itil_vendor"
  end

  def allowed_permit_action?
    [:add_product, :update_product, :create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    return [:product_id, :price, :warranty_years, :warranty_months, :quantity] if add_product? || update_product?
    [
      :name, :description, :email, :contact_name, :phone, :mobile, :update_from,
      address_attributes: [:first_name, :last_name, :address1, :address2, :city, :state, :country, :zip],
      custom_field: custom_fields
    ]
  end

  def accessible_except_keys
    :update_from if action_name.eql?('create')
  end

  def permit_cname
    return :itil_product_vendor if add_product?
    return :itil_product_vendor_edit if update_product?
    super
  end

  def add_product?
    @add_product ||= action_name.eql?('add_product')
  end

  def update_product?
    @update_product ||= action_name.eql?('update_product')
  end

  def custom_fields
    current_account.vendor_form.custom_fields.map(&:name)
  end

  def load_product_vendor
    @product_vendor = @item.product_vendors.find(params[:product_vendor_id])
  end

  def fetch_products
    @products = current_account.itil_products - @item.products
  end

  def load_by_param(id)
    scoper.find(id.to_i)
  end

  def duplicate_vendor(e)
    respond_to do |format|
      format.json {render json: {error: "name_uniq_error"}, status: 400}
    end
  end

  protected

  def build_item
    remove_empty_address_attributes
    super
  end

  def remove_empty_address_attributes
    params[nscname].extract!(:address_attributes) if %w(create update).include?(params[:action]) && params[nscname][:address_attributes]&.values&.all? { |attr| attr.blank? }
  end
end
