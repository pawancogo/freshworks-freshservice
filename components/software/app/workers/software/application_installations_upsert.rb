# frozen_string_literal: true
module Software
  class ApplicationInstallationsUpsert < AsyncApiJobs::Worker
    sidekiq_options queue: :async_api_public, retry: 0

    private

    def process_upsert_installations(request)
      @response_hash_key_name = :installations
      @success_count = 0
      load_installations(request)
      set_asset_id_by_display_id(request)
      aggregated_response = {installations: []}
      request['installations'].each do |installation|
        response_code, response = '', {}
        app_installation = @installations.find_by(config_item_id: @asset_id_by_display_id[installation['installation_machine_id']])
        if app_installation.blank?
          response_code, response = make_internal_api("/api/channel/device42/applications/#{request['application_id']}/installations", installation, nil)
        else
          response_code, response = make_internal_api("/api/channel/device42/applications/#{request['application_id']}/installations/#{app_installation.id}", installation.except('installation_machine_id'), nil, :put)
        end
        aggregated_response[:installations] << check_response(response_code, response)
      end
      [aggregated_response, @success_count]
    end

    private

    def load_installations(request)
      @installations = Cmdb::Application.find_by(id: request['application_id']).application_installations
    end

    def set_asset_id_by_display_id(request)
      display_ids = request['installations'].map { |installation| installation['installation_machine_id'] }
      @asset_id_by_display_id = Cmdb::ConfigItem.where(display_id: display_ids).each_with_object({}) { |obj, hash| hash[obj.display_id] = obj.id }
    end

    def check_response(response_code, response)
      current_response = {}
      if response_code == 201 || response_code == 200
        current_response['success'] = true
        current_response['installation'] = response['installation']
        @success_count += 1
      else
        current_response['success'] = false
        current_response['errors'] = response['errors']
      end
      current_response
    end
  end
end
