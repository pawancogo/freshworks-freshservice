# frozen_string_literal: true

module PostIncidentReport
  class TemplatesController < ApiApplicationController
    before_action { |c| c.requires_feature(:major_incident) }
    skip_before_action :load_object, only: [:all_templates, :download_sample_file, :fetch_transformed_content]
    skip_before_action :build_object, only: [:create]
    before_action :sanitize_params, only: [:create, :update]
    before_action :load_object, only: [:show, :mark_as_primary, :update, :export, :destroy]
    before_action :validate_params, only: [:create, :mark_as_primary, :update, :export, :destroy]
    before_action :validate_url_params, only: [:fetch_transformed_content]
    before_action :validate_workspace, except: [:all_templates]

    def index
      @items = scoper.records
      pagy_obj, items = pagy_array(@items, page: page, items: per_page)
      meta = {
        current: pagy_obj.page,
        prev: pagy_obj.prev,
        next: pagy_obj.next,
        last: pagy_obj.last,
        total_count: scoper.count
      }
      render_view(PostIncidentReport::TemplateBlueprint, items, :ok, { view: index_view_name, root: :post_incident_report_templates, meta: meta } )
    end

    def all_templates
      render_view(PostIncidentReport::TemplateBlueprint, scoper, :ok, { view: :list_view, root: :post_incident_report_templates } )
    end

    def create
      if params[cname].key?(:attachment)
        SidekiqWorker.enqueue(MajorIncident::PostIncidentReport::Template::TransformWorker, transform_params)
        render_data({ success: true }, status: :accepted)
      else
        response = MajorIncident::PostIncidentReport::Template::CreateService.call(params[cname])
        render_custom_errors(response.item) and return unless response.success?
        render_view(PostIncidentReport::TemplateBlueprint, response.item, :created, blueprinter_options)
      end
    end

    def show
      render_response(@item)
    end

    def update
      response = MajorIncident::PostIncidentReport::Template::UpdateService.call(@item, params[cname])
      render_custom_errors(response.item) and return unless response.success?
      render_response(response.item)
    end

    def download_sample_file
      options = { expires_in: 120, secure: true }
      options.merge!(Helpdesk::AttachmentDownload::Util::CONTENT_DISPOSITION_OPTION)
      redir_url = CloudAdapter::Storage.url_for(Ticket::PostIncidentReport::Constants::SAMPLE_TEMPLATE_PATH, S3_CONFIG[:bucket], options)
      redirect_to redir_url
    end

    def mark_as_primary
      primary_template = Workspace.current.post_incident_report_templates.primary_template
      MajorIncident::PostIncidentReport::Template::UpdateService.call(primary_template, primary: false)
      response = MajorIncident::PostIncidentReport::Template::UpdateService.call(@item, primary: true)
      render_custom_errors(response.item) and return unless response.success?
      render_response(response.item)
    end

    def export
      export_params = {
        exporter_type: 'pir_template',
        export_type: 'pir_template',
        format: params[:type] || Ticket::PostIncidentReport::Constants::ALLOWED_TEMPLATE_EXPORT_FORMAT.first,
        export_object_id: @item.id,
        current_user_id: User.current.id,
        account_id: current_account.id
      }
      SidekiqWorker.enqueue(Export::Base, export_params)

      if public_api?
        head :accepted
      else
        render_data({ success: true }, status: :accepted)
      end
    end

    def destroy
      @item.deleted = true
      @item.save
      head :no_content
    end

    def fetch_transformed_content
      s3_file_path = params[:token]
      s3_bucket_name = S3_CONFIG[:bucket]

      unless CloudAdapter::Storage.exists?(s3_file_path, s3_bucket_name)
        render_request_error(:item_not_found, :bad_request)
        return
      end

      begin
        response_data = { content_html: CloudAdapter::Storage.read(s3_file_path, s3_bucket_name) }
        render_data(response_data)
      rescue => e
        Rails.logger.error("Error occurred while reading output file from S3: #{e.message}")
        render_request_error(:bad_request, :bad_request)
      ensure
        CloudAdapter::Storage.delete(s3_file_path, s3_bucket_name)
      end
    end

    private

    def admin_module
      action.eql?(:all_templates) ? false : true
    end

    def scoper
      current_context.post_incident_report_templates.where(condition).order(order_by)
    end

    def set_custom_errors(item = @item)
      ErrorHelper.rename_error_fields(Ticket::PostIncidentReport::Constants::TEMPLATE_FIELD_MAPPINGS, item) if public_api?
    end

    def condition
      { deleted: false }.tap do |cond|
        if action.eql?(:all_templates)
          cond[:workspace_id] = accessible_ws
          cond[:state] = :active
        end
      end
    end

    def order_by
      {
        workspace_id: :asc,
        primary: :desc,
        state: :desc,
        name: :asc
      }
    end

    def validate_query_params
      return render_errors({ workspace_id: "can't be blank" }) if params.key?(:workspace_id) && params[:workspace_id].blank?

      params[:workspace_id] ||= Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      validator = PostIncidentReport::TemplateFilterValidation.new(params, nil, true)
      return render_custom_errors(validator, true) unless validator.valid?
    end

    def set_current_workspace
      return if public_api? && validate_query_params
      super
    end

    def validate_workspace
      access_denied if Workspace.current.global_workspace?
    end

    def current_context
      action.eql?(:all_templates) ? Account.current : Workspace.current
    end

    def accessible_ws
      current_user.user_workspace_display_ids_for_privileges([:manage_pir_templates, :manage_post_incident_report])
    end

    def index_view_name
      public_api? ? :public_api_index : :table_ui_private
    end

    def view_name
      public_api? ? :public_api : :private_api
    end

    def blueprinter_options
      { view: view_name, root: :post_incident_report_template }
    end

    def render_response(item)
      render_view(PostIncidentReport::TemplateBlueprint, item, :ok, blueprinter_options )
    end

    def validate_params
      validator = PostIncidentReport::TemplateValidation.call(permitted_params, create? ? nil : @item, params[:action])
      render_custom_errors(validator, true) unless validator.valid?
    end

    def transform_params
      {
        attachment: params[cname][:attachment],
        current_user_id: User.current.id,
        context_type: 'transform_pir_template',
        workspace_id: Workspace.current.id
      }
    end

    def validate_filter_params
      super([:workspace_id])
    end

    def validate_url_params
      params.permit(*ApiConstants::DEFAULT_PARAMS, *Ticket::PostIncidentReport::Constants.permitted_fetch_transformed_content_params)
      validator = PostIncidentReport::TemplateValidation.call(params, nil, params[:action])
      render_custom_errors(validator, true) unless validator.valid?
    end

    def permitted_params
      if create?
        params[cname] = params[cname].permit(Ticket::PostIncidentReport::Constants.permitted_template_params)
      elsif update?
        params[cname] = params[cname].permit(*Ticket::PostIncidentReport::Constants.permitted_template_update_params)
      elsif action.eql?(:export)
        params.except(cname).permit(*ApiConstants::DEFAULT_PARAMS, *Ticket::PostIncidentReport::Constants.permitted_template_export_params)
      else
        params
      end
    end

    def param_mappings
      {
        title: :name,
        content_html: :template_data
      }.tap do |mappings|
        mappings[:related_incident_enabled] = :is_related_incident_enabled if public_api?
      end
    end

    def sanitize_params
      ParamsHelper.assign_and_clean_params(param_mappings, params[cname])
      params[cname][:attachment][:id] = params[cname][:attachment][:id].to_i if params[cname][:attachment].present?
    end
  end
end
