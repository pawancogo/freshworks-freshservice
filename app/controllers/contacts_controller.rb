# rubocop:disable Style/FrozenStringLiteralComment
require 'pagy'
require 'pagy/extras/countless'
class ContactsController < Admin::AdminController

  include ApiHelperMethods
  include HelpdeskControllerMethods
  include ExportCsvUtil
  include Freshid::V2::HelperMethods
  include Pagy::Backend
  include StrongParams::User
  include GlobalOnlyModuleValidationConcern
  include NewGenPmUserMethods
  include UserPermissionConcern
  include ContactBulkActionConcern
  include ::PortalSelector::ControllerMethods

  around_replica_for(actions: %i[index])

  before_action :record_not_found, unless: :is_native_mobile?
  before_action :check_export_privilege, only: [:configure_export, :export_csv]
  before_action :clean_params, only: [:update, :update_contact, :update_description_and_tags]
  before_action :check_demo_site, only: [:destroy, :forget, :toggle_opt_out_of_analytics, :update, :update_contact, :update_description_and_tags, :create, :create_contact]
  before_action :set_selected_tab
  before_action :load_item, only: [
    :edit, :forget, :toggle_opt_out_of_analytics, :update, :update_contact, :update_password,
    :update_description_and_tags, :make_agent, :make_occasional_agent, :change_password
  ]
  before_action :remove_pm_license_from_cache, only: [:make_agent, :make_occasional_agent]
  before_action :check_agent_limit, :can_make_agent, only: [:make_agent]
  before_action :can_change_password?, only: [:change_password, :update_password]
  before_action :load_password_policy, only: [:change_password]

  skip_before_action :build_item , only: [:new, :create]
  before_action :init_user_email, only: :edit
  before_action :check_parent, only: :restore
  before_action :fetch_contacts, only: [:index]
  before_action :set_native_mobile, only: [:show, :index, :create, :destroy, :restore]
  before_action :set_required_fields, only: [:create_contact, :update_contact]
  before_action :set_validatable_custom_fields, only: [:create, :update, :create_contact, :update_contact]
  before_action :validate_agent_and_contact_privilege, only: [:make_agent, :make_occasional_agent]
  before_action :restrict_user_primary_email_delete, only: :update_contact
  before_action :check_update_api_params, only: :update, if: :v2_account_api_call?
  before_action :load_editable_contact_fields, unless: -> { Account.current.old_sandbox? }

  def index
    @order_by = params[:order_by]
    @order_type = params[:order_type]
    respond_to do |format|
      format.html do
        @contacts
      end
      format.xml  do
        render :xml => @contacts.to_xml(:root => "users")
      end
      format.js do
        # request.format.js is used when using sort in UI
        @view_toolbar = (params[:state].eql?("unverified") && privilege?(:view_contacts)) || privilege?(:delete_contact)
        @items ||= @contacts
        render 'index', :formats => [:rjs]
      end
      format.json  do
        render json: @contacts.as_json
      end
      format.atom do
        @contacts = @contacts.newest(20) #throws error
      end
      format.nmobile do
        array = []
        @contacts.each do |user|
          array << user.to_mob_json_search
        end
        render :json => array
      end
    end    
  end

  def new
    @business_calendars = current_account.business_calendar if Account.current.workload_management_enabled?
    @work_schedules = current_account.work_schedules if Account.current.work_schedule_enabled?
    initialize_new_user
  end
  
  def quick_contact_with_company
    if initialize_and_signup!
      flash[:notice] = t(:'flash.contacts.create.success')
    else
      check_email_exist
      flash[:notice] =  activerecord_error_list(@user.errors)
    end
    redirect_to(company_url(@user.company || params[:id]))
  end
  
  def create
    user_create_sobj = UserCreateService.new({
                        user_params: params[:user],
                        portal_selection: current_portal_selection,
                        options: { required_fields: @user.required_fields&.dig(:fields), validatable_custom_fields: @user.validatable_custom_fields&.dig(:fields) }
                       })
    @user = user_create_sobj.call
    if @user
      flash[:notice] = render_to_string(:partial => '/contacts/contact_notice', :formats => [:html], :locals => { :message => t('flash.contacts.create.success') } ).html_safe
      respond_to do |format|
        format.html { redirect_to contacts_url }
        format.xml  { render :xml => @user, :status => :created, :location => contacts_url(@user) }
        format.nmobile { render json: { requester_id: @user.id, success: true, success_message: t("flash.contacts.create.success") }.to_json }
        format.json { render json: @user.as_json }
        format.widget { render :action => :show, :layout => "widgets/contacts"}
        format.js
      end
    else
      @user = user_create_sobj.user
      check_email_exist
      respond_to do |format|
        format.html { render :action => :new }
        format.xml  { render :xml => @user.errors, :status => :unprocessable_entity} # bad request
        format.nmobile { render :json => { :error => true , :message => @user.errors.fd_json }.to_json }
        format.json { render :json =>@user.errors.fd_json, :status => :unprocessable_entity} #bad request
        format.widget { render :action => :show, :layout => "widgets/contacts"} #layout can be removed after rails3 migration
        format.js
      end
    end
  end

  def create_contact # new method to implement dynamic validations, as many forms post to create action 
    create
  end
  
  def change_password
    #do nothing
  end
  
  def update_password
    # FID Refactoring check do we need to handle this
    if params[:user][:password] != params[:user][:password_confirmation]
      flash[:error] = t(:'flash.password_resets.update.password_does_not_match')
      redirect_to change_password_contact_path(@user)
    else
      @user.password = params[:user][:password]
      @user.password_confirmation = params[:user][:password_confirmation]
      @user.active = true #by Shan need to revisit..
      
      if @user.save
        flash[:notice] = t(:'flash.password_resets.update.success')
        redirect_to contact_path(@user)
      else
        flash[:error] = @user.errors.full_messages.join("<br/>").html_safe
        redirect_to change_password_contact_path(@user)
      end     
    end
    
  end

  def unblock
    unblock_users(params[:ids] || params[:id])
    flash[:notice] = t(:'flash.contacts.unblocked')
    redirect_to itil_requesters_path and return if params[:ids]
    redirect_to itil_requester_path and return if params[:id]
  end

  def hover_card
    @user = current_account.all_users.find(params[:id])    
    render :partial => "hover_card"
  end

  def hover_card_in_new_tab
    @user = current_account.all_users.find(params[:id])    
    render :partial => "hover_card", :locals => 
      {
        :new_tab => true
      }
  end

  def configure_export
    render :partial => "contacts/contact_export", :locals => {:csv_headers => export_customer_fields("contact")}
  end

  def export_csv
    portal_url = main_portal? ? current_account.host : current_portal.portal_url
    SidekiqWorker.enqueue(ExportContact, { csv_hash: params[:export_fields], user: current_user.id, portal_url: portal_url })
    flash[:info] = t(:'contacts.export_start')
    redirect_back(fallback_location: root_path)
  end
  
  def show
    email = params[:email]
    @user = nil # reset the user object.
    @user = current_account.user_emails.user_for_email(email) unless email.blank?
    @user = current_account.all_users_including_guest.find(params[:id]) if @user.blank?

    respond_to do |format|
      format.html do
        # If agent user id passed as param then page should redirect to agent show page.
        redirect_to agent_path(@user.agent) if @user&.agent?
        define_contact_properties
      end
      format.xml  { render :xml => @user.to_xml} # bad request
      format.json { render :json => @user.as_json }
      format.nmobile { render json: @user.to_mob_json }
    end
  end
  
  def update
    can_update_freshid_fields = current_account.freshid_org_v2_enabled? && !@user.deleted? && validate_freshid_fields(params[:user])
    params[:user].delete(:image_avatar_data) if !can_update_freshid_fields
    user_update_sobj = UserUpdateService.new({
                         user_params: params[:user],
                         user_id: @user.id,
                         portal_selection: current_portal_selection,
                         options: {
                           required_fields: @user.required_fields&.dig(:fields),
                           validatable_custom_fields: @user.validatable_custom_fields&.dig(:fields),
                           can_update_freshid_fields: can_update_freshid_fields,
                           generate_customer_privileges: true
                         }
                       })
    @user = user_update_sobj.call
    if @user
      respond_to do |format|
        flash[:notice] = update_notice
        format.html { redirect_to redirection_url }
        format.xml  { head 200 }
        format.json { head 200}
      end
    else
      @user = user_update_sobj.user
      check_email_exist
      respond_to do |format|
        format.html { render :action => :edit }
        format.xml  { render xml: @user.errors, status: :unprocessable_entity } # Bad request
        format.json { render json: @user.errors.fd_json, status: :unprocessable_entity }
      end
    end
  end

  def update_contact # new method to implement dynamic validations, so as not to impact update API
    update
  end

  def update_description_and_tags
    begin
      user_update_sobj = UserUpdateService.new({ user_params: params[:user].deep_symbolize_keys, user_id: @user.id, portal_selection: current_portal_selection })
      @user = user_update_sobj.user
      if user_update_sobj.call
        updated_tags = @user.tags.collect {|tag| {:id => tag.id, :name => tag.name}}
        respond_to do |format|
          format.html { redirect_to redirection_url(@user.id) }
          format.json { render :json => updated_tags, :status => :ok}
        end
      else
        respond_to do |format|
          format.html {
            define_contact_properties
            render :show
          }
          format.json { render json: @user.errors.fd_json, status: :unprocessable_entity }
        end
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e) 
      updated_tags = @user.tags.collect {|tag| {:id => tag.id, :name => tag.name}}
      respond_to do |format|
        format.json { render :json => updated_tags, :status => :ok}
      end
    end
  end

  def verify_email
    @user_mail = current_account.user_emails.find(params[:email_id])
    @user_mail.user.reset_primary_email(params[:email_id])
    update_secondary_emails_to_freshid(@user_mail.user)
    flash[:notice] = t('merge_contacts.activation_sent')
    respond_to do |format|
      format.js
    end
  end

  def cname
    @cname ='user'
  end
  
  def make_occasional_agent
    respond_to do |format|
      if @item.make_agent(:occasional => true)
        format.html do
          flash[:notice] = flash_content('to_agent')
          redirect_to edit_agent_path(@item.agent)
        end
        format.xml  { render :xml => @item, :status => 200 }
      else
        format.html { redirect_back(fallback_location: root_path) }
        format.xml  { render :xml => @item.errors, :status => 500 }
      end   
    end
  end
  
  def make_agent
    respond_to do |format|
      license_type = params[:license_type] || :it_agent
      if @item.make_agent(license_type:  license_type)
        agent = Agent.find_by(user_id: @item.id)
        format.html do
          flash[:notice] = flash_content('to_agent')
          redirect_to edit_agent_path(@item.agent)
        end
        format.xml  { render :xml => agent, :status => 200 }
        format.json {render :json => agent.as_json,:status => 200}
      else
        format.html { redirect_back(fallback_location: root_path) }
        format.xml  { render :xml => @item.errors, :status => 500 }
        format.json { render :json => @item.errors.fd_json,:status => 500 }
      end   
    end
  end

  def contact_email
    email = params[:email]
    @user = current_account.user_emails.user_for_email(email) unless email.blank?
    if @user.blank?
      initialize_new_user
      render :new, :layout => "widgets/contacts"
    else
      render :show, :layout => "widgets/contacts"
    end
  end

