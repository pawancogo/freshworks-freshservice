# frozen_string_literal: true
module Csat
  module SurveyServHelper
    def module_type
      nil
    end

    def survey_module
      return unless module_type
      module_config&.dig(:survey_module)
    end

    def privileges_map
      module_config&.dig(:privileges_map) || Constants::PRIVILEGES_MAP
    end

    def module_config
      return unless module_type
      Constants::MODULE_CONFIG[module_type.to_sym]
    end

    def survey_serv_claims
      claims = {
        account_id: account_id || current_account.id,
        organisation_id: organisation_id,
        is_user_authenticated: true,
        has_edit_privilege: true,
        sub: SURVEY_SERV_CONFIG[:client_id]
      }
      claims[:module] = survey_module if survey_module.present?
      claims
    end

    def survey_privileges(workspace_id)
      return privileges_map.keys if current_user.system_user? || skip_user_privilege?
      privileges_map.keys.select { |action| privileges_map[action].any? { |privilege| current_user.privilege?(privilege, options: { workspace_id: workspace_id }) } }
    end

    def skip_user_privilege?
      defined?(request_params) && request_params.dig(:skip_user_privilege)
    end

    def assign_workspace_privileges(result, workspace_id)
      result[workspace_id.to_s] = {
        has_edit_privilege: true,
        privileges: survey_privileges(workspace_id)
      }
    end

    def pro_enterprise_account?
      [SubscriptionPlan::SUBSCRIPTION_PLANS[:enterprise], SubscriptionPlan::SUBSCRIPTION_PLANS[:pro]].include?(Account.current.subscription_from_cache.plan_name)
    end

    def payload_with_user_privileges(workspace_id: current_workspace_display_id)
      system_user_set = set_system_user # set system user if current user is nil
      payload = survey_serv_claims
      payload[:subscription_plan] = Account.current.subscription_from_cache.plan_name.downcase
      add_workspace_privileges(payload, workspace_id) if workspace_id.present?
      payload
    ensure
      reset_system_user(system_user_set)
    end

    def add_workspace_privileges(payload, current_workspace_id)
      payload[:workspaces] = {}
      if require_global_privileges?(current_workspace_id)
        is_global_ws_privilege_set = true
        assign_workspace_privileges(payload[:workspaces], Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end
      assign_workspace_privileges(payload[:workspaces], current_workspace_id)
      update_global_workspace_privilege(payload, current_workspace_id) if is_global_ws_privilege_set && !skip_user_privilege?
    end

    def require_global_privileges?(current_workspace_id)
      !current_workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) && (current_user.workspace_privileges_from_cache.key?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) || skip_user_privilege?)
    end

    def update_global_workspace_privilege(payload, current_workspace_id)
      source_privileges = payload[:workspaces].dig(current_workspace_id.to_s, :privileges)
      updated_privileges = source_privileges & Constants::GLOBAL_PRIVILEGES
      current_global_privileges = payload[:workspaces][Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s][:privileges]
      payload[:workspaces][Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s][:privileges] = (current_global_privileges + updated_privileges).uniq
    end

    def current_workspace_display_id
      (defined?(request_params) && request_params.dig(:workspace_id)) || Workspace.current.display_id
    end

    def set_system_user
      return unless User.current.nil?
      Account.current.system_user_from_cache.make_current
      true
    end

    def reset_system_user(system_user_set)
      User.reset_current_user if system_user_set
    end

    def render_failure_response(response)
      log_with_tags("acc:#{account_id || current_account.id}, status: #{response.status}, body:#{response.body}")
      return { success: false } if response.status.between?(400, 499)
      raise StandardError.new(:service_unavailable)
    end

    def log_with_tags(msg)
      Rails.logger.tagged('csat') { Rails.logger.info(msg) }
    end

    def make_client_request(body: nil, config_endpoint_key:, method:, payload: nil, params: nil, placeholder_url_params: {}, headers: {}, multipart: false)
      Proxy.new(
        body: body,
        config_keys: config_endpoint_key,
        request_method: method,
        payload: payload,
        params: params,
        placeholder_url_params: placeholder_url_params,
        headers: headers,
        multipart: multipart,
      ).call
    end

    def make_client_request_worker(body: nil, config_endpoint_key:, method:, payload: nil, params: nil, placeholder_url_params: {}, headers: {}, multipart: false, retry_count: 0)
      response = make_client_request(
        body: body,
        config_endpoint_key: config_endpoint_key,
        method: method,
        payload: payload,
        params: params,
        placeholder_url_params: placeholder_url_params,
        headers: headers,
        multipart: multipart
      )
      return response unless response.status.eql?(429)
      if retry_count.to_i < Constants::MAX_RETRY_WORKER_COUNT
        log_with_tags("SurveyServ API retry_count: #{retry_count}, account_id: #{Account.current.id}, config_endpoint_key: #{config_endpoint_key}, headers: #{response.headers}")
        retry_delay = calculate_retry_delay(response)
        SidekiqWorker.enqueue_at(
          retry_delay, SurveyServRetryApiWorker,
          body: body,
          config_endpoint_key: config_endpoint_key,
          method: method,
          payload: payload,
          params: params,
          placeholder_url_params: placeholder_url_params,
          headers: headers, multipart: multipart, retry_count: retry_count
        )
      else
        log_with_tags("SurveyServ API rate limit exceeded, maximum retries (#{Constants::MAX_RETRY_WORKER_COUNT}) reached, job failed for account #{Account.current.id}, status: #{response.status}, body:#{response.body}, config_endpoint_key: #{config_endpoint_key}, payload: #{payload}, params: #{params}, placeholder_url_params: #{placeholder_url_params}")
      end
      response
    end

    def calculate_retry_delay(response)
      retry_after_seconds = response.headers['retry-after']&.to_i || response.headers['Retry-After']&.to_i
      if retry_after_seconds && retry_after_seconds > 0
        # Apply randomization that only adds more time (30-90 additional seconds)
        # This ensures we always get at least retry_after + 30, but could get up to retry_after + 90
        additional_random_seconds = rand(30..90)
        total_delay_seconds = retry_after_seconds + additional_random_seconds
        total_delay_seconds.seconds.from_now
      else
        rand(1..5).minutes.from_now
      end
    end

    def organisation_id
      current_account&.organisation&.id || Constants::DEFAULT_FRESH_ID
    end

    def headers
      h = { 'ss-workspace-id' => workspace_ids }
      h['ss-module'] = survey_module if survey_module.present?
      h
    end

    def workspace_ids
      current_workspace_display_id.to_s
    end

    def construct_survey_scheduled_placeholders
      user_placeholder_options = Account.current.contact_form.public_contact_fields_from_cache.each_with_object([]) do |user_field, result|
        field_name, placeholder = case user_field.name
        when 'department'
          [ 'department_names', '{{department_names}}' ]
        when 'reporting_manager'
          ['reporting_manager', "{{contact.reporting_manager.name}}" ]
        when 'time_format', 'location_id', 'department_head', 'change_department_head', 'vip_user', 'language'
          [ user_field.name, "{{#{user_field.name}}}" ]
        else
          [ user_field.name, "{{contact.#{user_field.name}}}" ]
        end
        label = user_field.name.eql?('vip_user') ? I18n.t('itil.requesters.vip_user') : user_field.label
        result << { id: field_name, name: label, placeholder: placeholder }
      end
      user_name = Account.current.msp_enabled? ? I18n.t('admin.automation_summary.contact_name') : I18n.t('user_name')
      user_placeholder_options << { id: 'name', name: user_name, placeholder: '{{contact.name}}' }
      [
        { id: 'user', name: I18n.t('admin.workflow.placeholders.user_fields'), options: user_placeholder_options },
        { id: 'helpdesk', name: I18n.t('admin.placeholders.helpdesk'), options: [{ id: 'helpdesk_name', name: I18n.t('dispatch.helpdesk_name'), placeholder: '{{service_desk_name}}' }]}
      ]
    end

    def construct_survey_transactional_placeholders
      placeholders = ticket_placeholders
      ticket_fields_placeholders = external_ticket_fields_placeholders({}, false)[:ticket_fields]
      ticket_content_field_placeholders('ticket', ticket_fields_placeholders)
      convert_to_survey_placeholder_format(WorkspaceStrategies::Helpers::SurveyHelper.fetch(:placeholder_data, placeholders, ticket_fields_placeholders))
    end

    def convert_to_survey_placeholder_format(placeholders)
      placeholders.map do |key, option|
        next if option.blank?
        {
          id: key,
          name: I18n.t("admin.placeholders.#{key}"),
          options: flatten_placeholder_options(option)
        }
      end.compact
    end

    def flatten_placeholder_options(options)
      options.flat_map do |option|
        id, name, placeholder = option[3], option[1], option[0]
        nested_index = option.index { |item| item.is_a?(Hash) && item.key?(:nested) }
        if nested_index
          nested_options = option[nested_index][:nested]
          [{
            id: id,
            name: name,
            placeholder: placeholder
          }] + flatten_placeholder_options(nested_options)
        else
          {
            id: id,
            name: name,
            placeholder: placeholder
          }
        end
      end
    end

    def upload_survey_images(survey_id)
      upload_logo(survey_id) && upload_favicon(survey_id)
    end

    def upload_logo(survey_id)
      image_file = WorkspaceStrategies::Helpers::SurveyHelper.fetch('portal').logo_url_from_cache
      return true if image_file.blank?

      upload_survey_image(survey_id, Constants::IMAGE_TYPE_SURVEY_LOGO, image_file)[:success]
    end

    def upload_favicon(survey_id)
      image_file = WorkspaceStrategies::Helpers::SurveyHelper.fetch('favicon_url')
      return true if image_file.blank?

      upload_survey_image(survey_id, Constants::IMAGE_TYPE_FAVICON, image_file)[:success]
    end

    def upload_survey_image(survey_id, image_type, image_file)
      filename = File.basename(image_file.split('?').first)  # ignore query params

      params = {survey_id: survey_id, image_type: image_type, image_file: image_file, mime_type: MIME::Types.type_for(filename).first.content_type, filename: filename }
      SurveyService.call(action: :upload_image, params: params)
    end

    def get_image_content(image_file)
      begin
        image_io = URI(image_file).hostname.present? ? URI(image_file) : URI::join(asset_host_url, image_file)
        return image_io.read
      rescue OpenURI::HTTPError => e
        Rails.logger.info("Could not find image at URL: #{image_file} (exc: #{e.message}), exiting safely...")
        return
      end
    end
  end
end
