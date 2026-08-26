class Fdadmin::DevopsMainController < ApplicationController

  include Fdadmin::ApiCalls

  skip_around_action :select_shard
  skip_before_action :check_privilege, :set_time_zone, :set_current_account, :set_locale, :check_account_state,
    :check_account_restriction, :ensure_proper_protocol, :check_day_pass_usage, :check_session, :redirect_to_workspace_selection

  before_action :verify_signature
  before_action :check_freshops_subdomain

  private
    def verify_signature
      render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } unless Fdadmin::Authenticator.valid_fdadmin_digest?({ digest: params[:digest], payload: construct_payload })
    end

    def verify_mkp_signature
      render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } unless Fdadmin::Authenticator.valid_mkp_digest?({ digest: params[:digest], payload: construct_payload })
    end

    def verify_kairos_signature
      render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } unless Fdadmin::Authenticator.valid_kairos_digest?({ digest: params[:digest], payload: construct_payload })
    end

    def verify_mkp_or_freshdesk_signature
      if Fdadmin::Authenticator.valid_freshdesk_digest?({ digest: params[:digest], payload: construct_payload })
        @request_source = :freshdesk
        request.env['fdadmin.source'] = 'freshdesk'
        return
      elsif Fdadmin::Authenticator.valid_mkp_digest?({ digest: params[:digest], payload: construct_payload })
        return
      else
        render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE }
      end
    end

    def verify_body_params_signature
      render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } unless Fdadmin::Authenticator.valid_fdadmin_digest?({ digest: params[:body_digest], payload: construct_body_payload })
    end

    def check_freshops_subdomain
      raise ActionController::RoutingError, "Not Found" unless freshops_subdomain?
    end

    def freshops_subdomain?
      FreshopsSubdomains.include?(request.subdomains.first)
    end

    def check_freshops_non_live_subdomain
      NonLiveSubdomains.include?(request.subdomains.first)
    end

    def select_by_parameter
      return params[:account_id] if params[:account_id]
      return params[:domain_name] if params[:domain_name]

      params[:domain]
    end

    def select_master_shard
      Sharding.admin_select_shard_of(select_by_parameter) do
        yield
      end
    end

    def select_slave_shard
      Sharding.admin_select_shard_of(select_by_parameter) do
        Sharding.run_on_replica do
          yield
        end
      end
    end

  def marketplace_v2
    @marketplace_v2 ||= params[:source].present? && params[:source] == 'marketplace_v2'.freeze
  end

  def construct_payload
    payload = ''
    request.query_parameters.each do |key , value |
      payload << "#{key}#{ActiveSupport::Cache.expand_cache_key(value)}" unless (EXCLUDE_DIGEST_PARAMS[params[:source]&.to_sym] || EXCLUDE_DIGEST_PARAMS[:default]).include? key.to_s
    end
    payload.chars.sort.join
  end

  def construct_body_payload
    payload = ''
    request.request_parameters.each do |key , value|
      payload << "#{key}#{ActiveSupport::Cache.expand_cache_key(value)}"
    end
    payload.chars.sort.join
  end
end