protected

  def initialize_new_user
    @user = current_account.users.new
    @user.helpdesk_agent = false
    @user.avatar = Helpdesk::Attachment.new
    @user.user_emails.build({:primary_role => !current_account.freshid_org_v2_enabled? })
    @user.time_zone = current_account.time_zone
    @user.language = current_account.language
    @user.business_calendar_id = current_account.default_business_calendar.id if Account.current.workload_management_enabled?
    @user.work_schedule_id = current_account.default_work_schedule.id if Account.current.work_schedule_enabled?
  end

  def check_parent
    @items.to_a.delete_if{ |item| !item.parent.nil? }
  end

  def scoper
    if !params[:query].blank?
      query = params[:query]
      current_account.all_contacts.with_conditions(convert_query_to_conditions(query))
    else
      scope = current_account.all_contacts
      if params[:tag].present?
        user_ids = current_account.tag_uses.where(taggable_type: "User", tag_id: params[:tag].to_i).pluck(:taggable_id)
        scope = scope.where(id: user_ids)
      end
      scope
    end
  end

  def load_item
    @user = @item = scoper.find(params[:id])

    @item || raise(ActiveRecord::RecordNotFound)
  end
   
  def set_selected_tab
      @selected_tab = :customers
  end
  
  def check_email_exist
    @user.user_emails.each do |ue|
      if(ue.new_record? and @user.errors[:"user_emails.email"].include? "has already been taken")
        @existing_user ||= current_account.user_emails.user_for_email(ue.email)
      end
    end
    init_user_email
  end

 def check_agent_limit
    license_exceeded, message_text = validate_agent_license
    return unless license_exceeded
    error_message = { errors: { message: t(message_text) } }
    respond_to do |format|
      format.html do
        flash[:warning] = t(message_text)
        redirect_back(fallback_location: root_path)
      end
      format.json { render json: error_message, status: :bad_request }
      format.xml { render xml: error_message.to_xml , status: :bad_request }
    end
  end

  def can_make_agent
    unless @item.has_email?
      error_message = { :errors => { :message => t('contact_without_email_id') }} 
      respond_to do |format|
          format.json { render :json => error_message, :status => :bad_request}
          format.xml { render :xml => error_message.to_xml , :status => :bad_request}
      end 
    end
  end
  
  def redirection_url # Moved out to overwrite in Freshservice
    contacts_url
  end

  def clean_params
    if params[:user]
      params[:user].delete(:helpdesk_agent)
      params[:user].delete(:role_ids)
    end
  end

  private

    def allowed_permit_action?
      [:create, :update, :create_contact, :update_contact, :update_description_and_tags, :quick_contact_with_company].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      super | contact_permit_keys
    end

    def business_agent?
      params[:license_type] == 'business_agent'
    end

    def validate_agent_license
      if business_agent?
        license_type = Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['business']
        message_text = 'maximum_business_agents_msg'
      else
        license_type = Agent::LICENSE_TYPE_REVERSE_MAPPING_STR_VALUES['it']
        message_text = 'maximum_agents_msg'
      end
      license_exceeded = current_account.check_agent_limit(nil, license_type)
      [license_exceeded, message_text]
    end

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless [:index].include?(action)
      return permissible_workspace_ids.present? if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      permissible_workspace_ids.include?(workspace_id)
    end

    def check_export_privilege
      access_denied unless current_user.privilege?(:export_contacts,  options: {check_for_any_workspace: true})
    end

    def check_demo_site
      if AppConfig[:demo_site][Rails.env] == current_account.full_domain
        flash[:warning] = t(:'flash.not_allowed_in_demo_site')
        redirect_back(fallback_location: root_path)
      end
    end

    def define_contact_properties 
      @merged_user = @user.parent unless @user.parent.nil?
      @total_user_tickets = current_account.tickets.permissible(current_user).requester_active(@user).visible #wont hit a query here
      @total_user_tickets_size = current_account.tickets.permissible(current_user).requester_active(@user).visible.count
      @user_tickets = @total_user_tickets.newest(10).includes([:ticket_states,:ticket_status,:responder,:requester])
    end

    def initialize_and_signup!
      user_create_sobj = UserCreateService.new({params: params, portal_selection: current_portal_selection})
      user_create_sobj.call
      @user = user_create_sobj.user
      @user.errors.empty?
    end

    def fetch_contacts
      return @contacts unless @contacts.blank?
      per_page =  (params[:per_page].blank? || params[:per_page].to_i > 50) ? 50 :  params[:per_page]
      order_by = params[:order_by].blank? ? "name" : get_order_by(params[:order_by].upcase)
      order_type = (!params[:order_type].blank? && params[:order_type].casecmp("desc") == 0) ? "DESC" : "ASC"
      final_order = "#{order_by} #{order_type}"
      final_order.concat(", string_uc02 #{order_type}") if order_by == "name"
      @sort_state = params[:state] || cookies[:contacts_sort] || 'all'
      only_deactivated = (@sort_state == 'deleted') ? 'string_uc04 is null' : ''
      # We had a performance issue for requesters index page for customers who had more than 1lakh users [FS-51925]
      # Previously we were using will_paginate for pagination and for retrieving the list of users, Now we have used pagy gem for pagination and retrieve the contacts as an array of records instead of Active record relation.
      # To avoid changes in Frontend, and to maintain pagination code to be same accross all UI, we have passed will_paginate object to render the pagination element in Frontend.
      # You can see gem performance comparison here https://ddnexus.github.io/pagination-comparison/gems.html
      # request.format.js is used when using sort in UI
      if request.format.html? || request.format.js?
        options = {pagy: true}
        page = (params[:page].blank? || params[:page].to_i <= 0) ? 1 : params[:page].to_i
        @pagy, @contacts = pagy(scoper.filter_records(params[:letter], page, params.fetch(:state , @sort_state), per_page, final_order, options).where(only_deactivated), {items: per_page, page: page})
        @contacts_renderer = WillPaginate::Collection.new(page, per_page, @pagy.count)
      elsif request.format.json?
        options = { pagy: true, pagy_api: true }
        page = (params[:page].blank? || params[:page].to_i <= 0) ? 1 : params[:page].to_i
        @pagy, @contacts = pagy_countless(scoper.filter_records(params[:letter], page, params.fetch(:state , @sort_state), per_page, final_order, options).where(only_deactivated), items: per_page, page: page)
      else
        @contacts_renderer = @contacts = scoper.filter_records(params[:letter], params[:page], params.fetch(:state , @sort_state), per_page, final_order).where(only_deactivated)
      end
      cookies[:contacts_sort] = @sort_state
      cookies[:order_by] = order_by
      cookies[:order_type] = order_type
    end

    def set_required_fields
      @user ||= current_account.users.new
      @user.required_fields = { fields: (@user.deleted? ? current_user.editable_agent_required_contact_fields.select { |c| c.name != 'department' } : current_user.editable_agent_required_contact_fields),
                                error_label: :label }
    end

   def set_validatable_custom_fields
     @user ||= current_account.users.new
     @user.validatable_custom_fields = { fields: current_user.editable_custom_contact_fields,
                                         error_label: :label }
   end

    def init_user_email
      @item ||= @user
      if current_account.freshid_org_v2_enabled?
        @item.user_emails.build(primary_role: false) if @item.secondary_emails.empty?
      else
        @item.user_emails.build({:primary_role => true, :verified => @item.active? }) if @item.user_emails.empty?
      end
    end

    def restrict_user_primary_email_delete
      params[:user][:user_emails_attributes].each do |key, value|
        if params[:user][:user_emails_attributes][key]["primary_role"]== "1"
          params[:user][:user_emails_attributes][key]["_destroy"] = false
        end
      end
    end

    # ITIL Related Methods starts here

    def update_notice
      msp_content_change("flash.requesters.#{params[:action]}.success")
    end

    def flash_content(msg)
      msg = "#{msg}_esm"
      msp_content_change(:"flash.contacts.#{msg}")
    end

    # ITIL Related Methods ends here   
    
    def load_password_policy
      @password_policy = @user.agent? ? current_account.agent_password_policy : current_account.contact_password_policy
    end
    
    def can_change_password?
      redirect_to helpdesk_formatted_dashboard_url unless @user.allow_password_update?
    end

    def get_order_by field_name
    case field_name
      when "ID"
        "Id"
      when "NAME"
        "name"
      when "EMAIL"
        "email"
      else
        "name"
      end
    end

    def check_update_api_params
      return unless params["user"]["name"]
      user_params = params["user"]
      user_params["first_name"], user_params["last_name"] = @user.split_name(user_params["name"])
      user_params.delete("name")
    end

    def freshid_attr_present?
      User::FRESHID_USER_ATTRIBUTES_V2.any? { |attr| params["user"].key?(attr.to_s) } || params["user"].key?("name")
    end

    def v2_account_api_call?
      current_account.freshid_org_v2_enabled? && api_call?
    end

    def pagy_get_vars(collection, vars)
      redis_key = Itil::RedisKeys::INDEX_FOR_CONTACT_LIST_PAGE % { account_id: Account.current.id }
      is_count_based_on_page = BaseRedis.get_key(redis_key) || false
      # When there are more than 10L+ users the query to fetch count is failing with time exceeded. As a temp fix using the below method. FR: 220689
      if is_count_based_on_page
        vars[:count] ||= vars[:items] * vars[:page] + 1
      else
        vars[:count] ||= (c = collection.count(:all)).is_a?(Hash) ? c.size : c
      end
      vars[:page]  ||= params[ vars[:page_param] || VARS[:page_param] ]
      vars
    end

    def load_editable_contact_fields
      @editable_contact_field_names = is_assumed_user? ? Account.current.contact_form.contact_fields.pluck(:name) : current_user.editable_contact_fields.pluck(:name)
    end
end
# rubocop:enable Style/FrozenStringLiteralComment
