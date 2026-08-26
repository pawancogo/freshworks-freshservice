class Cmdb::ContractsController < ApplicationController

	include Contract::ContractConstants
	include Cmdb::CiTypesHelper
	include CurrencyMethods
	include CloudFilesHelper
	include FormatDates
	include Asset::CiTypeToAssetType
	include Integrations::Constants
	include ::Cmdb::AssetPermissionsConcern
  include Contract::ContractHelperMethods
  include StrongParams::Contract
  helper AutocompleteHelper

	before_action { |c| c.requires_feature :contract}
	before_action :parse_dates, :only => [:create, :update, :submit_for_renewal]
	before_action :verify_dates, :only => [:create]
	before_action :validate_approver, :only => [:create, :update], :if => :api_call?
	before_action :load_contract_with_renewal, only: [:edit, :renew_contract, :extend_contract, :show, :update, :submit_for_approval, :reject, :cancel,
		:reject_comments, :attach_file, :attach_ci]
	before_action :load_contract, :only => [:list_assets, :detach_item_from_module, :approve, :submit_for_renewal, 
		:approve_renewal, :reject_renewal, :reject_renewal_comments, :list_history, :list_activities, :show, :initiate_esign, :edit_envelope, :void_esign, :docusign_loader, :remove_resource_data]
	before_action :load_contract_item, only: [:detach_item_from_module]
	before_action :parse_renewal_item_attributes, only: [:create, :update, :submit_for_renewal], unless: :api_call?
	before_action :permit_params, :remove_attachment_params, only: [:create, :update, :attach_ci, :submit_for_renewal]
	before_action :build_contract, :only => [:create]
	before_action :load_current_contract, :only => [:show,:initiate_esign, :void_esign, :edit_envelope,:docusign_loader, :remove_resource_data]
	before_action :validate_workspace, only: [:create, :update, :attach_file, :edit, :submit_for_renewal, :renew_contract, :extend_contract, :cancel, :detach_item_from_module]
	before_action :validate_application_access, only: [:create, :update]
	before_action :load_resource_data, :only => [:show, :docusign_loader, :remove_resource_data]
	before_action :verify_params, :set_current_data_id, :only => [:update], :if => :api_call?
	before_action :build_file, :only => [ :create, :update, :attach_file, :submit_for_renewal ]
	before_action -> { validate_workspace(:view_ci) }, only: [:attach_ci, :detach_item_from_module]
	before_action :update_item, :only => [:attach_ci]
	before_action :load_contract_items, :only => [:list_assets, :attach_ci]
	before_action :set_product_and_vendor, only: [:new, :create, :edit, :update]
	before_action :load_renewal, :only => [:approve_renewal, :reject_renewal]
	before_action :set_selected_tab
	before_action :select_currency, only: [:show, :new, :edit, :renew_contract, :extend_contract, :list_history]
	before_action :validate_renewable_contract, only: [:renew_contract, :extend_contract]
	before_action :load_contract_type_fields, :only => [:edit, :show, :render_dynamic_fields]
	before_action :initialize_docusign_client, :only => [:initiate_esign, :void_esign, :edit_envelope]
	before_action :validate_delete_privilege, only: [:destroy]
  before_action :load_contract_sort_fields, only: [:index]
  before_action :load_contract_filter_fields, only: [:index, :filterable_fields]
	before_action :check_force_authn_redis_key, only: [:approve, :reject, :approve_renewal, :reject_renewal]
	after_action :remove_force_authn_redis_key, only: [:approve, :reject, :approve_renewal, :reject_renewal]

	def new
		@contract = scoper.new
		@current_data = @contract.build_current_data
		prefill_contract_type
	end

	def create
		associate_itil_attachments(@contract, params)
		if @contract.save
			respond_to do |format|
				format.html {
					redirect_to(cmdb_contract_path(@contract), :notice => t("cmdb.items.created", :ci_name => @contract.name.camelize))
				}
				format.json {
					render :json => {:success => true, :contract => @contract}
				}
			end
		else
			respond_to do |format|
				format.html {	
					@contract.attachments=[]
					render :action => "new"
				}
				format.json {
					render :json => { :success => false, :errors => @contract.errors.full_messages.concat(@contract.current_data.errors.full_messages) }
				}
			end
		end
	end

	def show
		@history = @contract.renewals
		load_current_and_future
		@renewal = @contract.build_renewal if @contract.is_renewable?
		respond_to do |format|
			format.html {}
			format.json {
				render :json => @contract
			}
		end
	end

  def index
    @contracts = contract_scoper.joins(:renewals).permissible(current_user).filter_records(params: params, filter: Cmdb::Filters::CustomContractFilter, page: params[:page]) if %w(all active expired).include?(params[:filter_name]) && !params[:format].eql?('json')
    preload_vendors_for_contracts if current_account.itam_powered_from_device42? && @contracts.present?
    respond_to do |format|
      format.html do
        render partial: 'list_contracts' if params[:page]
      end
      format.js do
        render 'index', formats: [:rjs]
      end
      format.json do
        @contracts = contract_scoper.joins(:renewals).permissible(current_user).filter_records(params: params, filter: Cmdb::Filters::CustomContractFilter, page: params[:page])
        json = '['; sep = ''
        @contracts.each do |contract|
          json << sep + contract.to_json; sep = ','
        end
        render json: json + ']'
      end
    end
  end

	def edit
		# Set the contract status to draft - if it has an approver
		@contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft] if @contract.approver.present?
	end

	def update
		associate_itil_attachments(@contract, params)
		# Set contract in Draft status while updating, except for the Expiry notification update from details page.
		@contract.status = STATUS_KEYS_BY_TOKEN[:draft] unless (params[:cmdb_contract].keys - ["notify_expiry", "notify_before", "to_emails"]).empty?
		if @contract.update(params[:cmdb_contract])
			@contract.send_to_esv2_and_central
			respond_to do |format|
				format.html {
					redirect_to(cmdb_contract_path(@contract), :notice => t("cmdb.items.updated", :ci_name => @contract.name.to_str.camelize))
				}
				format.json {
					render :json => { :success => true, :contract => @contract }
				}
			end
		else
			@contract.attachments = @contract.attachments.where("id is not null").all
			respond_to do |format|
				format.html {
					@contract.errors.full_messages.concat(@contract.current_data.errors.full_messages)
					render :action => "edit"
				}
				format.json {
					render :json => { :success => false, :errors => @contract.errors.full_messages.concat(@contract.current_data.errors.full_messages) }
				}
			end
		end
	end

	def destroy
		unprivileged_items = []
		if @unprivileged_ids.present?
			contract_scoper.where(display_id: @unprivileged_ids).find_each do |unpriv_item|
				unprivileged_items << unpriv_item.name.camelize
			end
		end
		notice_txt = ''
		notice_txt = (@items.size > 1) ? t("cmdb.contract.bulk_delete") : t("cmdb.contract.delete_single") if @items.present?
		notice_txt += "<br>" if @items.present? && unprivileged_items.present?
		notice_txt += t("cmdb.contract.unprivileged_delete_error", items: unprivileged_items.join(",")) if unprivileged_items.present?
		@items.each { |item| item.destroy }
        redirect_to(cmdb_contract_filter_default_path(filter_name: 'active'), notice: notice_txt)
	end

	def cancel
		redirect_page(cmdb_contract_path(@contract), @contract.cancel ? get_flash_message(@contract) : @contract.current_data.errors.full_messages.to_sentence )
	end

	def approve
		approver_action
	end

	def reject
		approver_action false
	end

	def approve_renewal
		redirect_page(cmdb_contract_path(@contract), @renewal ? ( @renewal.approve ? get_flash_message(@renewal, true) : @renewal.errors.full_messages.to_sentence) :  t("cmdb.contract.error_status"))
	end

	def reject_renewal
		redirect_page(cmdb_contract_path(@contract), @renewal ? ( @renewal.reject(params[:cmdb_contract_renewal][:comments]) ? get_flash_message(@renewal, true) : @renewal.errors.full_messages.to_sentence ) : t("cmdb.contract.error_status"))
	end

	def submit_for_approval
		return render_response(t('cmdb.contract.status_modified')) unless @contract.current_data.draft?
		@contract.status = STATUS_KEYS_BY_TOKEN[:pending]
		if @contract.save
			render_response(t("cmdb.contract.submitted_for_approval", :contract_name => @contract.name.camelize), true)
		else
			render_response(t('cmdb.contract.submit_for_approval_error'))
		end
	end

	def submit_for_renewal
		if @contract.renewal
			redirect_to(cmdb_contract_path(@contract), :notice => "Renewal/Extension already requested")
		else
			rejected_renewal = @contract.rejected_renewal
			if rejected_renewal
				rejected_renewal.history_type = HISTORY_KEYS_BY_TOKEN[:history]
				redirect_to(cmdb_contract_path(@contract), :notice => rejected_renewal.errors.full_messages.to_sentence) and return unless rejected_renewal.save
			end

			# renewal object should be created first before creating flexifield object. so the params hash is 
			# processed to hold the custom_field attributes at last. Hacky! but works!!
			params[:cmdb_contract_renewal][:cntr_type] = @contract.contract_type
			renewal = @contract.build_renewal(params[:cmdb_contract_renewal])
			renewal.renewal_type = params[:cmdb_contract_renewal][:renewal_type] || RENEWAL_TYPE_TOKEN_OPTIONS[:renewal]
			renewal.history_type = HISTORY_KEYS_BY_TOKEN[:future]
			renewal.status = renewal.approver_id ? STATUS_KEYS_BY_TOKEN[:pending] : STATUS_KEYS_BY_TOKEN[:approved]
			renewal.requester_id = current_user.id
			renewal.start_date = @contract.end_date if renewal.extension?
			if save_contract_attachments && renewal.end_date.present? && renewal.end_date.to_date < Time.zone.now.to_date && renewal.process_approval(STATUS_KEYS_BY_TOKEN[:expired])
				@contract.send_to_esv2_and_central
				redirect_to(cmdb_contract_path(@contract), :notice => "Renewal/Extension expired")
			elsif save_contract_attachments && !renewal.approver_id && renewal.renewal? && renewal.process_approval
				@contract.send_to_esv2_and_central
				redirect_to(cmdb_contract_path(@contract), :notice => (renewal.active? ? t('cmdb.contract.contract_activated'):t('cmdb.contract.contract_renewed')))
			elsif save_contract_attachments && renewal.save
				@contract.send_to_esv2_and_central
				redirect_to(cmdb_contract_path(@contract), :notice => (renewal.approver_id ? ( renewal.extension? ? t('cmdb.contract.extension_pending') : t('cmdb.contract.renewal_pending')) : t('cmdb.contract.contract_extended')) )
			else
				if @contract.errors.any?
					flash_hsh = {:error => @contract.errors.full_messages.to_sentence}
				else
					flash_hsh = {:notice => renewal.errors.full_messages.to_sentence}
				end
				redirect_to(cmdb_contract_path(@contract), :flash => flash_hsh)
			end	
		end
	end

	def save_contract_attachments
		if params[:cloud_file_attachments].present? || @attachments
			@contract.save 
		else
			true
		end
	end

	def reject_comments
		render :partial => "cmdb/contracts/reject_contract"
	end

	def reject_renewal_comments
		@contract = @contract.renewal
		render :partial => "cmdb/contracts/reject_renewal"
	end

	def list_assets
		render :partial => "cmdb/contracts/view_ci"
	end

	def list_activities
		@activities = @contract.activities.includes(:user).order(id: :desc)
		render :partial => "cmdb/contracts/view_activities"
	end

	def list_history
		@history = @contract.renewals.includes([:approver, :requester]).order(id: :desc).all
		@template_fields = @contract.type.contract_renewal_fields
		load_current_and_future
		render :partial => "cmdb/contracts/view_history"
	end

	def attach_ci
		@contract.send_to_esv2_and_central
		render partial: "attach_ci"
  	end

  	def render_dynamic_fields
  		render :partial => "dynamic_fields", :locals => { :type => params[:type_id].to_i }
  	end

  	def detach_item_from_module
      @contract_item.destroy
      @contract.send_to_esv2_and_central
      head :ok
   	end

   	def attach_file
   		if @contract.save
   			redirect_to(cmdb_contract_path(@contract), :notice => t("cmdb.contract.file_attached"))
   		else
   			redirect_to(cmdb_contract_path(@contract), :notice => "Unable to attach file")
   		end
   	end

   	#docusign integration actions starts here
   	def initiate_esign
			contract_docs = build_contract_attachments_s3_hash
			response = @client.init_esign({:recipients => JSON.parse(params["filter_data"]), :return_url => docusign_loader_cmdb_contract_url, :documents => contract_docs, :notes => params["notes"], :subject => @contract.name, :attachments => params["attachment_ids"]})
			if response.is_a?(Hash) && response[:errorCode]
				flash[:error] = "Unable to create envelope with docusign due to error: #{response[:errorCode].split('_').join(' ')}"
				redirect_to cmdb_contract_path(@contract)
			end
			@redirect_url = response
   	end

   	def void_esign
   		@client.void_esign(params[:void_reason])
   		redirect_to(cmdb_contract_path(@contract),:notice => t("cmdb.contract.voided"))
   	end

   	def edit_envelope
   		@redirect_url = @client.edit_envelope(docusign_loader_cmdb_contract_url)
   	end

   	def docusign_loader
		if params["event"].eql?("Send") 
			@docusign_contract.update_attribute('status',Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:pending_esign]) 
			flash[:notice] = t("cmdb.contract.docusign_doc_sent")
		elsif params["event"].eql?("Cancel")
			remove_envelope_mapping
		end
		render body: "<div class='loading-box'></div><script>parent.location.href='#{cmdb_contract_url}\##{ERB::Util.html_escape(params["event"])}';</script>"
	end

	def remove_resource_data
		@resource.destroy
		render :json => true
	end

  def filterable_fields
    respond_to do |format|
      format.js do
        render 'update_filter_fields', formats: [:rjs]
      end
    end
  end

	private

	# convert start and end dates into default format before saving
	def parse_dates
		param = params[:cmdb_contract_renewal] ? params[:cmdb_contract_renewal] : params[:cmdb_contract][:current_data_attributes]
		return if param.nil? # contract expiry interval change - done through update
		param[:start_date] = default_date_format(param[:start_date]) if !api_call? || param[:start_date]
		param[:end_date] = default_date_format(param[:end_date]) if !api_call? || param[:end_date]
	end

	def build_file
		attachment_builder(@contract, @attachments, params[:cloud_file_attachments])
	end

	def redirect_page(redirect_page, flash_msg = nil)
		flash[:notice] = flash_msg if flash_msg
		redirect_to redirect_page
	end

	def scoper
		eval "Cmdb::Contract"
	end

	def contract_type_scoper
		@contract_type = fetch_contract_type( params[:type_id].to_i ) || raise(ActiveRecord::RecordNotFound)
	end

	def fetch_contract_type type_id
		current_account.contract_type_by_id(type_id)
	end

	def contract_scoper
		current_account.cmdb_contracts
	end

	def citype_eval_scoper
		eval "Cmdb::CiType"
	end

	def parse_renewal_item_attributes
		param = params[:cmdb_contract_renewal] ? params[:cmdb_contract_renewal] : params[:cmdb_contract][:current_data_attributes]
		return unless param&.dig(:renewal_items_attributes)
		param[:renewal_items_attributes] = JSON.parse(param[:renewal_items_attributes])
	end

	def validate_renewable_contract
		if @contract.is_renewable? && @contract.end_date && (@action != :extend_contract || @contract.current_data.active?)
			@renewal = @contract.build_renewal
		else
			redirect_to(cmdb_contract_path(@contract))
		end
	end

	def build_contract
		params[:cmdb_contract][:current_data_attributes][:cntr_type] = params[:cmdb_contract][:contract_type]
		@contract = contract_scoper.new(params[:cmdb_contract])
		@contract.current_data.history_type = HISTORY_KEYS_BY_TOKEN[:current]
		@contract.current_data.requester = current_user
	end

	def remove_attachment_params
		@attachments = params[:cmdb_contract]&.delete(:attachments)
	end

	def custom_fields
		@custom_fields ||= @current_account.contract_type_by_id(params[permit_cname][:contract_type].to_i)&.custom_fields || @contract&.type&.custom_fields
	end

	def permit_cname
		submit_for_renewal? ? :cmdb_contract_renewal : :cmdb_contract
	end

	def create?
		@create ||= action_name.eql?('create')
	end

	def submit_for_renewal?
		@submit_for_renewal ||= action_name.eql?('submit_for_renewal')
	end

	def prefill_contract_type
		if params[:contract_type_id]
			@contract.contract_type = params[:contract_type_id]
			@prefill_cntr_type = fetch_contract_type( params[:contract_type_id].to_i )
			@template_fields = @prefill_cntr_type ? @prefill_cntr_type.contract_fields : nil
			if params[:contract_type_id].to_i == TYPE_KEYS_BY_TOKEN[:software]
				@contract.application_id = params[:app_id]
			end
			@contract.vendor_id = params[:vendor_id]
		end
	end

	def set_product_and_vendor
        @product = current_account.itil_products.new
        @vendor = current_account.itil_vendors.new
    end

	def load_contract_items
		if current_account.itam_powered_from_device42?
			reader_class = Contract::InventoryService.new(@contract)
			reader_class.call
			@item_types = reader_class.available_item_types
			@contract_items = reader_class.items
			@records_lookup = reader_class.result[:records_lookup] || {}
		else
			@contract_items = @contract.contract_items.includes(item: :user).all.exclude_archived_ws({ join_table: :item, association_name: 'cmdb_config_items' })
		end
		@total_size = @contract_items.size
	end

	def load_contract_with_renewal
		@contract = contract_scoper.find_by_param(params[:id],current_account, :current_data)
		throw_access_denied unless current_user && current_user.has_contract_permission?(@contract)
	end

	def load_contract
		@contract = contract_scoper.find_by_param(params[:id],current_account)
		throw_access_denied unless current_user && current_user.has_contract_permission?(@contract)
	end

	def load_contract_item
		@contract_item = @contract.contract_items.find_by(id: params[:request_id])
		render_request_error(:item_not_found, 404) unless @contract_item
	end

	def throw_access_denied
		flash[:error] = t("flash.general.access_denied") 
      	respond_to do |format|
         format.html { redirect_to cmdb_contract_filter_default_path('active') }
	        format.json { access_denied }
	        format.js { access_denied }
      	end
	end

	def update_item
		@contract.update(params[:cmdb_contract])
	end

	def load_renewal
		@renewal = @contract.renewal
	end

	def set_selected_tab
		@selected_tab = :contracts
	end

	def load_contract_type_fields
		@template_fields = @contract ? @contract.type.contract_fields : contract_type_scoper.contract_fields
	end

	def get_flash_message obj, renewal=false
		display_attr = renewal ? obj.renewal_type_name : obj.name
		case obj.status
			when STATUS_KEYS_BY_TOKEN[:active] then
			"Contract #{display_attr} has been activated!"
			when STATUS_KEYS_BY_TOKEN[:expired] then
			"Contract #{display_attr} expired!"
			when STATUS_KEYS_BY_TOKEN[:approved] then
			"Contract #{display_attr} has been approved!"
			when STATUS_KEYS_BY_TOKEN[:rejected] then
			"Contract #{display_attr} has been rejected!"
			when STATUS_KEYS_BY_TOKEN[:cancelled] then
			"Contract #{display_attr} has been terminated!"
  		end
  	end

  	def load_current_and_future
  		@current_renewal = @history.detect { |renewal| renewal.future? }
  		@current_contract_data = @history.detect { |renewal| renewal.current? }
  	end

  	def approver_action approve=true
		action_status = approve ? @contract.approve : @contract.reject(params[:cmdb_contract][:comments])
		errors = @contract.current_data.errors.full_messages
		respond_to do |format|
			format.html {
				redirect_page(cmdb_contract_path(@contract), action_status ? get_flash_message(@contract) : errors.to_sentence )
			}
			format.json {
				status_msg = approve ? 'cmdb.contract.contract_approved' : 'cmdb.contract.contract_rejected'
				json = action_status ? {:success => action_status, :message => I18n.t(status_msg) } : { :success => action_status, :errors => errors }
				render :json => json
			}
		end
  	end

  	def render_response(msg,success=false)
		respond_to do |format|
			format.html {
				redirect_to(cmdb_contract_path(@contract), :notice => msg)
			}
			format.json {
				msg_hash = success ? { :success => true, :message => msg } : { :success => false, :errors => msg}
				render :json => msg_hash
			}
		end
	end

	def verify_params
		@attachments = [] unless @contract.attachments_allowed?
		param = params[:cmdb_contract][:current_data_attributes]
		return if param.nil?
		render :json => { :success => false, :errors => I18n.t('cmdb.contract.invalid_date_params') } and return if (params[:cmdb_contract][:contract_type].to_i !=  TYPE_KEYS_BY_TOKEN[:software]) && (param[:start_date] && param[:start_date].blank?) || (param[:end_date] && param[:end_date].blank?)
	end

	def validate_approver
		param = params[:cmdb_contract][:current_data_attributes]
		return if param.nil?
		render :json => { :success => false, :errors => I18n.t('cmdb.contract.invalid_approver_id') } and return if param[:approver_id] and current_account.agents_from_cache.map(&:user_id).exclude?(param[:approver_id].to_i)
	end

  	def verify_dates
  		param = params[:cmdb_contract][:current_data_attributes] || {}
  		render :json => { :success => false, :errors => I18n.t('cmdb.contract.invalid_date_params') } and return if (params[:cmdb_contract][:contract_type].to_i !=  TYPE_KEYS_BY_TOKEN[:software]) && (param[:start_date].blank? || param[:end_date].blank?)
  	end

  	def set_current_data_id
  		params[:cmdb_contract][:current_data_attributes][:id] = @contract.current_data.id
  	end

  #--docusign integration code
  #error to be fixed for false class -- unselected attachments
  def build_contract_attachments_s3_hash
  	docs = []
	attachments_selected = @contract.attachments.find(params["attachment_ids"])
  	attachments_selected.each_with_index do |attachment,index|
  		docs[index] = {
  			remoteUrl: attachment.authenticated_s3_get_url,
  			documentId: index+1,
  			name: attachment.content_file_name
  		} 
  	end
  	docs
  end


  def load_resource_data
  	@installed_app = current_account.installed_app_data(APP_NAMES[:docusign])
		@resource = @installed_app && @installed_app.integrated_resources.where(local_integratable_id: @docusign_contract.id, local_integratable_type: 'Cmdb::ContractRenewal').first
  end

  def remove_envelope_mapping
  	@resource.destroy if @resource
  end

  def initialize_docusign_client
  	@client = Itil::Integrations::DocusignUtil.new({:account => current_account, :contract => @docusign_contract})
  	if @client.instance_variable_get('@error')
  		flash[:error] = t("cmdb.contract.docusign_error", :error => @client.instance_variable_get('@error'))
  		redirect_to cmdb_contract_path(@contract)
  	end
  end

  def load_current_contract
  	@docusign_contract = @contract.renewal || @contract.current_data
  end

  def set_default_fields
    @current_field_values = Contract::ContractConstants.default_filter_fields.each_with_object({}) do |field, hsh|
      hsh[field.to_s] = {}
    end
  end

  def load_contract_sort_fields
    cookies[:contract_filter] = nil
    params[:filter_name] ||= 'all'
    return unless params[:order]
    params[:order] = ORDER_BY_VALUES.include?(params[:order]) ? params[:order] : 'name'
    params[:order_type] = %w(ASC DESC).include?(params[:order_type]) ? params[:order_type] : 'ASC'
    @order_by = params[:order]
    @order_type = params[:order_type]
  end

  def load_contract_filter_fields
  	return if params[:order].present? || params[:page].present? || params[:data_hash].present?
    contract_type = fetch_contract_type(params[:contract_type_id].to_i) unless params[:contract_type_id].nil?
    show_filter_fields(contract_type)
    set_default_fields
  end

  def validate_delete_privilege
  	ids = params[:ids] || (params[:id] ? [params[:id]] : [])
	query = Workspace::PermissibleQuery::DeleteContracts.build(current_user)
	@items = contract_scoper.joins(:current_data).preload(:current_data).where(display_id: ids).where(query)
  	params[:ids] = @items.map(&:display_id)
  	@unprivileged_ids = ids.map { |id| id.to_i } - params[:ids]
  end

	def remove_force_authn_redis_key
		current_user&.remove_force_authn_redis_key(session.id) if current_account.force_authn_for_public_url?
	end

	def check_force_authn_redis_key
		return unless current_account.force_authn_for_public_url?
		val = current_user&.check_force_authn_redis_key(session.id)
		expected_val = "#{Itil::Approval::APPROVALS_PATH_BY_CLASS[@contract.class.name]}#{@contract.display_id}"
		redirect_page(cmdb_contract_path(@contract)) if val != expected_val
	end
  #-- docusign ends here

	def preload_vendors_for_contracts
		vendor_ids = @contracts.filter_map(&:d42_vendor_id).uniq
		return if vendor_ids.empty?

		vendors = Itam::Vendor.filter(filters: { id: vendor_ids })

		@vendors_by_id = vendors.index_by { |vendor| vendor.id.to_i }
	end

	def validate_workspace(module_privilege = :manage_contracts)
		workspace_id = params.dig(:cmdb_contract, :workspace_id) || @contract.workspace_id
		obj = (module_privilege == :view_ci && !Account.current.itam_powered_from_device42? && action == :detach_item_from_module) ? get_asset : @contract
		throw_access_denied unless current_user.privilege?(module_privilege, obj, options: { workspace_id: workspace_id })
	end

	def get_asset
		item_id = Cmdb::ContractItem.find_by(id: params[:request_id]).item_id
		asset = Cmdb::ConfigItem.find_by(id: item_id)
		asset
	end

	def validate_application_access
		application_id = params.dig(:cmdb_contract, :application_id)
		return unless application_id
		user_workspaces_display_ids = User.current.user_workspace_ids(:view_ci)
		application = Cmdb::Application.find_by(id: application_id, workspace_id: user_workspaces_display_ids)
		throw_access_denied unless application
	end
end
