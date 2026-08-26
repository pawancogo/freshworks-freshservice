class Fdadmin::FsbotController < Fdadmin::DevopsMainController

  include Fdadmin::ApiCalls

  skip_before_action :verify_signature, only: [:global_endpoint]
  before_action :authenticate, only: [:global_endpoint]

  def global_endpoint
    request_found = false
    Sharding.select_shard_of(AppConfig[:devops_account]) do
      Sharding.run_on_replica do
        Account.find_by(full_domain: AppConfig[:devops_account]).make_current
        params[:fsbot][:devops_account] = AppConfig[:devops_account]
        ticket = Account.current.tickets.find(params[:fsbot][:ticket_id])
        if ticket
          params[:fsbot][:display_id] = ticket.display_id
          request_found = true
          items = ticket.service_requested_items
          unless items.empty?
            params[:fsbot]["custom_fields"] = {}
            items.first[:fields].each do |field|
              #convert all the custom fields to string to avoid mismatch in digest key when date time fields used
              params[:fsbot]["custom_fields"]["#{field[:label].downcase.gsub(' ', '_')}"] = field[:field_value].to_s
            end
            account_id = params[:fsbot]["custom_fields"]["account_id"]
            if account_id
              shardmapping = ShardMapping.fetch_by_account_id account_id
              params[:fsbot]["custom_fields"]["region"] = shardmapping.region if shardmapping
            end
          end
          Account.reset_current_account
        end
      end
    end
    bot_hash_params = params_hash(params[:fsbot])
    Fdadmin::ApiCalls.connect_regional_pod(bot_hash_params, bot_hash_params["custom_fields"]["region"], :post, PodConfig["pod_paths"]["fsbot_endpoint"]) if request_found
    head :ok
  end

  def automate
    if params[:automation] && Rails.env.staging?
      begin
        result = Scripts::FsBot.new().perform(params_hash(params))
        render json: { result: result }, status: 200 and return
      rescue => e
        render json: { result: e.message }, status: 500 and return
      end
    else
      GlobalSidekiqWorker.enqueue(Scripts::FsBot, params)
      head :ok
    end
  end

  private

    def authenticate
      http_auth_header = request.headers['HTTP_AUTHORIZATION']
      basic_auth_match = /Basic (.*)/.match(http_auth_header)
      if !basic_auth_match.blank? && basic_auth_match.length > 1
        api_key_with_x = Base64.decode64(basic_auth_match[1])
        api_key_split = api_key_with_x.split(":")
        begin
          Fdadmin::Authenticator.decode_jwt_token(api_key_split[0])
        rescue => e
          render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } && return
        end
      else
        render json: { message: AUTHORIZATION_HEAD_FAILED_MESSAGE } && return
      end
    end

end