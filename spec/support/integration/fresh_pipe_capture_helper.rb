# frozen_string_literal: true

# Captures +FreshPipe+ jobs enqueued via +LoadBalancedSidekiqWorker.enqueue+ for assertions in request specs.
module Integration
  module FreshPipeCaptureHelper
    def reset_fresh_pipe_captures!
      (@fresh_pipe_captures ||= []).clear
    end

    # Stubs +LoadBalancedSidekiqWorker.enqueue+ for this example; records +FreshPipe+ payloads only.
    def enable_fresh_pipe_capture!
      @fresh_pipe_captures = []
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker_class, payload, *_args|
        @fresh_pipe_captures << { worker: worker_class, payload: payload } if worker_class == FreshPipe
      end
    end

    def fresh_pipe_job_payloads
      Array(@fresh_pipe_captures).map { |e| e[:payload] }
    end

    def symbolize_central_props(params)
      return {} unless params

      props = params[:central_properties] || params['central_properties']
      return {} unless props

      props.respond_to?(:symbolize_keys) ? props.symbolize_keys : props
    end

    def fresh_pipe_params_for_payload_type_prefix(prefix)
      pfx = prefix.to_s
      fresh_pipe_params_list.select do |p|
        (p[:payload_type] || p['payload_type']).to_s.start_with?(pfx)
      end
    end

    # Article central syncs use +payload_type+ like +article_create+ / +article_update+.
    # Match by +folder_id+ in +central_properties+ (+central_skeleton+ omits +id+).
    def article_fresh_pipe_syncs_for(article)
      fid = article.folder_id.to_i
      fresh_pipe_params_list.select do |p|
        type = (p[:payload_type] || p['payload_type']).to_s
        next false unless type.start_with?('article_')

        props = symbolize_central_props(p)
        props[:folder_id].to_i == fid
      end
    end

    private

    def fresh_pipe_params_list
      Array(@fresh_pipe_captures).filter_map { |e| e[:payload]&.dig(:params) }
    end
  end
end
