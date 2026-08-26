# frozen_string_literal: true
module Groups
  module ChannelAssociation
    config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
    SERVICE_CONFIGS = config[:service_configs]

    def channel_association_callback(model_params)
      if model_params[:channel] == 'slack'
        perform_slack_event_callback(model_params)
      elsif model_params[:channel] == 'msteams'
        perform_ms_team_event_callback(model_params)
      end
    end

    def perform_slack_event_callback(model_params)
      restrcited_group_slack_association_notify(model_params)
    end

    def perform_ms_team_event_callback(model_params)
      restrcited_group_ms_team_association_notify(model_params)
    end

    def restrcited_group_slack_association_notify(model_params)
      return unless account.secret_groups_enabled? && restricted?
      admin_and_leader_agents = account.admin_task_agents.map(&:email) + leaders.map(&:email)
      changed_attributes = { performed_by:  model_params[:performed_by] || User.current }
      changed_attributes[:team_name] = model_params[:channel_name]
      if model_params[:associated]
        if model_params[:already_associated]
          changed_attributes[:action_key] = 'slack_associated_grp_marked_restricted'
        else
          changed_attributes[:action_key] = 'group_associated_to_slack_info'
        end
        subject = 'mailer_notifier.security_notification.group_associated_to_slack_subject'
      else
        changed_attributes[:action_key] = 'group_disassociated_from_slack_info'
        subject = 'mailer_notifier.security_notification.group_disassociated_from_slack_subject'
      end
      notify_admins(self, subject, 'agent_group_restricted_changed', changed_attributes, {to_emails: admin_and_leader_agents})
    end

    def restrcited_group_ms_team_association_notify(model_params)
      return unless account.secret_groups_enabled? && restricted?
      admin_and_leader_agents = account.admin_task_agents.map(&:email) + leaders.map(&:email)
      changed_attributes = { performed_by: User.current }
      changed_attributes[:team_name] = model_params[:team_name]
      if model_params[:associated]
        if model_params[:already_associated]
          changed_attributes[:action_key] = 'ms_team_associated_grp_marked_restricted'
        else
          changed_attributes[:action_key] = 'group_associated_to_ms_team_info'
        end
        subject = 'mailer_notifier.security_notification.group_associated_to_ms_team_subject'
      else
        changed_attributes[:action_key] = 'group_disassociated_from_ms_team_info'
        subject = 'mailer_notifier.security_notification.group_disassociated_from_ms_team_subject'
      end
      notify_admins(self, subject, 'agent_group_restricted_changed', changed_attributes, {to_emails: admin_and_leader_agents})
    end

    # rubocop:disable Metrics/AbcSize
    def msteam_channel_converted_to_restricted
      begin
        bot_end_point = Integrations::OauthHelper::get_oauth_keys('msteams').symbolize_keys!
        url = "#{bot_end_point[:bot_url]}/fs/group_associated_to_ms_team_check"
        connection = Faraday.new(
          headers: {'Content-Type' => 'application/json'},
          request: { timeout: 10, open_timeout: 5 },
          ssl: {verify: false, verify_depth: 5})
        response = connection.get do |req|
          req.url(url)
          req.params.update({group_id: id, tenant_id: @ms_team_config.configs[:inputs]['tenant_id']})
          yield req if block_given?
        end
        Rails.logger.debug("#GET #{url} -- #{response.status} #{response.body}")
        result = JSON.parse(response.body)
        return if !(result && result['associated'])
        result.symbolize_keys!
        result[:already_associated] = true
        result[:channel] = 'msteams'.freeze
        restrcited_group_ms_team_association_notify(result)
      rescue Exception => e
        Rails.logger.error "Error while MS team channel convert to restriction -> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
      end
    end

    # :nocov:
    def slack_channel_converted_to_restricted
      slack_end_point = "#{SERVICE_BOT_CONFIG[:freshconnect][:host]}/api/v3/products/-/accounts/#{account_id}/group-channels/-?group_id=#{id}"
      method = :get
      jwt_payload = {
                      'product' => 'freshservice',
                      'product_account_domain' => account.full_domain,
                      "user_email": User.current.email,
                      'exp' => 1.hour.from_now.to_i
                    }
      headers = {
                  'Authorization' => JWT.encode(jwt_payload, SERVICE_BOT_CONFIG[:freshconnect][:jwt_secret]),
                  'Content-Type' => 'application/json'
                }
      newrelic_begin_rescue do
        response = ServiceHelpers::ServiceClient.new(headers, nil.to_json, method.to_sym, slack_end_point, :freshconnect).make_request
        json_response = response.present? ? JSON.parse(response) : {}
        response = json_response.dig('data')
        if response.present?
          notify_params = {}
          notify_params[:already_associated] = response.present?
          notify_params[:associated] = response.present?
          notify_params[:channel_name] = response['item']['realm_channel_name']
          notify_params[:channel] = 'slack'.freeze
          restrcited_group_slack_association_notify(notify_params)
        end
      end
    end
    # rubocop:enable Metrics/AbcSize
    # :nocov:
  end
end
