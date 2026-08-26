# frozen_string_literal: true
module Software
  class SaasDiscoveryController < Software::ApplicationController
    include Software::RequireFeatureChecksConcern
    include Admin::SaasManagementHelper
    include Software::SaasDiscoveryConstants
    include ReadsToSlave

    skip_before_action :load_object, only: [:sync_now, :overview]

    before_action :load_objects, only: [:index]
    before_action :validate_params, only: [:sync_now]

    def index
      render_view(Software::SaasDiscoveryBlueprint, @items, :ok, view: :private_index, root: :sync_statuses, meta: @meta)
    end

    def sync_now
      do_sync_now
      render_base_error(:internal_error, 500, {message: 'Error while triggering sync'}) and return if @item.blank?
      render_view(Software::SaasDiscoveryBlueprint, @item, :ok, view: :private_sync_now, root: :sync_status, meta: @meta)
    end

    def overview
      load_overview
      render_base_error(:internal_error, 500, {message: 'Error while fetching sync status overview'}) and return if @items.nil?
      render_view(Software::SaasDiscoveryBlueprint, @items, :ok, view: :overview, root: :overview, meta: @meta)
    end

    private

    def feature_name
      [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
    end

    def load_objects
      @saas_discovery_connector = Software::SaasDiscoveryConnector.new
      response = @saas_discovery_connector.index({params: index_filter})
      @meta = response[:meta]
      @meta['integrations'] = []
      statuses = (@meta[:'exit-code'] == 0) ? response[:result][:data] : []
      @items = []
      statuses.each do |status|
        process_sync_status(status)
        @items << status
      end
      load_meta(response[:result])
    rescue => e
      Rails.logger.info("SaaS sync status exception while load sync statuses for account_id #{Account.current.id}. #{e.message} - #{e.backtrace}")
      NewRelic::Agent.notice_error(e)
      render_base_error(:internal_error, 500, {message: 'Error while fetching sync status'})
    end

    def load_overview
      response = Software::SaasDiscoveryConnector.new.overview
      @meta = response[:meta]
      statuses = (@meta[:'exit-code'] == 0) ? response[:result][:data] : {}
      @items = []
      process_overview(statuses) if statuses.present?
      @meta['status_count'] = response[:result][:status_count]
    rescue => e
      Rails.logger.info("SaaS sync status exception while load sync overview for account_id #{Account.current.id}. #{e.message} - #{e.backtrace}")
      NewRelic::Agent.notice_error(e)
    end

    def load_meta(result)
      result[:integrations].each do |integration_id|
        @meta['integrations'] << { id: integration_id.downcase, display_name: Software::SaasDiscoveryConstants::FO_APP_ID_VS_APP_NAME[integration_id.downcase] }
      end
      @meta['integrations'] = @meta['integrations'].uniq { |integration| integration[:display_name] }
      @meta['status_count'] = result[:status_count]
    end

    def process_overview(statuses)
      [Software::SaasDiscoveryConstants::STATUS_MAPPING[:in_progress].downcase, Software::SaasDiscoveryConstants::STATUS_MAPPING[:incomplete].downcase, Software::SaasDiscoveryConstants::STATUS_MAPPING[:failed].downcase].each do |status_group|
        @items += statuses[status_group.to_sym]
      end
    end

    def index_filter
      filter = {}
      filter[:integration] = params[:integration] if params[:integration].present?
      filter[:status] = params[:status] if params[:status].present?
      filter
    end

    def validate_filter_params
      index_private_fields = Software::SaasDiscoveryConstants::INDEX_API_FILTER_FIELDS
      params[:status] = params[:status].upcase if params[:status].present? # for testing...
      params.permit(ApiConstants::DEFAULT_INDEX_FIELDS, index_private_fields)
      @filter = Software::SaasDiscoveryValidation.create(params)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def validate_params
      sync_now_fields = Software::SaasDiscoveryConstants::SYNC_NOW_FIELDS
      params[cname].permit(ApiConstants::DEFAULT_PARAMS, sync_now_fields)
      @filter = Software::SaasDiscoveryValidation.create(params)
      render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
    end

    def current_step(status)
      current_step = Software::SaasDiscoveryConstants::CONFIG_STEPS[0].to_s
      Software::SaasDiscoveryConstants::CONFIG_STEPS.each do |step|
        current_step = step.to_s if Software::SaasDiscoveryConstants::STATUS_PARAMS.include? status[step]
      end
      current_step
    end

    def do_sync_now
      response = post_sync_now
      @meta = response[:meta]
      @item = (@meta[:'exit-code'] == 0) ? response[:result][:data] : {}
      process_sync_status(@item) if @item.present?
    rescue => e
      Rails.logger.info("SaaS sync status exception while sync_now account_id #{Account.current.id} and config_id #{params[:config_id]} and integration: #{params[:integration]}. #{e.message} - #{e.backtrace}")
      NewRelic::Agent.notice_error(e)
    end

    def post_sync_now
      payload = {
        config_id: params[:config_id],
        action: 'saas_overview_sync_req',
        integration: params[:integration]
      }
      @saas_discovery_connector = Software::SaasDiscoveryConnector.new
      @saas_discovery_connector.sync_now({body: payload})
    end

    def process_sync_status(status)
      status[:current_step] = current_step(status)
      status[:error_report_available] = @saas_discovery_connector.error_report_available?(status)
    end
  end
end
