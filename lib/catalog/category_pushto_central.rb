# frozen_string_literal: true

module Catalog
  class CategoryPushtoCentral
    def initialize(params)
      @sub_category_info_detail = params[:sub_category_info_detail]
      @account_id = params[:account]
      @workspace_id = params[:workspace_id]
      @current_user_id = params[:current_user_id]
      @client_ip = params[:client_ip]
    end

    def perform
      init_account_workspace(@account_id, @workspace_id)
      load_user(@current_user_id)
      category_push_to_central
    end

    def category_push_to_central
      begin
        @sub_category_info_detail.each do |category_info|
          category_info = category_info.with_indifferent_access
          unless category_exist?(category_info[:id])
            payload = get_payload(category_info)
            payload[:skip_payload_building] = true
            FreshpipeServices::PushToCentral.new(:central_v2).perform(payload)
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e, account_id: Account.current.id)
      end
    end

    def init_account_workspace(account_id, workspace_id)
      @current_account = Account.fetch_by_id(account_id).make_current
      @current_workspace = Account.current.workspaces.find_by(display_id: workspace_id)
      @current_workspace.make_current
    end

    def load_user(current_user_id)
      @current_user = Account.current.users.find_by(id: current_user_id)&.make_current
      @actor ||= Enrichment::Actor.new()
    end

    def category_exist?(category_id)
      @current_workspace.catalog_categories.find_by(id: category_id)
    end

    def get_payload(category_info)
      {
        service: AppConfig[:app_name],
        account_id: Account.current.id.to_s,
        freshid_account_id: Account.current.freshid_account_id.to_s,
        pod: PodConfig['CURRENT_POD'],
        region: PodConfig['CURRENT_REGION'],
        payload_type: 'catalog_category_destroy',
        payload_version: '1.0.0',
        payload: get_model_payload(category_info)

      }
    end

    def get_model_payload(category_info)
      {
        account_type: Account.current.mode,
        cloud_type: ::Account.current.cloud_type,
        accept: true,
        mkp_accept: true,
        model: 'Catalog::Category',
        actor: load_user_info,
        action: 'destroy',
        action_epoch: Time.now.utc.to_f,
        event_timestamp: Time.now.utc.iso8601(3),
        changes: {model_changes: {}, system_changes: [], misc_changes: {}},
        uuid: get_event_uuid,
        product_push_timestamp: Time.zone.now,
        account_full_domain: Account.current.full_domain,
        event_info:get_even_info,
        model_properties: get_model_properties(category_info),
        associations: {}
      }
    end

    def get_even_info
      {
        ip_address: @client_ip,
        message_uuid: get_event_uuid,
        service: 'fs-itildesk',
        approvals_writes_to_service_enabled: Account.current.approvals_writes_to_service?,
        itsm_approvals_cancellation_enabled: Account.current.try(:itsm_cancel_approvals?),
        api_to_central: false
      }
    end

    def get_model_properties(category_info)
      {
        id: category_info[:id],
        created_at: category_info[:created_at],
        updated_at: category_info[:updated_at],
        name: category_info[:name],
        workspace_id: category_info[:workspace_id],
        position: category_info[:position],
        visibility: category_info[:visibility],
      }
    end

    def load_user_info
      {
        id: @actor.id,
        name: @actor.name,
        type: @actor.type
      }
    end

    def get_event_uuid
      UUIDTools::UUID.timestamp_create.hexdigest
    end
  end
end
