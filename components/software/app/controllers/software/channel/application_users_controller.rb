class Software::Channel::ApplicationUsersController < Software::ApplicationUsersController
  include Software::RequireFeatureChecksConcern

  skip_before_action :check_privilege, :verify_authenticity_token, :set_time_zone, :check_day_pass_usage_with_user_time_zone, :set_msg_id, :handle_existing_items

  def destroy
    @deleted_objs, @failed_objects = [], []
    @source = params[:source].downcase
    @items.each do |item|
      item_sources_map = Hash[item.source_mappings.map { |sm| [sm.application_user_source.name.downcase, sm] }]
      set_deletion_candidate(item, item_sources_map)
      delete_item(item)
    end
    @response_data = @deleted_objs.concat(@invalid_id_errors, @failed_objects)
    status = ((@http_statuses.size > 1) ? :multi_status : @http_statuses.first[0])
    render '/response', status: status
  end

  private

  def user_scoper
    @current_account.all_users
  end

  def feature_name
    [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
  end

  def handle_item_update(item, app_user)
    app_user[:data][:first_used] = [ app_user[:data][:first_used], item.first_used ].compact.min
    app_user[:data][:last_used] = [ app_user[:data][:last_used], item.last_used ].compact.max
    super
  end

  def validate_params
    if action.eql?(:destroy)
      params.permit(Software::ApplicationUserConstants::PARENT_RESOURCE, Software::ApplicationUserConstants::BULK_ACTION_CHANNEL_FIELDS, ApiConstants::DEFAULT_PARAMS)
      error_hash = {}
      error_hash[:user_emails] = :missing_field if params[:user_emails].blank?
      error_hash[:source] = :missing_field if params[:source].blank?
      render_errors(error_hash) unless error_hash.blank?
    else
      super
    end
  end

  def load_objects
    if action.eql?(:destroy)
      @input_ids = params[:user_emails].split(',').map(&:strip)
      render_request_error(:max_app_user, 400) and return if @input_ids.size > Software::ApplicationUserConstants::MAX_ALLOWED_USER
      @items = scoper.joins('INNER JOIN user_emails ON cmdb_application_users.account_id = user_emails.account_id AND cmdb_application_users.user_id = user_emails.user_id').where('user_emails.email IN (?)', @input_ids).select('cmdb_application_users.*, user_emails.email').includes(source_mappings: :application_user_source)
    else
      super
    end
  end

  def validate_invalid_ids
    invalid_ids = @input_ids - @items.map(&:email) if @items.size < @input_ids.size
    @invalid_id_errors = invalid_ids ? invalid_ids.map { |email| { email: email, http_code: ErrorConstants::API_HTTP_ERROR_STATUS_BY_CODE[:not_found], error: render_404_error(:user_emails, email)} } : []
  end

  def set_deletion_candidate(item, item_sources_map)
    if item_sources_map.size == 1 && item_sources_map[@source].present?
      @deletion_candidate = item
    else
      @deletion_candidate = item_sources_map[@source]
      @invalid_source_error = { source: :"is invalid" } if @deletion_candidate.blank?
    end
  end

  def delete_item(item)
    if @deletion_candidate && @deletion_candidate.destroy
      @http_statuses[HTTP::Status::NO_CONTENT] ||= true
      @deleted_objs << { id: item.user_email, http_code: HTTP::Status::NO_CONTENT }
    else
      build_errors(@invalid_source_error || @deletion_candidate.errors)
      @http_statuses[ErrorConstants::DEFAULT_HTTP_CODE] ||= true
      @failed_objects << { id: item.user_email, http_code: ErrorConstants::DEFAULT_HTTP_CODE, error: @errors}
    end
  end
end
