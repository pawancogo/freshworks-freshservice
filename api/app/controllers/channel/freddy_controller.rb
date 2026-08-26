# frozen_string_literal: true

class Channel::FreddyController < ApiApplicationController
  ACL_HANDLERS = {
    solution_articles: Freddy::Acl::SolutionArticle,
    service_items: Freddy::Acl::ServiceItem,
    hybrid: Freddy::Acl::Hybrid,
    groups: Freddy::Acl::Group,
    ticket: Freddy::Acl::Ticket
  }.with_indifferent_access

  REPLY_SUGGESTER_CONTEXT_TYPES = %w[response_suggester follow_up confirm_resolution acknowledgement more_info].freeze

  skip_before_action :check_privilege, :load_object

  def acl
    if acl_validator.valid?
      render_data(module_json, status: :ok)
    else
      render_custom_errors(acl_validator, true)
    end
  end

  # Receives callback from freddy for all generative ai responses
  # Fetches channel id from channel context and sends the generative ai response to that channel
  def generative_ai_callback
    if callback_validator.valid?
      callback_service.call
      track_metrics
      push_copilot_reports
      head :ok
    else
      render_custom_errors(callback_validator, true)
    end
  end

  private

  def set_current_user_for_gen_ai
    User.find_by(id: params[:context][:user_id])&.make_current
  end

  def module_json
    ACL_HANDLERS[params[:module]].new(params: params).call
  end

  def callback_service
    @_callback_service ||= Freddy::GenerativeAi::CallbackService.new(params: params)
  end

  def acl_validator
    @_validator ||= FreddyAclValidation.new(params)
  end

  def callback_validator
    @_callback_validator ||= FreddyCallbackValidation.new(params)
  end

  def track_metrics
    set_current_user_for_gen_ai
    context_type = params['context']['context_type']
    callback_event_type = callback_action_for(context_type)
    # DEPRECATE: Remove VirtualAgent::Metrics after Copilot migration
    VirtualAgent::Metrics.new(type: context_type, params: params, source: :freshservice, event_type: callback_event_type).call
    Copilot::Metrics.new(type: normalized_context(context_type), params: params, source: :freshservice, event_type: callback_event_type).call
  end

  def callback_action_for(context_type)
    if context_type == 'response_suggester'
      'suggestion_availability'
    elsif REPLY_SUGGESTER_CONTEXT_TYPES.include?(context_type)
      'response_suggester_callback'
    else
      "#{context_type}_callback"
    end
  end

  def normalized_context(context_type)
    REPLY_SUGGESTER_CONTEXT_TYPES.include?(context_type) ? 'response_suggester' : context_type
  end

  def push_copilot_reports
    copilot_params = params.deep_dup
    context_type = params.dig('context', 'context_type')
    copilot_params[:context][:action] = callback_action_for(context_type)
    if REPLY_SUGGESTER_CONTEXT_TYPES.include?(context_type)
      copilot_params[:context][:context_type] = 'response_suggester'
      copilot_params[:context][:intent] = context_type
    end
    Freddy::CopilotReportsGenerate.new(params: copilot_params).call
  end
end
