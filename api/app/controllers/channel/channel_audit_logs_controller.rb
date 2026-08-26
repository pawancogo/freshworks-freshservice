# frozen_string_literal: true
class Channel::ChannelAuditLogsController < ChannelController
  skip_before_action :load_object
  include ReadsToSlave

  def webhook
    Rails.logger.debug { "webhook audit export - #{params}" }
    token = HashUtil.jwt_decode(params['token'])

    SidekiqWorker.enqueue(ExportAudit, params.merge!({
      webhook: true, portal: current_portal.name, current_user_id: token[:current_user_id]
    }))

    head :ok
  rescue => e
    Rails.logger.error("Error while decoding audit log webhook token for account - #{request.host}, Message - #{e.message}")
    render_request_error(:bad_request, 400)
  end

  private

  def force_jwt_auth_except_actions
    %w[webhook]
  end
end
