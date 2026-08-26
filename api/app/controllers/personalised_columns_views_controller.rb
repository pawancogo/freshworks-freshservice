class PersonalisedColumnsViewsController < ApiApplicationController
  include PersonalisedColumnsViewConcern
  include Helpdesk::Utils::LocaleMethods

  before_action :sanitize_formats, only: [:save, :save_frozen_columns]
  before_action :sanitize_params, only: [:save]
  before_action :load_personalised_columns, only: [:save, :show]
  before_action :sanitize_frozen_columns, only: [:save_frozen_columns]
  skip_before_action :before_load_object, :load_object, :after_load_object
  
  def save
    build_view params[:columns]
    save_status = @personalised_columns_view.save
    if ember_view?
      save_status ? render_header_fields : render_custom_errors(@personalised_columns_view)
    else
      msg = save_status ? I18n.t('asset_filter.save_view.success') : I18n.t('asset_filter.save_view.failure', error_message: options[:error_message])
      @response_data =  {success: save_status, message: msg}
      render "/response"
    end
  end

  def save_frozen_columns
    build_view @selected_columns
    save_status = @personalised_columns_view.save
    msg = save_status ? I18n.t('asset_filter.save_view.success') : I18n.t('asset_filter.save_view.failure', error_message: options[:error_message])
    @response_data =  {success: save_status, message: msg}
    render "/response"
  end

  def show
   render_header_fields
  end

  private

  # cf will be prepended for all custom fields in ember apis. eg: "cf_custom_field"
  # needs to be converted to "custom_field_#{account_id}" format before saving to DB
  # to maintain consistency with legacy apis.
  def sanitize_formats
    return unless ember_view? && !cname.eql?('task') && !cname.eql?('onboarding_request') && !cname.eql?('offboarding_request') && !cname.eql?('post_incident_report') && !cname.eql?('workspace')

    params[:columns].transform_keys! do |key, _v|
      key.match?(/^cf_+/) ? "#{key[3..-1]}_#{current_account.id}".to_sym : key
    end

    return unless params[:frozen_columns]

    params[:frozen_columns].map! do |val|
      val.match?(/^cf_+/) ? "#{val[3..-1]}_#{current_account.id}" : val
    end
  end

  def sanitize_params
    l_params = params_hash(params)
    valid = ((l_params[:columns].is_a?(Hash)) && l_params[:columns].all? { |_k, v| v.is_a?(Integer) and v > 0 })
    valid &&= sanitize_columns
    if params[:frozen_columns] && valid
      begin
        params[:frozen_columns] = JSON.parse(params[:frozen_columns]) unless params[:frozen_columns].class == Array
        # frozen columns must be sub set of selected columns
        params[:frozen_columns] = params[:columns].keys & params[:frozen_columns]
      rescue JSON::ParserError
        valid = false
      end
    end
    render_request_error(:bad_request, 400) unless valid
  end

  def sanitize_frozen_columns
    if params[:frozen_columns]
      begin
        params[:frozen_columns] = JSON.parse(params[:frozen_columns]) unless params[:frozen_columns].class == Array
        # frozen columns must be sub set of selected columns
        load_personalised_columns
        if @personalised_columns_view
          @selected_columns = @personalised_columns_view.data_set["columns"]
        else
          @selected_columns = {}
          default_table_ui_columns.each { |c| @selected_columns[c[:name].to_s] = c[:position] }
        end
        params[:frozen_columns] = @selected_columns.keys & params[:frozen_columns]
        valid = true
      rescue JSON::ParserError
      end
    end
    render_request_error(:bad_request, 400) unless valid
  end

  def load_personalised_columns
    @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view").in_workspace(current_context).first
  end

  def build_view(col_data)
    data_set = { columns: col_data }
    data_set[:frozen_columns] = params[:frozen_columns] if params[:frozen_columns]
    data_set[:sort] = params[:sort] if params[:sort]
    unless @personalised_columns_view
      @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view").new
      @personalised_columns_view.data_set = data_set
      @personalised_columns_view.workspace_id = current_context.display_id if current_context.is_a?(Workspace)
    else
      @personalised_columns_view.assign_attributes({data_set: data_set})
    end
  end

  def render_header_fields
    fetch_all_fields
    render_fields
  end

  def render_fields
    render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: :table_ui_headers, root: :headers)
  end

  def sideload_columns
    default_table_ui_columns.each_with_object([]) { |field, res| res << field[:name].to_s if field[:sideload] }
  end

  def default_table_ui_columns
  end

  def validatable_workspace_id
    # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
    (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
  end
end
