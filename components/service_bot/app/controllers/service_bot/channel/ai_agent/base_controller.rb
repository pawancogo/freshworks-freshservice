# frozen_string_literal: true

module ServiceBot
  module Channel
    module AiAgent
      class BaseController < ServiceBot::ApplicationController
        RESPONSE_TEMPLATE = '/response'
        LOG_TAG = '[AiAgentDeploy]'

        DEPLOY_SERVICE_MAP = {
          'support_portal' => 'ServiceBot::AiAgent::Deploy::SupportPortal',
          'SLACK'          => 'ServiceBot::AiAgent::Deploy::Slack',
          'MS_TEAMS'       => 'ServiceBot::AiAgent::Deploy::Msteams'
        }.freeze

        CHANNEL_NORMALIZER = {
          'slack' => 'SLACK',
          'ms_teams' => 'MS_TEAMS'
        }.freeze

        attr_reader :captured_channel

        skip_before_action :check_privilege, :ensure_proper_protocol, :verify_authenticity_token,
                           :load_object, :build_object, raise: false

        # api_current_user (in ApiApplicationController) deletes params[:channel] during auth.
        # Capture and normalize it before auth runs so deploy_service_class can resolve the channel.
        prepend_before_action :capture_channel_from_params

        before_action :check_chat_ai_agent_feature
        before_action :validate_deploy_params, only: [:save_draft, :deploy, :update_deploy, :undeploy]

        rescue_from StandardError, with: :handle_unhandled_error
        rescue_from ActiveRecord::RecordNotFound, with: :handle_not_found
        rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid
        rescue_from ActionController::BadRequest, with: :handle_bad_request

        def channels
          respond_with_payload(channels_config.call, status: :ok)
        end

        def channel_instances
          respond_with_payload(channels_config.channel_instances(params[:channel_type]), status: :ok)
        end

        def users
          respond_with_payload({ users: user_search_service.call }, status: :ok)
        end

        def deployment_state
          active_mappings = Account.current.ai_agent_channel_mappings
                                   .joins(:ai_agent)
                                   .where(ai_agents: { agent_id: agent_id })
                                   .active
                                   .to_a

          respond_with_payload({
            agent_id: agent_id,
            has_active_deployments: active_mappings.any?,
            active_deployments_count: active_mappings.size,
            active_channels: active_mappings.map { |mapping| deployment_state_channel_payload(mapping) },
            evaluated_at: Time.current.utc.iso8601
          }, status: :ok)
        end

        def save_draft
          Rails.logger.info("#{LOG_TAG} #{captured_channel}#save_draft - agent_id=#{agent_id}, instance=#{channel_instance_id}")
          render_deploy_ok(deploy_service.save_draft)
        rescue ActiveRecord::RecordNotFound
          render_error('AI Agent not found', :not_found)
        end

        def deploy
          Rails.logger.info("#{LOG_TAG} #{captured_channel}#deploy - agent_id=#{agent_id}, instance=#{channel_instance_id}")
          render_deploy_ok(deploy_service.deploy)
        rescue ActiveRecord::RecordNotFound
          render_error('AI Agent not found', :not_found)
        end

        def update_deploy
          Rails.logger.info("#{LOG_TAG} #{captured_channel}#update_deploy - agent_id=#{agent_id}, instance=#{channel_instance_id}")
          render_deploy_ok(deploy_service.update_deploy)
        rescue ActiveRecord::RecordNotFound
          render_error('Channel mapping not found', :not_found)
        end

        def undeploy
          Rails.logger.info("#{LOG_TAG} #{captured_channel}#undeploy - agent_id=#{agent_id}, instance=#{channel_instance_id}")
          render_deploy_ok(deploy_service.undeploy)
        rescue ActiveRecord::RecordNotFound
          render_error('Channel mapping not found', :not_found)
        end

        protected

        def respond_with_payload(payload, status: :ok)
          @response_data = payload
          render RESPONSE_TEMPLATE, status: status
        end

        def render_deploy_ok(data)
          payload = data.is_a?(Hash) ? data : { data: data.to_s }
          respond_with_payload(payload, status: :ok)
        end

        def render_error(message, status = :unprocessable_entity)
          respond_with_payload({ error: message }, status: status)
        end

        def render_custom_error(error)
          respond_with_payload({ error: error.message, error_type: error.code, message: error.message }, status: error.status)
        end

        def render_custom_errors(validator)
          respond_with_payload({ errors: validator.errors.full_messages }, status: :bad_request)
        end

        private

        def check_chat_ai_agent_feature
          return if Account.current.chat_ai_agent_studio_enabled?

          respond_with_payload({ error: 'Feature not enabled' }, status: :forbidden)
        end

        def handle_not_found(exception)
          Rails.logger.warn("[AiAgentDeploy] RecordNotFound: #{exception.message}")
          respond_with_payload({ error: 'Resource not found' }, status: :not_found)
        end

        def handle_record_invalid(exception)
          record = exception.record
          if record.is_a?(AiAgentChannelMapping) && channel_instance_already_deployed_error?(record)
            handle_channel_instance_already_deployed(record)
          else
            Rails.logger.warn("[AiAgentDeploy] RecordInvalid: #{exception.message}")
            respond_with_payload({ error: 'Validation failed', errors: record.errors.full_messages }, status: :unprocessable_entity)
          end
        end

        def channel_instance_already_deployed_error?(record)
          record.errors.any? { |e| e.attribute == :base && e.type == :channel_instance_already_deployed }
        end

        def handle_channel_instance_already_deployed(record)
          error = record.errors.find { |e| e.type == :channel_instance_already_deployed }
          Rails.logger.warn("[AiAgentDeploy] ChannelInstanceAlreadyDeployed: #{error&.message}")
          respond_with_payload({
            error: 'Channel instance already deployed',
            message: error&.message.presence || 'Another agent is already deployed to this channel instance',
            deployed_agent: { id: error&.options&.dig(:deployed_agent_id), name: error&.options&.dig(:deployed_agent_name) }
          }, status: :conflict)
        end

        def handle_bad_request(exception)
          respond_with_payload({ error: exception.message }, status: :bad_request)
        end

        def handle_unhandled_error(exception)
          Rails.logger.error("[AiAgentDeploy] #{exception.class}: #{exception.message}\n#{exception.backtrace&.first(10)&.join("\n")}")
          respond_with_payload({ error: 'Request failed' }, status: :internal_server_error)
        end

        def validate_deploy_params
          return if validator.valid?

          respond_with_payload({ errors: validator.errors.full_messages }, status: :bad_request) && return
        end

        def validator
          @validator ||= ServiceBot::Validators::AiAgentDeployValidation.new(deploy_params)
        end

        def deploy_params
          @deploy_params ||= ActionController::Parameters.new(build_deploy_params_hash).permit!
        end

        def build_deploy_params_hash
          {
            channel: captured_channel,
            channel_instance_id: params[:instance_id].presence || params[:channel_instance_id].presence,
            testing_mode: params[:testing_mode],
            agent_status: params[:agent_status],
            testing_group: params[:testing_group].presence,
            launched_channels: params[:launched_channels].presence
          }.compact
        end

        def agent_id
          params[:agent_id]
        end

        def capture_channel_from_params
          channel_name = params[:channel].presence
          @captured_channel = CHANNEL_NORMALIZER.fetch(channel_name, channel_name)
        end

        def channel_instance_id
          deploy_params[:channel_instance_id]
        end

        def channels_config
          @channels_config ||= ServiceBot::AiAgent::ChannelsConfig.new
        end

        def user_search_service
          @user_search_service ||= ServiceBot::AiAgent::Services::UserSearchService.new(
            search_term: params[:name],
            limit: params[:limit]
          )
        end

        def deploy_service
          @deploy_service ||= deploy_service_class.new(
            ai_agent_id: agent_id,
            instance_id: channel_instance_id,
            params: deploy_params
          )
        end

        def deploy_service_class
          klass_name = DEPLOY_SERVICE_MAP[captured_channel]
          raise ActionController::BadRequest, "Unknown channel: #{captured_channel.inspect}" unless klass_name

          klass_name.constantize
        end

        def deployment_state_channel_payload(mapping)
          {
            mapping_id: mapping.id,
            channel: mapping.channel,
            channel_instance_id: mapping.channel_instance_id,
            status: mapping.status,
            deployment_status: mapping.deployment_status,
            testing_mode: mapping.testing_mode,
            deployed_at: mapping.deployed_at,
            deployed_by: mapping.deployed_by
          }
        end

        def update_mapping_launched_channels(channel_type)
          return if params[:agent_id].blank? || params[:launched_channels].blank?

          mapping = find_mapping_for_launched_channels(channel_type)
          return unless mapping

          mapping.launched_channels = params[:launched_channels]
          mapping.save!
        rescue StandardError => e
          Rails.logger.error(
            "#{LOG_TAG} update_mapping_launched_channels failed: " \
            "agent_id=#{params[:agent_id]} channel=#{channel_type} " \
            "instance_id=#{params[:instance_id]} error=#{e.message}"
          )
        end

        def find_mapping_for_launched_channels(channel_type)
          normalized = CHANNEL_NORMALIZER.fetch(channel_type, channel_type)
          ai_agent = Account.current.ai_agents.find_by(agent_id: params[:agent_id])
          return unless ai_agent

          Account.current.ai_agent_channel_mappings.find_by(
            ai_agent_id: ai_agent.id,
            channel: normalized,
            channel_instance_id: params[:instance_id]
          )
        end

        def private_api_user_check?
          true
        end
      end
    end
  end
end
