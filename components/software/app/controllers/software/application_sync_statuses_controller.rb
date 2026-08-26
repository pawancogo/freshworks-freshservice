# frozen_string_literal: true

module Software
  class ApplicationSyncStatusesController < Software::ApplicationController
    include Software::RequireFeatureChecksConcern
    include ReadsToSlave

    skip_before_action :load_object, only: [:show]
    before_action :load_sync_status, only: [:index, :show]

    def index
      @items.each { |item| item[:has_sync_status] = true }
      non_saas_app_ids = @input_ids - @items.map { |item| item[:application_id].to_i } # calculating non-saas created apps.
      non_saas_app_ids.each { |id| @items << { application_id: id, has_sync_status: false } }
      render_view(Software::ApplicationSyncStatusBlueprint, @items, :ok, view: :index, root: :application_sync_statuses, meta: @meta)
    end

    def show
      if @item.present?
        @item[:has_sync_status] = true
      else
        @item = { application_id: @input_ids[0], has_sync_status: false }
      end
      render_view(Software::ApplicationSyncStatusBlueprint, @item, :ok, view: :show, root: :application_sync_status, meta: @meta)
    end

    private

    def feature_name
      [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
    end

    # index method action
    def validate_filter_params
      params.permit(Software::ApplicationConstants::SYNC_STATUS_FIELDS, ApiConstants::DEFAULT_PARAMS)
      render_errors({ids: :missing_field}) if params[:ids].blank?
    end

    # show method action
    def validate_url_params
      params.permit(ApiConstants::DEFAULT_PARAMS)
    end

    def load_sync_status
      @input_ids = (@action == :show) ? [params[:id].to_i] : params[:ids].map { |id| id.to_i }.uniq
      render_request_error(:max_application_sync_status, 400) and return if @input_ids.size > Software::ApplicationConstants::MAX_SYNC_STATUS_ITEMS
      response = Software::SaasDiscoveryConnector.new.software_status({params: { applications_list: "#{@input_ids.join(', ')}" }}) # Since "app_id1, app_id2, ..." is the params format for applications_list in FO.
      process_response(response)
    end

    def process_response(response)
      @meta = response[:meta]
      @items = (@meta[:'exit-code'] == 0) ? response[:result][:data] : [] if @action == :index
      @item = (@meta[:'exit-code'] == 0) ? response[:result][:data][0] : {} if @action == :show
    end
  end
end
