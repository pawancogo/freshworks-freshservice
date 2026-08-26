# frozen_string_literal: true

class UsersController < Admin::AdminController

  include ModelControllerMethods #Need to remove this, all we need is only show.. by Shan. to do must!
  include HelpdeskControllerMethods
  include ApplicationHelper
  include ActionView::Helpers::TagHelper, ActionView::Helpers::TextHelper
  include ::PortalSelector::ControllerMethods
  # include ActionView::Helpers::AssetTagHelper
  # include ActionView::AssetPaths
  include StrongParams::User
  include Journeys::JourneyEmailHelper

  skip_before_action :check_privilege, :verify_authenticity_token, only: :revert_identity
  skip_before_action :set_current_workspace, :check_user_workspace, only: [:portal_preference, :revert_identity, :business_rules_user_details, :evaluate_br_conditions]
  skip_before_action :check_privilege, only: [:portal_preference, :business_rules_user_details, :evaluate_br_conditions]
  before_action :check_current_user, only: [:profile_image, :profile_image_no_blank, :business_rules_user_details, :evaluate_br_conditions, :my_info, :user_placeholders]
  before_action :set_selected_tab
  skip_before_action :load_object , only: [ :show, :edit ]
  before_action :load_items, only: :block
  before_action :validate_params, only: :portal_preference
  before_action :validate_current_user, only: [:my_info]
  ##redirect to itil_requesters
  def index
    redirect_to itil_requesters_url
  end
    
  def new
    redirect_to new_itil_requester_url
  end
  
  def edit
    redirect_to edit_itil_requester_url
  end

  def me
    headers['Access-Control-Allow-Origin']   = '*'
    headers['Access-Control-Allow-Methods']  = 'GET'
    headers['Access-Control-Request-Method'] = 'GET'
    headers['Access-Control-Allow-Headers']  = 'Origin, X-Requested-With, Content-Type, Accept, Authorization'

    aes = OpenSSL::Cipher.new('aes-256-cbc')
    aes.encrypt
    aes.key = Digest::SHA256.digest(ChromeExtensionConfig["key"]) 
    aes.iv  = ChromeExtensionConfig["iv"]

    account_data = {
      :account_id => current_user.account_id, 
      :user_id    => current_user.id
    }.to_json
    encoded_data = Base64.encode64(aes.update(account_data)+ aes.final)
    render :json => {:data => encoded_data}.to_json
  end

  def my_info
    @json_response = UserFields::Service.new(current_user: current_user).my_info
    render json: @json_response
  end

  def user_placeholders
    render json: UserFields::Service.new(current_user: nil).pre_population_user_placeholder_fields
  end

  def create    
    @user = UserCreateService.new({user_params: params['user'], portal_selection: current_portal_selection}).call
    if @user
      flash[:notice] = t("user_activation_message_sent", :user_email => @user.email)
      redirect_to users_url
    else
      render :action => :new
    end
  end
  
  def block
    @items.each do |item|
      item.deleted = true 
      item.save if item.customer?
    end
    flash[:notice] = flash_content("users_blocked_message", @items.map {|u| u.name}.join(', '))
    render(:update) { |page| show_ajax_flash(page)  }
  end

  def disable_banner
    # This can be used only for users with manage_contacts privilege
    load_object
    @user.disable_banner if params[:banner_name] == SUPPORTED_BANNER
    render json: { success: true } 
  end
  
  def show
    if(@user.customer? )
      redirect_to :controller =>'itil/requesters' ,:action => 'show', :id => params[:id], :format => params[:format]  
    else  
      agent_id = current_account.all_agents.find_by(user_id: params[:id]).id
      redirect_to :controller =>'agents' ,:action => 'show', :id => agent_id, :format => params[:format]  
    end
  end

  def profile_image
    load_object
    redirect_to @user.avatar_url_with_expiry(:thumb) || "#{asset_host_url}/assets/misc/profile_blank_thumb.gif"
  end

  def profile_image_no_blank
    load_object
    avatar_url = @user.avatar_url_with_expiry(:thumb)
    if avatar_url.present?
      redirect_to avatar_url
    else
      render body: "noimage"
    end
  end
  
  def delete_avatar
    load_object
    @user.avatar.destroy
    render body: "success"
  end
  
  def assume_identity
    user = current_account.users.find params[:id]

    if assume_identity_for_user(user)
      user.assume_identity_audit(true) if can_assume_identity_audit?
      flash[:info] = I18n.t("assumed_identity_msg", :user_name => user.name)
    else
      flash[:error] = I18n.t("assuming_identity_not_allowed_msg")
    end
    redirect_to "/"
  end

  def revert_identity
    if session.key?(:original_user) || (Account.current.er_server_side_session_mgmt? && cookies.signed[:assumed_user].present?)
      assumed_user = current_user
      revert_current_user
      assumed_user.assume_identity_audit(false)
      Current.original_user = nil
      Thread.current[:original_user_rec] = nil
      session.delete :original_user
      session.delete :assumed_user
      if Account.current.er_server_side_session_mgmt?
        cookies.delete :assumed_user
        cookies.delete :original_user
      end
      flash[:info] = I18n.t("identity_reverted_msg")
    else
      flash[:error] = I18n.t("identity_reverted_error_msg")
    end
    redirect_to "/"
  end

  def portal_preference
    current_user.update_columns(text_uc01: current_user.text_uc01.deep_merge(user_preferences: { portal_preference: params[:portal] }))
    redirect_to support_home_url
  end

  def business_rules_user_details
    render json: user_details_for_business_rules(scoper.find_by(email: params[:user_email]))
  end

  def evaluate_br_conditions
    user_email = (params[:user_email].presence || fetch_email_from_source(params))
    br_ids = params[:br_ids]
    evaluate_on = params[:evaluate_on]

    unless user_email.present? && br_ids.present? && evaluate_on.present?
      render json: { error: "Missing required parameters" }, status: :unprocessable_entity
      return
    end

    entity = scoper.find_by(email: user_email)

    unless entity
      render json: { error: "Entity not found for user_email #{user_email}" }, status: :unprocessable_entity
      return
    end

    output = {}

    rules = Account.current.business_rules.where(id: br_ids.split(','))

    # Iterate through rules
    rules.each do |rule|
      rule_id = rule[:id]
      output[rule_id] = []

      any_or_all, conditions_list = rule[:rule_data].dig('condition_data').first
      any = any_or_all.to_sym == RuleEngine::NestedCondition::ANY

      # Iterate through conditions
      conditions_list.each do |condition_data|
        # Skip if evaluate_on is not params[:evaluate_on]
        unless evaluate_on.eql?(condition_data['evaluate_on'])
          output[rule_id] << nil
          next
        end

        # Create and evaluate condition
        condition = RuleEngine::Condition.new(condition_data.symbolize_keys!)
        condition_satisfied = condition.matches(entity)
        output[rule_id] << !!condition_satisfied

        # Break if any condition is satisfied and any flag is true
        break if any && condition_satisfied
      end
    end

    render json: output
  end

  protected
  
    def scoper
      current_account.all_users_including_guest
    end

    def load_item
      @user = @item = scoper.find(params[:id])

      @item || raise(ActiveRecord::RecordNotFound)
    end

    def check_current_user
      access_denied if current_user.nil?
    end

    def set_selected_tab
      @selected_tab = :customers
    end

    def flash_content(msg, users)
      msp_content_change("users_blocked_message", :users => users)
    end

    def unprocessable_entity?
      current_user.try(:id) != params[:id].to_i || [:classic, :conversation].exclude?(params[:portal].to_sym)
    end

    def validate_params
      redirect_to support_home_url if unprocessable_entity?
    end

    def user_details_for_business_rules(user)
      return {} unless user
      { user: stringify_values(user.as_blueprint(view: :support_business_rules)) }
    end

    def stringify_values(user_details)
      user_details.transform_values do |value|
        next value.map(&:to_s) if value.is_a?(Array)
        next value.to_s if value.is_a?(Numeric)
        value
      end
    end

  def validate_current_user
    access_denied if is_assumed_user? || current_user.try(:id) != params[:id].to_i
  end

  private

    def allowed_permit_action?
      [:create, :update, :block, :portal_preference].include?(action_name.to_sym)
    end

  def can_assume_identity_audit?
    ((Account.current.er_server_side_session_mgmt? && cookies.signed[:assumed_user].present? && cookies.signed[:original_user].present?) || (session.key?(:original_user) && session.key?(:assumed_user)))
  end

  def fetch_email_from_source(params)
    source = params[:source]
    return nil unless fetch_email_from_source?(source)

    response = Journeys::JourneyService.new.get_journey_request_by_display_id(source[:id])
    return nil if response.blank?
    fetch_requester_and_requested_for_email(response, params[:evaluate_on])
  end

  def fetch_email_from_source?(source)
    current_account.esm_jnys_br_for_sr_items? && source.present? && source[:type] == 'journey_request' && source[:id].present?
  end
end
