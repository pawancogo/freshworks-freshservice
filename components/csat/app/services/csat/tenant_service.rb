# frozen_string_literal: true

module Csat
  class TenantService < ::ApplicationService
    include SurveyServHelper
    attr_reader :action, :account_id, :org_id, :is_seed_data, :user_id, :module_type

    # seed_data param should be sent as false for existing accounts while creating tenant
    def initialize(action:, account_id: nil, org_id: nil, is_seed_data: true, user_id: nil, module_type: nil)
      @action = action
      @account_id = account_id
      @org_id = org_id
      @is_seed_data = is_seed_data
      @user_id = user_id
      @module_type = module_type
    end

    def call
      safe_send(action)
    end

    private

    def account_create
      response = tenant_create
      status = response.status
      if status.eql?(201)
        log_with_tags("Account: #{current_account.id}, Survey serv tenant creation success")
        SidekiqWorker.enqueue(
          FixtureWorker,
          { workspace_id: WorkspaceStrategies::Helpers::SurveyHelper.fetch('seed_workspace_id') }
        ) if is_seed_data && !current_account.cloned_account?
        return { success: true }
      else
        log_info = "Tenant creation failed for Account: #{current_account.id}, organisation_id: #{current_account.organisation&.id}, status: #{status}, body: #{response.body}"
        log_with_tags(log_info)
        raise StandardError, log_info
      end
    end

    def tenant_create
      make_client_request(
        body: tenant_create_request_body,
        config_endpoint_key: :tenants,
        payload: survey_serv_claims,
        method: 'post'
      )
    end

    def account_domain_update
      response = make_client_request(
        config_endpoint_key: :tenants_mine,
        payload: survey_serv_claims,
        method: 'get')
      if response.status.eql?(200)
        tenant_body = response.body
        request_body = {
          'custom_domain' => "https://#{current_account.full_domain}",
          'survey_limit_info' => {},
          'contact_settings' => {}
        }
        response = make_client_request(
          body: tenant_body.deep_merge(request_body),
          config_endpoint_key: :tenants_mine,
          payload: survey_serv_claims,
          method: 'put')
        return { success: true } if response.status.eql?(200)
      end
      render_failure_response(response)
    end

    def account_delete
      response = make_client_request(
        config_endpoint_key: :tenants_mine,
        payload: survey_serv_claims,
        params: { hard: true },
        method: 'delete')
      return { success: true } if response.status.eql?(202)
      render_failure_response(response)
    end

    def org_transfer
      new_org_id = current_account.organisation&.id.to_s
      account_id = current_account.id.to_s
      body = {
        'external_account_id' => account_id,
        'external_organization_id' => new_org_id
      }
      log_with_tags("Account: #{account_id}, Survey serv org transfer info, old_org_id: #{org_id}, body: #{body}")
      response = make_client_request(
        body: body,
        config_endpoint_key: :tenants_transfer_org,
        payload: survey_serv_claims,
        method: 'put'
      )
      if response.status.eql?(200)
        log_with_tags("Account: #{account_id}, Survey serv org transfer success, old_org_id: #{org_id}, new_org_id: #{new_org_id}")
        return { success: true }
      end
      render_failure_response(response)
    end

    def onboard_risk_module
      org_id = current_account.organisation&.id.to_s
      account_id = current_account.id.to_s
      body = {
        'external_account_id' => account_id,
        'external_organization_id' => org_id,
        'modules' => [{
                        'name' => 'risk',
                        'active' => true
                      }],
      }
      log_with_tags("Account: #{account_id}, Survey serv onboard to risk module, body: #{body}")
      response = make_client_request(
        body: body,
        config_endpoint_key: :tenants_mine,
        payload: survey_serv_claims,
        method: 'put'
      )
      if response.status.eql?(200)
        log_with_tags("Account: #{account_id}, Survey serv onboard to risk module success, account_id: #{account_id}")
        return { success: true }
      end
      render_failure_response(response)
    end

    def create_session
      render_create_session_response(make_client_request(
        config_endpoint_key: :sessions,
        payload: survey_serv_claims.merge({ user_id: current_user.id }),
        method: 'post'))
    end

    def delete_user_session
      response = make_client_request(
        config_endpoint_key: :user_session,
        placeholder_url_params: { userId: user_id },
        payload: survey_serv_claims,
        method: Csat::Constants::HTTP_DELETE
      )
      if response.status.eql?(200)
        Rails.logger.info "Account => #{account_id}, User => #{user_id} Survey Serv session logged out"
      else
        render_failure_response(response)
      end
    end

    def render_create_session_response(response)
      return render_failure_response(response) unless response.status.eql?(201)
      payload = payload_with_user_privileges
      payload[:session_id] = response.body['session_id']
      payload[:user_id] = current_user.id
      payload[:global_workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
      payload[:primary_workspace_id] = Workspace.primary_workspace_display_id.to_s
      payload[:freddy_enabled_features] = ['all'].to_json if current_account.survey_assist_enabled? && current_account.freddy_copilot_addon? && current_user.privilege?(:survey_assist)
      payload[:is_user_token] = true
      payload[:module] = module_type.to_s if module_type.present?
      { survey_token: JWT.encode(payload, SURVEY_SERV_CONFIG[:client_secret], 'HS512') }
    end

    def organisation_id
      org_id || super
    end

    def tenant_create_request_body
      body = { 'custom_domain': "#{Constants::HTTPS}://#{current_account.full_domain}" }
      return body unless current_account.itsm_change_risk_survey?
      body.merge('modules' => [{
                                 'name' => 'risk',
                                 'active' => true
                               }])
    end
  end
end
