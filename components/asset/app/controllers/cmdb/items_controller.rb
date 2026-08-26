# require 'yajl/json_gem'
class Cmdb::ItemsController < ApplicationController
   include Cmdb::CiTypesHelper
   include Cmdb::CmdbHelper
   include Asset::RelMapHelper
   include Asset::BarcodeUtil
   include CurrencyMethods
   include Asset::Mobile::ConfigItem
   include CloudFilesHelper
   include Asset::CiTypeToAssetType
   include Itil::RedisKeys
   include Itil::OthersRedis
   include Asset::AssetFilter
   include Asset::AssetFilterConcern
   include Catalog::LoanedAssetHelper
   include Project::CommonControllerMethods
   include Asset::AssetPersonalisedColumnsHelper
   include FormatDates
   include FreshmarketerConcern
   include GettingStarted::AccountOnboardingConcern

   helper AutocompleteHelper
   helper WorkspaceHelper

   around_replica_for(actions: %i[index show list], options: { if: :api_call? })
   before_action :redirect_to_advanced_itam, if: -> { web_request? && current_account.itam_powered_from_device42? && current_account.ham_enabled? }
   before_action :validate_params, only: [:create]

   before_action { |c| c.requires_feature :cmdb }
   before_action :load_ticket, only: [:list_ci_items_for_module, :fetch_selected_ci_items, :itil_dialog_search]
   before_action :load_deletable_items, only: [:destroy, :restore, :delete_forever, :clear_trash]
   # since the _itildesk_session is cleared when a browser session is killed, on initial request checking the request format to load cookies
   before_action :load_cookies, only: [:index, :filter_cis], if: -> { :web_request? || request.format.html? }
   before_action :process_filter_params, only: [:filter_cis], :unless => :is_native_mobile?
   before_action :get_cached_filter_data, :handle_unsaved_view, only: [:filter_cis], if: :web_request?
   before_action :load_ci_type_from_params, only: [:filter_cis, :fetch_fields, :configure_export, :populate_fields, :load_filter_options, :update_multiple, :fetch_fields_for_update, :load_bulk_update_form]
   # rubocop:disable Rails/ActionFilter
   before_action :load_cmdb, only: [:show, :view_tab, :detach_item_from_module, :map_view, :relationships, :edit, :update, :associate, :detach_relationship, :update_last_audit_date, :activities, :unlink_change, :unlink_incident, :unlink_cmdb_request, :enable_discovery]
   # rubocop:enable Rails/ActionFilter
   before_action :load_cmdb_items, only: [:update_multiple]
   before_action :permit_params, :sanitize_params, :validate_end_of_life, only: [:create, :update, :update_multiple]
   before_action :validate_workspace_id, only: [:update_multiple, :create, :update]
   before_action :verify_permission, only: [:detach_item_from_module]
   before_action :load_ci_types, only: [:list_ci_items_for_module, :link_relationship, :more_assets, :map_view]
   before_action :load_fields_and_users, only: [:edit, :show]
   before_action :fetch_sub_tree_ci_items, only: [:link_relationship]
   before_action :set_product_and_vendor, only: [:new, :edit]
   before_action :set_hardware, only:[:edit, :fetch_fields, :show]
   before_action :set_selected_tab
   before_action :select_currency, only: [:show, :view_tab, :edit, :fetch_fields, :new]
   before_action :check_account_state, except: [:show, :index, :filter_cis, :destroy, :list]
   before_action :load_relationship_types, only: [:map_view, :quick_associate_dialog, :more_assets]
   before_action :get_ci_items, only: [:itil_dialog_search, :fetch_ci_items_data, :list_ci_items_for_module]
   before_action :load_filter_object, :load_cached_asset_filter, :load_asset_filter, :load_personalisation, only: [:filter_cis], unless: :is_native_mobile?
   before_action :set_asset_data, only: [:filter_cis], if: :web_request?
   
   before_action :set_native_mobile, only: [:create, :update, :show, :filter_cis, :fetch_autocomplete_users,
                                                  :fetch_fields, :itil_dialog_search, :fetch_selected_ci_items, :detach_item_from_module]
   before_action :trim_attributes, only: [:create, :update]
   before_action :validate_list, only: :list
   before_action :validate_associate, only: :associate
   before_action :whitelist_type, only: :load_detach
   before_action :sanitize_module_id, only: [:unlink_cmdb_request, :unlink_incident, :unlink_change]
   before_action :validate_active_asset, only: [:edit, :update]
   after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

   ASSET_FIELDS = [ :id, :name, :description, :ci_type_id, :impact, :created_at, :updated_at,
    :user_id, :department_id, :assigned_on, :agent_id, :display_id, :location_id, :depreciation_id,
    :salvage, :usage_type, :asset_tag, :end_of_life].freeze

   def index
      respond_to do |format|
         format.json {
             config_items = current_account.config_items.permissible(current_user).active.includes([:cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field,:cmdb_ci_level_3_field, :cmdb_ci_level_4_field, :ci_type, :user, :department, :agent, :location]).
                              paginate(:page => params[:page], :per_page => (params[:per_page].blank? || params[:per_page].to_i > 50) ? 50 : params[:per_page], :total_entries => 50) # total entries params added to avoid count query as we are not using this count in header
             config_items_array = construct_json_array(config_items)
             OpenTelemetry.tracer_provider.tracer.in_span("Custom/AssetIndex/rendering_json") do
               render :json => JSON.generate(config_items_array)
             end
         }
         format.html {
            @current_view = @cookie_data.try(:[], :filter_name)
            @ci_types = convert_to_tree(ci_scoper.visible.arrange(:order => :ref_id)).to_json
            @import_running = current_account.config_items_import ? true : false
            show_filter_options
            set_default_filters
            
            if is_assumed_user? || @current_view.nil?
              reset_asset_data
              @current_view = "all_assets".freeze
            end
         }
      end
   end

   def validate_end_of_life
    return if params[:cmdb_config_item][:end_of_life].nil?
    params[:cmdb_config_item][:end_of_life] = default_date_format(params[:cmdb_config_item][:end_of_life])
  end

  def validate_workspace_id
    # TODO: handled only for create case in single and multi ws mode, need to be handled for update_multiple endpoint
    return if [:update, :update_multiple].include?(@action) && !params[:cmdb_config_item].key?(:workspace_id)
    workspace_id = Workspace.single_workspace_mode ? Workspace::PRIMARY_WORKSPACE_DISPLAY_ID : params.dig(:cmdb_config_item, :workspace_id)
    return if User.current.privileged_workspaces_cache(:manage_ci).include?(workspace_id.to_i)
    @failed_items = []
    @update_failed_msg = t('cmdb.import.errors.invalid_workspace')
    render_update_multiple_response
  end

   def validate_params
     #  Check if cmdb_config_item key is not present OR if present then it is empty then invalid
     return if params[:cmdb_config_item].present?
     error_message = { errors: { message: 'Item JSON can not be empty' } }
     respond_to do |format|
       format.html do
         flash[:warning] = 'Item JSON can not be empty'
         redirect_back
       end
       format.json { render json: error_message, status: :bad_request }
       format.xml { render xml: error_message.to_xml , status: :bad_request }
     end
   end

   def new
      @config_item = scoper.new
      @config_item.name = params[:name]
      @config_item.ci_type_id = params[:ci_type_id]
      @config_item.location_id = params[:location_id]
   end

   def destroy
      err, unprivileged_items = [], []
      if @unprivileged_ids.present?
        scoper.find_all_by_param(@unprivileged_ids).find_each do |unpriv_item|
          unprivileged_items << unpriv_item.name.camelize
        end
      end
      @items.each do |item|
        err << item.name.camelize unless item.update(deleted: true)
      end
      if err.empty? && unprivileged_items.empty?
          respond_to do |format|
            format.json { render json: { success: true }.to_json }
            format.html { redirect_to(cookies[:cmdb_redirect_to_cloud]&.eql?(params[:id]) ? '/a/cloud-assets' : cmdb_items_path) }
          end
      else
          respond_to do |format|
            notice_txt = ''
            notice_txt = t(ci_type_to_asset_type("cmdb.items.delete_error"), items: err.join(",")) if err.present?
            notice_txt += t(ci_type_to_asset_type("cmdb.items.unprivileged_delete_error")) if unprivileged_items.present?
            format.json { render json: { success: false, message: notice_txt, err_count: err.size + unprivileged_items.size }.to_json }
            format.html do
              path = params[:ids].present? ? cmdb_items_path : cmdb_item_path(@items.first)
              redirect_to(path,:notice => notice_txt) 
            end
          end
      end
   end

   def create
      respond_to do |format|
         format.html { 
            @config_item = scoper.new(params[:cmdb_config_item])
            associate_attachments(@config_item, params)
            build_ci_attachments 
            assign_other_ci_fields     
            if @config_item.save
              redirect_path = (!installed_machine_id.blank?) ? cmdb_item_path(current_account.config_items.find_by(id: installed_machine_id), anchor: 'software') : cmdb_item_path(@config_item)
              redirect_to(redirect_path, :notice => t("cmdb.items.created", :ci_name => @config_item.name.camelize)) 
           else
              flash[:error] = @config_item.errors.full_messages.join("<br />").html_safe
              reload_form(:new)
           end
            }
         format.json { api_format_ci(:create) }
         format.nmobile { api_format_ci(:create) }
      end
   end

   def edit
      load_citype_products(@config_item.ci_type.root)
   end

   def validate_active_asset
      return if @config_item.is_active?
      respond_to do |format|
        format.html do
          flash[:error] = t("flash.general.access_denied")
          redirect_to cmdb_items_path
        end
        format.json do
          render json: { success: false, message: t("validation.inactive_asset") }.to_json
        end
      end
   end

   def update
      associate_attachments(@config_item, params)
      build_ci_attachments 
      respond_to do |format|
         format.html{
            if @config_item.update(params[:cmdb_config_item])
              redirect_to(cmdb_item_path(@config_item), :notice => t("cmdb.items.updated", :ci_name => @config_item.name.to_str.camelize))
            else
              flash[:error] = @config_item.errors.full_messages.join("<br />").html_safe
              reload_form(:edit)
            end
         }
         format.json{ 
          if params[:asset_quick_assign]
            # slicing params which can be set while quick assining asset to a user
            update_fields = params[:cmdb_config_item].slice(:user_id, :department_id, :assigned_on)
            if (field_vals = params[:cmdb_config_item][:level_field_attributes])
              update_fields.merge!(:level_field_attributes => field_vals.slice("asset_state_#{Cmdb::CiType.hardware.id}"))
            end
            @config_item.attributes = update_fields
            render json: { success: @config_item.save(validate: false)} and return
          elsif params[:move_to]
            update_fields = params[:cmdb_config_item].slice(:workspace_id, :group_id, :agent_id)
            is_updated = @config_item.update(update_fields)
            render json: { success: is_updated }
          else
            api_format_ci(:update) 
          end
          }
         format.nmobile{ api_format_ci(:update)}
         end         
   end

  def update_multiple
    begin
      @failed_items, @success_items = [], []
      agt_grp_validity = nil
      grp_id_param = params.dig(:cmdb_config_item, :group_id)
      agt_id_param = params.dig(:cmdb_config_item, :agent_id)
      raise ArgumentError if @cmdb_config_item_ids.blank?
      if @unprivileged_ids.present?
        scoper.find_all_by_param(@unprivileged_ids).find_each do |unpriv_item|
          @failed_items << unpriv_item
          unpriv_item.errors.add(:base, I18n.t("js_translations.error_heading.unprivileged_tickets"))
        end
      end
      if grp_id_param || agt_id_param
        agt_grp_params_avl = [:agent_id, :group_id].all? {|ag_grp_key| params[:cmdb_config_item].key? ag_grp_key}
        agt_grp_validity = valid_agent_group_combination?(agt_id_param, grp_id_param, agt_grp_validity) if agt_grp_params_avl
      end
      @items.each do |item|
        if grp_id_param || agt_id_param
          grp_id_param = item.group_id unless params[:cmdb_config_item].key?(:group_id)
          agt_id_param = item.agent_id unless params[:cmdb_config_item].key?(:agent_id)
          if grp_id_param.present? && agt_id_param.present? && !valid_agent_group_combination?(agt_id_param, grp_id_param, agt_grp_validity)
            # validate only once using agt_grp_validity, instead of per each item, if both group_id and agent_id are present in params
            # initialised agt_grp_validity to nil and verifying for true/false only
            # as we are using exists? in validation the o/p is bound to be either true or false only
            @failed_items << item
            item.errors.add(:base, I18n.t("js_translations.error_heading.invalid_agent_group_items"))
            next
          end
        end
        item.update(params[:cmdb_config_item]) ? (@success_items << item) : (@failed_items << item)
      end
    rescue ArgumentError
      @update_failed_msg = t("cmdb.items.bulk_update.parameters_error")
    end
    render_update_multiple_response
   end

   def show
      respond_to do |format|
         format.json { render json: @config_item.to_json() }
         format.nmobile {                      
            render :json => @config_item.to_json()
        }
         format.html {
            @ci_type = @config_item.ci_type
            @departments = current_account.departments
            @barcode_response = generate_barcode(@config_item.asset_tag)
          }
      end
   end

   def restore
      result = true
      unprivileged_items = []
      if @unprivileged_ids.present?
        scoper.find_all_by_param(@unprivileged_ids).find_each do |unpriv_item|
          unprivileged_items << unpriv_item.name.camelize
        end
      end
      @items.each do |item|
        item.deleted = item.disabled = false
        unless item.save
          result = false
          break
        end
      end
      if result && unprivileged_items.blank?
        respond_to do |result|
          result.json { render :json => { :success => true }.to_json }
          result.html{ redirect_to(cmdb_item_path(@items.first), :notice => t(ci_type_to_asset_type("cmdb.items.count_restored"),:items_count => @items.size.to_s))}
        end
      else
        respond_to do |format|
          notice_txt = ''
          notice_txt = t("cmdb.items.limit_reached") unless result
          notice_txt += t(ci_type_to_asset_type("cmdb.items.unprivileged_restore_error")) if unprivileged_items.present?
          format.json { render json: { success: false, message: notice_txt }.to_json }
          format.html { redirect_to(cmdb_item_path(@items.first), notice: notice_txt ) }
        end
      end
   end

   def enable_discovery
      @config_item.is_discovery_enabled = true
      respond_to do |format|
        format.json do
          if @config_item.save
            render json: { success: true, message: t(ci_type_to_asset_type('cmdb.asset_discovery.enable_discovery_success_msg')) }.to_json
          else
            render json: { success: false, message: @config_item.errors.full_messages.join("<br />") }.to_json
          end
        end
      end
   end

   def request_callback
     SubscriptionNotifier.send_asset_pricing_query(Account.current, User.current).deliver_custom
     render json: { success: true }.to_json
   end

   def delete_forever
      unless @items.empty?
        ids = @items.map(&:id)
        ActiveRecord::Base.execute("update cmdb_config_items set trashed = 1 where id  in (?) and account_id=? and (deleted = 1 or disabled = 1)",
        ids, current_account.id)
        SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, { asset_ids: ids })
      end
      respond_to do |result|
         result.json { render :json => { :success => true }.to_json }
         result.html{
            redirect_to(cookies[:cmdb_redirect_to_cloud]&.eql?(params[:id]) ? '/a/cloud-assets' : cmdb_items_path,
            :notice => t(ci_type_to_asset_type("cmdb.items.count_destroyed"),:items_count => @items.size.to_s))}
      end
   end

  def clear_trash
    permissible_asset_ids = current_account.config_items.permissible(current_user).ids
    sql_query = ActiveRecord::Base.sanitize_sql_array([
    'UPDATE cmdb_config_items SET trashed = 1 WHERE account_id = ? AND (deleted = 1 OR disabled = 1) AND id IN (?)',
    current_account.id, permissible_asset_ids
    ])
    ActiveRecord::Base.connection.execute(sql_query)
    SidekiqWorker.enqueue(Asset::DestroyCmdbConfigItems, {})
    respond_to do |result|
      result.json { render json: { success: true }.to_json }
    end
  end

  def itil_dialog_search
    load_relationship_types unless params[:asset_quick_assign]
    partial_name = "fetch_selected_ci_items"
    if params[:fullscreen]#Revisit map view 2.0
      load_ci_type_from_params
      requester = current_account.users.find_by(id: params[:requester_id]) if params[:requester_id].present?
      if params[:sSearch].blank?                  
        @items = requester.present? ? requester.config_items.permissible(current_user).active.includes(:ci_type, :user).paginate(:page => params[:page] , :per_page => 30) : fetch_sub_tree_ci_items
      else
        @items = requester.present? ? (Cmdb::ConfigItem.search_ci(current_account,nil,nil,get_search_data_hash,true,requester.id)) :
                                      (Cmdb::ConfigItem.search_ci(current_account, @ci_type, nil, get_search_data_hash, true))
      end
      partial_name = "fullscreen_fetch_selected_ci_items"
    end
    respond_to do |format|

      format.any(:html,:js) {
        render :partial => partial_name
      }
      format.nmobile {
       render :json => { :results => @items.map{|item|  item.to_mob_json_search()["config_item"]} }
      }
      format.json {
        render json: { results: @items.map { |item|  item.base_info["config_item"] }} and return if params[:autocomplete]
        render json: { results: @items.map { |item|  item.to_asset_quick_assign_search()["config_item"] }} and return if params[:asset_quick_assign]
        render json: { results: @items.map { |item|  item.to_ecp_json_search()["config_item"] }}
      }
    end    
  end

  def get_search_data_hash
     {:sSearch => params[:sSearch] ,:iSortCol_0 =>  es_index_vs_colname(params[:iSortCol_0]) , 
        :sSortDir_0 => params[:sSortDir_0], :search_trash => params[:trash] ? true : false,:usage_type => params[:usage_type].to_i} 
  end

   def filter_cis
      if params[:filter_params]
        page = params[:filter_params][:page]
      else
        params[:iDisplayLength] = params[:iDisplayLength].to_i.zero? ? 1 : params[:iDisplayLength]
        page = ((params[:iDisplayStart].to_i/params[:iDisplayLength].to_i) + 1)
      end
      if params[:sSearch].blank?
        items = current_account.config_items.permissible(current_user).filter_records(params: params[:filter_params], filter: 'Cmdb::Filters::CustomAssetFilter')
      else
        items = Cmdb::ConfigItem.search_ci(current_account,@ci_type,page,get_search_params)
      end
      config_items = build_assets_datatable_array items, current_account, @selected_fields, params[:sSearch].present?
      config_items << items.total_entries if items.respond_to?(:total_entries) &&  !items.total_entries.zero?
      @all_cis = config_items.flatten
      total_entries = @all_cis.pop || 0
      respond_to do |format|
        format.nmobile {
          render :json => @all_cis.to_json({}) 
        }
        format.json {
          render :json => { :iTotalRecords => total_entries, :iTotalDisplayRecords => total_entries, :sEcho => params[:sEcho].to_i, :aaData => @all_cis }.to_json
        }
      end
   end

   def load_filter_options
      respond_to do |format|
        format.js do
          set_default_filters
          show_filter_options(@ci_type)
          if params[:unsaved].present?
            get_cached_filter_data
            if @cached_filter_data.present?
              @asset_filter = current_account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME)
              @asset_filter = @asset_filter.deserialize_from_params(@cached_filter_data)
              @current_field_values.merge!(@asset_filter.query_hash.map{|i|{ i[:condition] => { "operator" => i[:operator], "value" => ( i[:value].is_a?(Proc) ? i[:value].call : i[:value] )} }}.inject({}){|h, e|h.merge! e})
            else
              set_filter_from_params
            end
          else
            set_filter_from_params            
          end
          render :partial => "update_filter_options"
        end
      end
   end

  def installed_machines_for_search
    respond_to do |format|
      format.json do
        type_computer = get_ci_type_from_cache(Cmdb::CmdbConstants::CI_TYPES[:computer])
        inst_mach = Cmdb::ConfigItem.search_ci(current_account,type_computer,nil,get_search_data_hash,true)
        render :json => { :results => inst_mach.map{|m| { id: m.id, text: m.name } } }
      end
    end
  end

   def fetch_fields
      respond_to do |format|
         format.js do
            ci = scoper.permissible(current_user).find_by_param(params[:id], current_account)
            @config_item = ci if (ci && ci.roots_ref_id == @ci_type.root.ref_id)
            @field_array = @ci_type.get_path_fields
            load_citype_products(@ci_type.root)
         end
          format.nmobile do 
            ci_type_fields = @ci_type.path_field_objs       
            json = "["
            sep=""
            options={}
            ci_type_fields.each { |ci_type_field|              
              json << sep << ci_type_field.to_mob_json(:ci_type=>@ci_type)
              sep=","
            }
            render :json => json << "]" 
          end
      end
   end

  def fetch_fields_for_update
    @root_changed = (params[:ci_type_changed][:old].blank? || current_account.ci_types.select('id', 'ancestry').where("id in (?)",params[:ci_type_changed].values).map(&:root_id).uniq.size > 1) if params[:ci_type_changed].present?
    populate_field_array
    @bulk_update_form = true
    respond_to do |format|
      format.js do
        render 'fetch_fields_for_update'
      end
    end
  end

  def load_bulk_update_form
    populate_field_array if @ci_type
    @bulk_update_form = true
    render :partial => "bulk_update_form"
  end

   def load_citype_products(citype)
      @products_list = citype.get_product_list
   end

   def autocomplete
     items = current_account.config_items.active.where(["name like ? ", "%#{params[:q]}%"]).limit(30)
     r = {:results => items.map {|i| {:id => i.id, :name => (i.name << (" - <#{t('cmdb.modules.used_by')} : #{i.user.name}>" if i.user).to_s.html_safe)} }}

     respond_to do |format|
         format.json {render :json => r.to_json}
     end
   end

  def fetch_autocomplete_users
      criteria = "(users.name like ? or user_emails.email like ?) %s " % (params[:dept_id].blank? ? "" :
         "and itil_department_users.department_id = ?"), "%#{params[:v]}%", "%#{params[:v]}%"
      criteria << params[:dept_id] unless params[:dept_id].blank?
      options = { select: "users.name, users.id, user_emails.email, users.#{User.last_name}, users.phone, users.mobile, users.deleted, users.delta", limit: 1000, conditions: criteria }
      options[:joins] = "INNER JOIN user_emails on users.id = user_emails.user_id and users.account_id = user_emails.account_id"
      options[:joins] += " INNER JOIN itil_department_users on itil_department_users.user_id = users.id and itil_department_users.account_id = users.account_id" unless params[:dept_id].blank?
      items = current_account.users.joins(options[:joins]).select(options[:select]).where(options[:conditions]).limit(options[:limit])
       
      r = {:results => items.map {|i| {:details => i.name_details, :user_id => i.id, :value => i.name}}}
      # r[:results].push({:id => current_account.kbase_email, :value => ""}) if params[:v] =~ /(kb[ase]?.*)/
      respond_to do |format|
         format.json { render :json => r.to_json }
         format.nmobile { render :json => r.to_json }
      end
   end

   def link_relationship
    render :json => {:success => true, :content => render_to_string(:partial => "link_relationship", :locals => {:relationship_id => params[:relationship_id],
                                          :relationship_type => params[:relationship]})}
   end

   def list_ci_items_for_module  #listing all ci & its descended items in itil_modules
    unless @ticket #&& @ticket.loaner_service_request?
      @ci_types.insert(0, "<option  value='ticket_requester_id' user_id=#{@requester.id} selected='selected' class='requester_separator' >#{@requester.name}'s #{t(ci_type_to_asset_type('user.cis'))}</option>".html_safe) if @requester
    end
    @ci_types.insert(0, "<option  value='' #{ "class='requester_separator'" unless @requester} >#{t(ci_type_to_asset_type("cmdb.items.list.title"))}</option>".html_safe) unless impacted_service?
    render :json => {:success => true, :content => render_to_string(:partial => "itil/shared/list_ci_items_for_module")}
   end

   def fetch_selected_ci_items 
      if params[:option] # params[:option] can be either 'requesters', 'agents', 'departments' or 'application'
        module_association = (Asset::RelationshipConstants::MODULES_WITH_ALT_ASSOCIATION_NAME[params[:option].pluralize.to_sym] || params[:option])
        partial_name, option = 'list_user_or_departments', RailsFullSanitizer.sanitize(params[:option])
        if params[:fullscreen]
          Rails.logger.info('fetch_selected_ci_items is triggred with fullscreen parameter true')
          scp = current_account.safe_send(module_association)
          scp = scp.permissible(current_user) if module_association == 'cmdb_applications'
          @items = scp.where(software_filter_condition) if FETCH_SELECTED_CI_ITEMS_PARAMS_OPTIONS.include?(option)
          partial_name = 'fullscreen_list_user_or_departments'
          load_relationship_types
        end
        render partial: partial_name, locals: {selected_param: option}
      elsif params[:fullscreen]#Revisit map view 2.0
         if params[:requester_id] ## this case never happens ##
            requester = current_account.users.find_by(id: params[:requester_id])
            @items = requester ? requester.config_items.active.includes([:ci_type, :user]).to_a : []
         else
            fetch_sub_tree_cis
         end
        load_relationship_types
        render :partial => "fullscreen_ci_data_table"
      else
          get_ci_items
          respond_to do |format|
            format.html { 
              if params[:fulfill_sr]
                render :partial => "catalog/request_items/fulfil_items_table", :locals => {:requested_item => @requested_item, :items => @items}
              else
                render :partial => "itil/shared/ci_data_table"
              end
            }
            format.nmobile {
              render :json => { :results => @items.map{|item|  item.to_mob_json_search()["config_item"]} } 
            }
            format.json {
              render :json => {:success => true, :content => render_to_string(:partial => "catalog/request_items/fulfil_items", :formats => [:html], :locals => {:requested_item => @requested_item ,:items => @items})}
            }
          end         
      end
   end

   def fetch_ci_items_data  
    if params[:relationshipList]
      render :partial => "ci_relationship_item_row", :locals => {:items => @items}
    else
      render :partial => "cmdb/items/fetch_selected_ci_items", :locals => {:items => @items}
    end
   end

   def get_ci_items
    return if params[:fullscreen]
    load_selected_ci_type
    if params[:fulfill_sr]
      get_assets_to_fulfill_sr
      load_requested_item
    elsif @ticket
      fetch_loaner_items
    else
      load_requester
      if params[:sSearch].blank?    
        if @requester
          if params[:usage_type]
            @items = @requester.config_items.permissible(current_user).active.permanent.includes([:ci_type, :user]).paginate(page: params[:page] , per_page: 30)
          else
            @items = @requester.config_items.permissible(current_user).active.includes([:ci_type, :user]).paginate(page: params[:page] , per_page: 30)
          end
        else
          fetch_sub_tree_ci_items
        end
      else
        #ES type should be sent  
        search_params = get_search_data_hash
        associations = []
        if params[:asset_quick_assign]
          user = User.find_by(id: params[:user_id])
          search_params = search_params.merge({ ids_to_exclude: user.config_items.pluck(:display_id)})
          associations = [:department, :user, :agent]
        end
        # TO-DO: for autocomplete search (i.e params[:autocomplete].present?), dialog_search also not required. but if not given as true it loads
        # unnecessary associations. so for now going with true. need to optimize that for autocomplete.
        @items = @requester.present? ? (Cmdb::ConfigItem.search_ci(current_account,nil,params[:page],search_params,true,@requester.id,30)) : (Cmdb::ConfigItem.search_ci(current_account,@ci_type,params[:page],search_params,true,nil, 30, associations))
      end
    end
  end

  def get_assets_to_fulfill_sr
    ids_to_exclude = []
    if params["sSearch"].present?
      search_params = get_search_data_hash
      if @ci_type.is_hardware?
        @ci_type = Cmdb::CiType.hardware
        ids_to_exclude = @ticket.config_items.where(roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).pluck(:display_id)
      else
        @ci_type = Cmdb::CiType.consumable
        ids_to_exclude = current_account.config_items.joins(:cmdb_ci_level_0_field).where("cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.quantity_field.to_s} = ? and cmdb_config_items.roots_ref_id = ?", 0, Cmdb::CmdbConstants::CI_TYPES[:consumable]).pluck(:display_id)
      end
      search_params.merge!({ ids_to_exclude: ids_to_exclude })
      @items = Cmdb::ConfigItem.search_ci(current_account, @ci_type, params[:page] || 1, search_params, false, nil, params[:per_page] || 30, [:department, :location])
    else

    conditions = ActiveRecord::Base.send(:sanitize_sql_array, [" cmdb_config_items.ci_type_id in (?) ", @ci_type.visible_subtree_ids])
    if @ci_type.is_consumable?
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.quantity_field.to_s} > 0 "])
    else
      ids_to_exclude = @ticket.config_items.where(roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).ids
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.asset_state_field.to_s} = ? ", Cmdb::CmdbHelper::IN_STOCK])
    end
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ? ", params[:product_id]]) if params[:product_id]
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.id not in (?)", ids_to_exclude]) unless ids_to_exclude.empty?

    selects = " cmdb_config_items.id, cmdb_config_items.display_id, cmdb_config_items.name, asset_tag, department_id, location_id, cmdb_config_items.roots_ref_id"

      @items = current_account.config_items.permissible(current_user).active
              .joins(:cmdb_ci_level_0_field).where(conditions)
              .select(selects).preload(:department, :location)
              .paginate(page: params[:page] || 1, per_page: params[:per_page] || 30)
    end
  end

   def detach_item_from_module
     @cmdb_request.impact_analysis = true
    if @cmdb_request.destroy
      respond_to do |format|        
        format.js { head :ok }
        format.nmobile { render :json => {:success => true} }
      end
    else
      respond_to do |format|        
        format.js { head :ok }
        format.nmobile { render :json => {:success => false} }
      end
    end
   end

  def associate
    begin
      response = associate_relation params[:type], 'ci_type'
      respond_to do |format|
        format.any(:html, :js) do
          get_items('relationships')
          render partial: 'associated', locals: { showList: 'false', response: response }
        end
        format.json do
          result = response[:success] ? @config_item.relationships.as_json : { errors: response[:error_msgs].as_json }
          render json: result
        end
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      respond_to do |format|
        format.json { render json: { errors: e.message } }
      end
    end
  end

  def detach_relationship
    begin
      @ci_relation = relationship_scoper.find(params[:relationship_id])
      if @ci_relation && @ci_relation.destroy
        respond_to do |format|
          format.any(:html, :js) do
            get_items("relationships")
            render partial: "associated", locals: { showList: "false" }
          end
          format.json do
            render json: :deleted
          end
        end
      end
    rescue ActiveRecord::RecordNotFound => e
      NewRelic::Agent.notice_error(e) 
      respond_to do |format|
        format.json { render json: { errors: "Couldn't find Relationship with id = #{params[:relationship_id]}" } }
      end
    end
  end

  def relationships
    respond_to do |format|
      format.json do
        render json: { relationships: @config_item.relationships.as_json }
      end
    end
  end

  def list
    result = current_account.config_items.permissible(current_user).preload([:cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, 
      :cmdb_ci_level_3_field, :cmdb_ci_level_4_field, :ci_type, :user, :department, :agent, :location])
      .paginate(page: params[:page], per_page: [params.fetch(:per_page, 25).to_i, 25].min, :total_entries => 50)
      .send("search_active_assets_by_#{params[:field]}", params[:q])
      #params[:field] is validated as part of validate_list method. Dangerous send is a false positive here.
    respond_to do |format|
      format.json do
        render json: JSON.generate({config_items: construct_json_array(result)})
      end
    end
  end

  # Mobile Team need a new end point to update Last Audit Date, they can't achieve this with asset update end point.
  # Asset update endpoint will check for mandatory fields validation
  def update_last_audit_date
    result = check_and_update_audit_date?(@config_item)
    respond_to do |format|
      format.nmobile { render json: { success: result } }
      format.json { render json: { success: result } }
    end
  end

  def check_and_update_audit_date?(config_item)
    if config_item.present? && current_user.privilege?(:manage_ci, config_item) && config_item.hardware?
      config_item.level_field_attributes = {"last_audit_date_#{Cmdb::CiType.hardware.id}": Time.zone.now.beginning_of_minute}.with_indifferent_access
      return config_item.save!(validate: false)
    end
    return false
  end

   def view_tab
      get_items(params[:type])
      partial_name = "view_#{params[:type]}"
      if params[:type] == "relationships"
          render :partial => partial_name, locals: {:showList => params[:showList]}
      else
         render :partial => partial_name
      end      
   end

  def activities
    get_items(params[:type])
    respond_to do |format|
      format.any(:html, :js) do
        render partial: "cmdb/items/view_activity_items"
      end
    end
  end

  def load_detach
    render partial: "itil/shared/detach_module", locals: { destination: destination_path(params[:type]), item: get_item(params[:type]) }
  end

  def whitelist_type
    type = params[:type]
    raise ArgumentError unless Cmdb::CmdbConstants::ALLOWED_TYPES_FOR_DETACH.include?(type) # we need to allow more entities if we are enabling dissociate for other entities
  end

  def sanitize_module_id
    params[:module_id] = RailsFullSanitizer.sanitize(params[:module_id])
  end

  def unlink_change
    access_denied and return unless current_user.privilege?(:view_changes)
    @config_item.asset_requests.where(requestable_type: 'Itil::Change', requestable_id: params[:module_id]).each(&:destroy!) if params[:module_id]
    redirect_to "/cmdb/items/#{params[:id]}#requests"
  end

  def unlink_incident
    @config_item.tickets.destroy(params[:module_id]) if params[:module_id]
    redirect_to "/cmdb/items/#{params[:id]}#requests"
  end

  def unlink_cmdb_request
    begin
      if params[:module_id]
        service_request_id = current_account.requested_catalog_items.where(service_request_id: params[:module_id]).ids
        @config_item.cmdb_requests.find_by(requestable_id: service_request_id).destroy!
      end
      redirect_to "/cmdb/items/#{params[:id]}#requests"
    rescue Exception
      render_request_error(:opertion_failure, 500)
    end
  end

    protected

      def scoper
        eval "Cmdb::ConfigItem"
      end

      def ci_scoper
        current_account.ci_types
      end

      def relationship_scoper
        current_account.ci_relationships.where("(secondary_id = #{@config_item.id} AND secondary_type = 'Cmdb::ConfigItem') OR (primary_id = #{@config_item.id} AND primary_type = 'Cmdb::ConfigItem')")
      end

    private

      def redirect_to_advanced_itam
        redirect_to ItamPathHelper::D42_ITAM_URL_MAP[:device][:url], allow_other_host: false
      end

      def load_cmdb
        @config_item = @item = scoper.find_by_param(params[:id],current_account)
        raise(ActiveRecord::RecordNotFound) if @config_item.nil? || @config_item&.workspace&.archived?
        unless current_user && current_user.has_asset_permission?(@config_item) && !@config_item.trashed
          flash[:error] = t("flash.general.access_denied") 
          respond_to do |format|
            format.html { redirect_to cmdb_items_path }
            format.json { access_denied }
            format.js { render :success => false }
          end
        end
      end

      def verify_permission
        @cmdb_request = impacted_service? ? @config_item.cmdb_impacted_service_requests.find_by(id: params[:request_id]) : @config_item.cmdb_requests.find_by(id: params[:request_id])

        if @cmdb_request.requestable_type.eql?("Project")
          @project = retrieve_project(@cmdb_request.requestable_id)
          if no_edit_priv
            flash[:error] = I18n.t(:'project.owner_no_priv')
            respond_to do |format|        
              format.js { head :ok }
              format.nmobile { render :json => {:error => I18n.t(:'project.owner_no_priv')}, :status => :forbidden}
            end
          end
        end
      end

      def load_deletable_items
        ids = (params[:ids] || [params[:id]]).map(&:to_i)
        load_items_with_privilege(ids, :delete_ci)
      end

      def load_items_with_privilege(ids, privilege = :manage_ci)
        @items = current_account.config_items.permissible(current_user, privilege).where(["cmdb_config_items.display_id IN (?)", ids])
        @unprivileged_ids = ids - @items.map(&:display_id)
      end

      def load_fields_and_users
        @field_array = @config_item.ci_type_path_fields
        @users = @config_item.department ? @config_item.department.users : current_account.users
      end

      def set_selected_tab
        @selected_tab = is_assets_enabled? ? :inventory : :assets
      end

      def load_ci_types
        if @ticket   #check in case of inc to lsr     
          ci_type_id = @ticket.get_requested_loaner_item.item.ci_type_id
          if ci_type_id 
            @ci_types = get_select_options(ci_scoper.where(id: ci_type_id),ci_type_id)
            return
          end
        end
        @hardware_ci_type = (hw = current_account.ci_types.hardware).disabled ? Cmdb::CiType.find_from_cache(:all).first : hw #selecting first visible ci type unless hardware
        hardware_id = @hardware_ci_type.id unless @action == :list_ci_items_for_module || @action == :link_relationship
        if @ticket
          ci_type_scoper = @hardware_ci_type.subtree.visible
        else
          ci_type_scoper = impacted_service? ? ci_scoper.services.subtree.visible : ci_scoper.visible
        end
        @ci_types = get_select_options(ci_type_scoper, hardware_id)
      end

      def fetch_sub_tree_ci_items
        if (params[:ci_type] && params[:ci_type].blank?) || (@action == :list_ci_items_for_module && !impacted_service?) || @action == :link_relationship
          if params[:usage_type]
            @items = current_account.config_items.permissible(current_user).active.permanent.order(:id).paginate(page: params[:page] , per_page: 30)
          else
            @items = current_account.config_items.permissible(current_user).active.order(:id).paginate(page: params[:page] , per_page: 30)
          end
        else
          ci_type = @ci_type || @hardware_ci_type || ((hw = current_account.ci_types.hardware).disabled ? Cmdb::CiType.find_from_cache(:all).first : hw)
          @items = ci_type.fetch_subtree_ci_items_per_page(params[:page],30,nil,params[:usage_type])
        end
      end

      def set_product_and_vendor
        @product = current_account.itil_products.new
        @vendor = current_account.itil_vendors.new
      end

      def get_items(tab_type)
        case tab_type.to_sym
          when :components
             @components = @config_item.cmdb_components
          when :relationships
             load_relationship_types
             get_all_children   
          when :activities
            @activities = Cmdb::AssetActivities.new(@config_item, params).load_activities
          when :requests
            load_requests @config_item
          when :purchase_orders
            @purchase_orders = @config_item.purchase_orders.exclude_archived_ws
          when :expenses
             @expenses = @config_item.cmdb_expenses
          when :contracts
            @contracts = current_user.privilege?(:view_contracts) ? @config_item.active_contracts : []
          when :virtual_machines
            @virtual_machines = @config_item.cmdb_virtual_machine.data_set unless @config_item.cmdb_virtual_machine.blank?
        end
      end

      def set_hardware
        @ref_id = (@ci_type ? @ci_type.root.ref_id : @config_item.roots_ref_id)
        @is_hardware = (@ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware])
      end

      def assign_other_ci_fields
        @config_item.author = current_user
      end

      def installed_machine_id
        params[:cmdb_config_item][:level_field_attributes]["installed_machine_#{current_account.ci_types.find_by(ref_id: @config_item.roots_ref_id).id}"] if params[:cmdb_config_item][:level_field_attributes]
      end

      def api_format_ci(action)
        begin
          api_validation = Asset::ConfigItemApiService.api_validation(params,current_account,@config_item)
          if api_validation
            api_obj = Asset::ConfigItemApiService.new(params,current_account,current_user)
            api_obj = :create.eql?(action) ? api_obj.create_config_item : api_obj.update_config_item(@config_item)
          end
          render :json => {:status => true,:item => api_obj}.to_json 
        rescue => err
          render :json => { :status => false, :errors => err.to_s }.to_json
        end
      end

      def build_ci_attachments
          attachment_builder(@config_item, @attachments, params[:cloud_file_attachments] )
      end

      def load_selected_ci_type
        if params[:autocomplete]
          ref_id = Cmdb::CmdbConstants::CI_TYPES[params[:asset_type_label]&.downcase&.to_sym]
          @ci_type = Cmdb::CiType.find_from_cache({ref_id: ref_id}) unless ref_id.nil?
          params[:sSearch] = params.delete(:q) if params[:q].present?
        elsif params[:ci_type].present?
          @ci_type = Cmdb::CiType.find_from_cache({id: params[:ci_type]})
        end
      end

      def load_requester
        return if @ticket
        @requester ||= current_account.users.find_by(id: params[:requester_id]) if params[:requester_id].present?
      end

      def load_requested_item
        @requested_item = Catalog::RequestedItem.find_by(id: params[:requested_item_id]) if params[:requested_item_id].present?
      end

      def is_num?(str)
        Integer(str)
        rescue ArgumentError
          false
        else
          true
      end

      def process_filter_params
        params[:filter_params] = JSON.parse(params[:filter_params], :symbolize_names => true)
        params[:filter_params][:data_hash] = JSON.parse(params[:filter_params][:data_hash])
        params[:iDisplayLength] = params[:iDisplayLength].to_i.zero? ? 1 : params[:iDisplayLength]
        params[:filter_params][:page] = ((params[:iDisplayStart].to_i/params[:iDisplayLength].to_i) + 1)
        params[:filter_params][:wf_per_page] = ASSETS_PER_PAGE
        # params[:filter_params][:wf_order] = (DISPLAY_ORDER_VS_COL_HASH[params[:iSortCol_0]] || DISPLAY_ORDER_VS_COL_HASH["0"])
        # params[:filter_params][:wf_order_type] = (DISPLAY_SORTING_ORDER_OPTIONS.include?(params[:sSortDir_0]) ? params[:sSortDir_0] : "asc" )
        params[:filter_params][:ci_type_id] = params[:ci_type_id]
        params[:filter_params][:filter_name] = params[:filter_params][:filter_name].to_s
        params[:filter_params][:trash] = params[:trash]
        return
      end

      def load_cached_asset_filter
        if params[:filter_params][:unsaved_view].present?
          @cookie_data[:unsaved_view] = "true"
          if (params[:filter_params][:data_hash].present? || params[:empty_data].present?)
            cache_filter_data
          else
            @cached_filter_data.symbolize_keys!
            params[:filter_params].merge!(@cached_filter_data)
          end
          @asset_filter = current_account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME)
          @asset_filter = @asset_filter.deserialize_from_params(@cached_filter_data)
        else 
          @cookie_data[:unsaved_view] = "false" unless @cookie_data.nil?
          @cached_filter_data = {}
          remove_others_redis_key(redis_key)
        end
        unless @cookie_data.nil?
          @cookie_data[:is_custom_column] ||= "false"
          @cookie_data[:ci_type_changed] ||= "false"
        end
      end

      def load_asset_filter
        return if @cached_filter_data.present?
        if @filter.nil? || (@filter.respond_to?(:has_permission?) && !@filter.has_permission?(current_user))
          load_default_filter("all_assets")
          params[:filter_params][:ci_type_id] = nil if (@filter && !@filter.name.eql?("assets_by_type"))
          params[:filter_params][:default_asset_view] = true
        else
          params[:filter_params][:filter_name] = @filter.name
          if @filter.class == Cmdb::Filters::CustomAssetFilter
            params[:filter_params][:ci_type_id] = @filter.data[:ci_type_id].presence 
            params[:filter_params][:data_hash] = @filter.attributes["data"][:data_hash]
          end
        end
      end

      def load_default_filter(filter_name)
        @asset_filter = current_account.asset_filters.new(Cmdb::Filters::CustomAssetFilter::MODEL_NAME)
        @asset_filter.query_hash = @asset_filter.default_filter(filter_name)
      end

      def load_ticket
        @ticket = current_account.tickets.find_by(display_id: params[:ticket_id]) if params[:ticket_id]
      end

      def fetch_loaner_items
        req_item = @ticket.get_requested_loaner_item
        from = req_item.from_date
        to = req_item.to_date
        req_id = req_item.cmdb_requests.first.try(:id)
        reserved_assets = current_account.cmdb_requests.where(["cmdb_requests.requestable_type = 'Catalog::RequestedItem' and cmdb_requests.from_date < ? && cmdb_requests.to_date > ?",to,from]).where(req_id ? "cmdb_requests.id != #{req_id}" : {}).uniq.pluck(:item_id)

        item = req_item.item
        @items = asset_scope(:product_id => item.product_id,:ci_type_id => (item.ci_type_id || @ci_type.try(:id) || ci_scoper.hardware.id),:location_id => req_item.location_id,:reserved_assets => reserved_assets,:sSearch => params[:sSearch]).includes(:ci_type).paginate(:page => params[:page] , :per_page => 30)
      end

      def process_params(params)
        @cmdb_config_item_ids = params[:cmdb_config_item].delete(:ids)
        return unless @cmdb_config_item_ids
        ids = @cmdb_config_item_ids.to_s.split(',').map(&:to_i)
        load_items_with_privilege(ids, :manage_ci)
        params[:cmdb_config_item].delete(:ci_type_id) if params[:cmdb_config_item][:ci_type_id].blank?
      end

      def populate_field_array
        @field_array = @ci_type.get_path_fields_with_condition({:col_type => ['dropdown','date'], :field_type_inclusions => ["default_asset_state", "default_aws_account", "default_aws_region", "default_license_key", "default_license_validity", "default_product", "default_vendor", "default_warranty"]})
        @root_ci_type = @ci_type.root
        @group_hash_key = "#{@root_ci_type.label.parameterize.underscore}_group".to_sym
        @group_fields_info = {
          :pv_group => { :default_product => "", :default_vendor => "" },
          :hardware_group => { :default_warranty => "", :default_acquisition_date => "", :default_warranty_expiry_date => ""},
          :software_group => { :default_license_validity => "", :default_installation_date => "", :default_license_expiry_date => "" }
        }
        Account.current.advanced_cloud_hierarchy_migration? ? @group_fields_info[:pv_group].merge!({default_compute_type: "", default_physical_subtype: "", default_virtual_subtype: ""}) : @group_fields_info
        load_citype_products(@root_ci_type)
      end

      def load_filter_object
        filter_name = params[:filter_name]
        if filter_name && filter_name.integer?
          @filter = scoper_user_filters.find {|f| f.id == filter_name.to_i }
        elsif filter_name.present?
          @filter = Cmdb::Filters::DefaultAssetFilter.find_by_name(filter_name)
        else
          @filter = Cmdb::Filters::DefaultAssetFilter.find_by_name("assets_by_type")
          @hierarchy_view = true
        end
        if @filter.nil?
          reset_asset_data
          render :json => { :success => false }.to_json and return
        end
        unless @cookie_data.nil?
          @cookie_data[:filter_name] = @filter.is_a?(Cmdb::Filters::CustomAssetFilter) ? @filter.id : @filter.name
          @cookie_data[:ci_type_id] = params[:ci_type_id].present? ? params[:ci_type_id] : nil
        end
      end

      def load_personalisation
        if params[:filter_params][:unsaved_view]
            if params[:is_custom_column] == "true"
              col_data = @cached_filter_data[:selected_columns] if @cached_filter_data
              @wf_filter = @filter
              build_view(col_data)
            elsif params[:ci_type_changed] == "true"
              @wf_filter = @filter
              build_view
            else
              @view = @filter.current_user_view 
            end
        else
            @view = @filter.current_user_view 
        end
        @selected_fields = personalised_fields(@view, @ci_type)
        params[:filter_params][:select_fields] = @selected_fields
        if params[:iSortCol_0].blank? || params[:iSortCol_0].to_i == 0
          params[:filter_params][:wf_order], params[:filter_params][:wf_order_type] = column_to_sort_and_order(@view)
        else
          # params[:filter_params][:wf_order] =  @selected_fields.select{|f| f[:position] == params[:iSortCol_0].to_i }[0][:name]
          params[:filter_params][:wf_order] =  params[:iSortCol_0_name] # tmp param need to pass it from client
          params[:filter_params][:wf_order_type] = (DISPLAY_SORTING_ORDER_OPTIONS.include?(params[:sSortDir_0]) ? params[:sSortDir_0] : "asc" )
        end
      end

      def get_search_params
        if params[:sSearch].present?
          if params[:filter_params]
            col_name = params[:filter_params][:wf_order] 
            order_type = params[:filter_params][:wf_order_type] || "desc"
          end
          es_col_name = ES_SORTABLE_COLUMNS.include?(params[:iSortCol_0_name]) ? params[:iSortCol_0_name] : "created_at"
          {:sSearch => params[:sSearch] ,:iSortCol_0 => es_col_name, 
              :sSortDir_0 => order_type, :search_trash => params[:trash] ? true : false} 
        end
      end

      def trim_attributes
        params[:cmdb_config_item].each { |field, attribute| params[:cmdb_config_item][field] = attribute.respond_to?(:strip) ? attribute.strip : attribute }
      end

      def validate_list
        render json: { errors: "field and q params can't be blank" } and return if (params[:field].blank? || params[:q].blank?)
        render json: { errors: 'field param should be name or asset_tag or serial_number' } and return unless params[:field].in?(ASSET_SEARCH_API_ENTITIES)
      end

      def validate_associate
        render json: { errors: "type, type_id, relationship_type and relationship_type_id params can't be blank" } and return if (params[:type].blank? || params[:type_id].blank? || params[:relationship_type].blank? || params[:relationship_type_id].blank?)
        render json: { errors: 'type param should be config_items or requesters or agents or departments or applications' } and return unless params[:type].in?(VALID_RELATIONSHIP_FIELDS)
        render json: { errors: "relationship_type param should be forward_relationship or backward_relationship" } and return unless params[:relationship_type].in?(RELATIONSHIP_DIRECTIONS)
      end

      def cis_additional_data(product_ids,vendor_ids,state_ids)
        products_sql = Itil::Product.select([:id,:name]).where(["id in (?)",product_ids.to_a.compact]).to_sql
        vendors_sql = Itil::Vendor.select([:id,:name]).where(["id in (?)",vendor_ids.to_a.compact]).to_sql
        asset_states_sql = Cmdb::CiTypeFieldValues.select([:state_id,:name]).where(["state_id in (?)",state_ids.to_a.compact]).to_sql
        conn = ActiveRecord::Base.connection
        @products = conn.execute(products_sql).to_h
        @vendors = conn.execute(vendors_sql).to_h
        @asset_states = conn.execute(asset_states_sql).to_h
      end

      def construct_json_array(config_items)
         array = []
         ci_type_ids,product_ids,vendor_ids,state_ids = Set.new,Set.new,Set.new,Set.new
         cis = []
         cis_json = nil
         OpenTelemetry.tracer_provider.tracer.in_span("Custom/AssetIndex/populate_associations") do
           config_items.each { |ci| 
             cis << ci
             ci_type_ids << ci.ci_type_id
             product_ids << ci.cmdb_ci_level_0_field.bigint_ci_01 rescue nil
             vendor_ids << ci.cmdb_ci_level_0_field.bigint_ci_02 rescue nil
             state_ids << ci.cmdb_ci_level_0_field.integer_ci_01 rescue nil
           }
           cis_additional_data(product_ids,vendor_ids,state_ids)
         end
         asset_fields = Cmdb::CiType.level_fields_mapping(ci_type_ids)
         hw_asset_type_id = Cmdb::CiType.hardware.id
         product_field_name = "product_#{hw_asset_type_id}"
         vendor_field_name = "vendor_#{hw_asset_type_id}"
         state_field_name = "asset_state_#{hw_asset_type_id}"
         cis.each do |ci|
           #Removing the root node, so that it conforms to JSON REST API standards
           #exception added to avoid n+1 query 
           # ci_hash = ci.as_json({:except=>[:product_name,:vendor_name,:state_name, :levelfield_values]})['config_item']
           ci_hash = ASSET_FIELDS.map { |field| [field, ci[field]] }.to_h
           ci_hash[:department_name] = ci.department_name
           ci_hash[:used_by] = ci.used_by
           ci_hash[:business_impact] = ci.business_impact
           ci_hash[:agent_name] = ci.agent_name
           ci_hash[:ci_type_name] = ci.ci_type_name
           ci_hash[:location_name] = ci.location_name
           ci_hash[:end_of_life] = ci.end_of_life
           ci_hash[:workspace_id] = ci.workspace_id
           levelfield_values = ci.level_field_values(asset_fields[ci.ci_type_id])
           ci_hash[:product_name] = @products[levelfield_values[product_field_name]] rescue ""
           ci_hash[:vendor_name] = @vendors[levelfield_values[vendor_field_name]] rescue ""
           ci_hash[:state_name] =  @asset_states[levelfield_values[state_field_name]] rescue ""
           ci_hash[:levelfield_values] = levelfield_values
           array << ci_hash
         end
        array
      end

      def set_default_filters
        default_columns = DEFAULT_COLUMNS_ORDER
        @current_field_values = default_columns.each_with_object({}) do |field, hsh|
          hsh[field.to_s] = {}
        end
      end

      def set_filter_from_params
        if is_num?(params[:filter_name])
          @asset_filter = current_account.asset_filters.find_by(id: params[:filter_name])
          (@asset_filter.nil?  or !@asset_filter.has_permission?(current_user)) ? load_default_filter("all_assets") : (@asset_filter.query_hash = @asset_filter.data[:data_hash])
        else
          load_default_filter(params[:filter_name])
        end
        @current_field_values.merge!(@asset_filter.query_hash.map{|i|{ i["condition"] => { "operator" => i["operator"], "value" => ( i["value"].is_a?(Proc) ? i["value"].call : i["value"] )} }}.inject({}){|h, e|h.merge! e})
      end

      def reload_form(action)
        set_product_and_vendor
        select_currency
        load_fields_and_users
        set_hardware
        load_citype_products(@config_item.ci_type.root)
        render action: action
      end

      def load_cookies
        @cookie_data = cookies[:asset_data] ? JSON.parse(cookies[:asset_data]).with_indifferent_access : {}
      end

      def set_asset_data
        cookies[:asset_data] = { value: JSON.generate(@cookie_data), expires: 1.year.from_now }
      end

      def handle_unsaved_view
        if (@cookie_data.present? && @cookie_data[:unsaved_view] == "true") && @cached_filter_data.empty?
          unless action_name.eql?("index") || ((params[:filter_params][:data_hash].present? || params[:empty_data].present?) && params[:is_custom_column] != "true")
            reset_asset_data
            respond_to do |format|
              format.json { render :json => { :success => false }.to_json }
              format.html { redirect_to cmdb_items_path }
            end
          end
        end
      end

      def valid_agent_group_combination?(agt_id, grp_id, agt_grp_validity)
        return agt_grp_validity unless agt_grp_validity.nil?
        current_account.agent_groups.where(user_id: agt_id, group_id: grp_id, observer: false).exists?
      end

      def destination_path(type)
        safe_send("unlink_#{type}_cmdb_items_path", {id: params[:id]}) # Type will be change or incident to call methods defined above
      end

      def get_item(type)
        if type.to_sym == :change
          current_account.itil_changes.find_by(display_id: params[:module_id])
        else
          current_account.tickets.find_by(display_id: params[:module_id])
        end
      end

      def load_cmdb_items
        process_params(params)
      end

      def sanitize_params
        @attachments = params[permit_cname].delete(:attachments)
      end

      def accessible_permit_keys
        fields =  Asset::AssetConstants.default_fields | [:salvage, :depreciation_id, :assigned_on_date, :assigned_on_time] | [attachments: [:content, :resource, :description]]
        fields |= [:ids] if action_name.eql?('update_multiple')
        ci_type_id = get_ci_type_id
        fields |= [level_field_attributes: Cmdb::CiType.level_field_attributes_permit_keys(ci_type_id)] if ci_type_id
        fields
      end

      def get_ci_type_id
        return params[:cmdb_config_item][:ci_type_id].to_i if params[:cmdb_config_item][:ci_type_id]
        return @items.first.ci_type_id if action_name.eql?('update_multiple') && @items.length > 0
        return @config_item.ci_type.id if action_name.eql?('update')
      end

      def permit_cname
        :cmdb_config_item
      end

      def render_update_multiple_response
        respond_to do |format|
          format.js do
            if @update_failed_msg.blank?
              @response_msg = ""
              @response_msg << t("cmdb.items.bulk_update.items_success_msg", count: @success_items.size) if @success_items.present?
              @response_msg << t("cmdb.items.bulk_update.items_failure_msg", count: @failed_items.size) if @failed_items.present?
            else
              @response_msg = "<span class='error'>" + @update_failed_msg + "</span>"
            end
            render 'update_multiple'
          end
          format.json do
            failed_items = (@failed_items).map { |i| { id: i.display_id, errors: i.errors.full_messages.join(', ') } }
            render json: failed_items.present? ? { failed_items: failed_items } : (@update_failed_msg.blank? ? { success: true } : { update_failed: @update_failed_msg })
          end
        end
      end

  def software_filter_condition
    return '' if params[:status].blank? || !params[:option].eql?('applications') || !Cmdb::Application::STATUS_CODES.value?(params[:status].to_sym)
    status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[params[:status].to_sym]
    (params[:status] == 'discovered') ? ['status_id is NULL or status_id = (?)', status_id] : ['status_id = (?)', status_id]
  end

      def impacted_service?
        params.dig(:impacted_services) || false
      end
end
