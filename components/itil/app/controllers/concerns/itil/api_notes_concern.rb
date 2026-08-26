# frozen_string_literal: true

module Itil::ApiNotesConcern
  extend ActiveSupport::Concern
  include ::Utils::Sanitizer
  include ::RenderRequestConcern

  included do
    include EmberCloudFilesHelper
    include Itil::ApiChildObjectHelper
    include Itil::ApiTimestampFieldsConcern

    before_action :load_parent_meta
    before_action :load_parent_object
    before_action :build_object, only: :create
    before_action :validate_filter_params, only: :index
    before_action :check_privilege
    before_action :load_object, except: [:index, :create]
    before_action :after_load_object
    before_action :validate_timestamps, only: :create
    before_action :build_created_at_if_updated_at_given, if: :backdated_fields_allowed?
    before_action :build_attachments, only: [:create, :update], if: :private_api?
    before_action :validate_user_privilege, only: [:create, :update], if: :partner_migration?
  end

  def index
    load_objects
    options = { view: :summary, root: :notes }
    if private_api?
      options[:view] = :private_api_index
      options[:meta] = { has_next: response.headers['Link'].present? }
      options[:include] = @include_validation.include_array
      options[:private] = private_note_change?
    end
    render_view(Itil::NoteBlueprint, @items, :ok, options)
  end

  def show
    render_response
  end

  def create
    assign_protected
    if @item.save
      render_response(response_code: :created)
    else
      render_custom_errors(@item)
    end
  end

  def update
    if @item.update(params[cname])
      render_response
    else
      render_custom_errors(@item)
    end
  end

  def destroy
    @item.update_attribute(:deleted, true)
    head 204
  end

  private

  def scoper
    current_account.itil_notes.where(deleted: false, notable_type: @parent_type, notable_id: @parent.id)
  end

  def load_objects
    items = private_api? ? scoper.preload(preload_options).order(created_at: :desc) : scoper
    super(items)
  end

  def preload_options
    preload_options = [:attachments, :cloud_files]
    @include_validation.include_array.each do |assoc|
      preload_options << Itil::ApiChildObjectConstants::Notes::INCLUDE_PRELOAD_MAPPING[assoc]
    end
    preload_options
  end

  def accessible_permit_keys
    const_name = private_api? ? "#{action_name.upcase}_PRIVATE_FIELDS" : "#{action_name.upcase}_FIELDS"
    fields = "Itil::ApiChildObjectConstants::Notes::#{const_name}".constantize
    fields |= backdated_fields_allowed? ? Itil::ApiChildObjectConstants::Notes::CREATE_FIELDS_FOR_ADMIN : []
    fields |= ['user_id'] if partner_migration?
    fields
  end

  def validate_user_privilege
    begin
      user_id = params[cname][:user_id] || params[:user_id]
      return unless user_id
      user = current_account.users.find(user_id)
      return if edit_create_access?(user)
    rescue ActiveRecord::RecordNotFound
      render_request_error(:invalid_user_id, 404) and return
    rescue => e
      Rails.logger.info("Exception occured while validating user privileges - #{e.message}")
      render_request_error(:fetch_user_exception, 400) and return
    end
    render_request_error(:user_insufficient_permissions, 403) and return
  end

  def edit_create_access?(user)
    mod = cname.to_s.split('_')[0] # problem/change/release
    # checking if user has Edit access (covers all operations) or Create access (covers creation alone)
    return true if user.privilege?("edit_#{mod}s".to_sym, @parent)
    create? && user.privilege?("create_#{mod}s".to_sym, @parent)
  end

  def private_note_change?
    @private_change ||= private_api? && cname.eql?('change_note')
  end

  def backdated_fields_allowed?
    create? && (current_user.is_admin? || current_user.is_account_admin?) && !private_api? && !is_native_mobile? && !cname.eql?("release_note")
  end
  def validate_params
    @api_validation = Itil::ApiNotesValidation.new(params[cname], @item, string_request_params?)
    render_errors(@api_validation.errors, @api_validation.error_options) unless @api_validation.valid?(action)
  end

  def sanitize_params
    if private_api?
      ParamsHelper.assign_and_clean_params({ body: :body_html, notify_emails: :to_emails }, params[cname])
    else
      build_body_html_and_clean_body
      sanitize_helper Itil::ApiChildObjectConstants::Notes::SANITIZED_KEYS
    end
    build_attachment_attributes
  end

  def build_body_html_and_clean_body
    return if params[cname][:body].blank?
    clean_html = Helpdesk::HtmlSanitizer.clean(params[cname][:body])
    params[cname][:body] = Helpdesk::HtmlSanitizer.plain(clean_html.dup).strip
    params[cname][:body_html] = body_html_with_tags_renamed(clean_html, true)
  end

  def build_attachment_attributes
    @attachments = params[cname].delete(:attachments)
    @attachments = @attachments.map { |att| { resource: att } } and return if @attachments && !private_api?
    @cloud_attachments = params[cname].delete(:cloud_attachments)
  end

  def build_attachments
    associate_attachments(@attachments) if @attachments
    build_cloud_files_attachments(@item, @cloud_attachments) if @cloud_attachments
  end

  def render_response(response_code: :ok)
    view = private_api? ? :private_api_show : :detail
    options = { view: view, root: :note }
    options[:private] = private_note_change?
    render_view(Itil::NoteBlueprint, @item, response_code, options)
  end

  def validate_filter_params
    fields = [@parent_attr.to_s, Itil::ApiChildObjectConstants::TYPE, ApiConstants::DEFAULT_INDEX_FIELDS]
    fields << Itil::ApiChildObjectConstants::Notes::INDEX_FIELDS if private_api?
    params.permit(fields.flatten)
    @include_validation = ApiIncludeValidation.new(params, Itil::ApiChildObjectConstants::Notes::ALLOWED_INCLUDE_FIELDS)
    render_errors @include_validation.errors, @include_validation.error_options unless @include_validation.valid?
  end

  def assign_protected
    user_id = (params[cname][:user_id] || params[:user_id]) if partner_migration?
    user_id ||= api_current_user.id
    @item.user_id = user_id
    build_normal_attachments(@item, @attachments) if @attachments.present? && !private_api?
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields({ notable_id: @parent_attr, user: :user_id }, @item)
  end

  def feature_name
    :itil_modules
  end
end
