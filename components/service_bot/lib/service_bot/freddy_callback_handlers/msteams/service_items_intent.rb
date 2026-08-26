# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent
  include ServiceBot::Message::Scope
  HANDLER = {
    v1_private: ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V1PrivateHandler,
    v2_private: ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::V2PrivateHandler,
    public: ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItems::PublicHandler,
    cant_find_anything: ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent
  }

  def initialize(params:)
    @params = params
  end

  def call
    if Account.current.va_summarize_enabled? && (dm_scope? || Account.current.conversational_support_in_msteams_channel?)
      post_cant_find_anything
    else
      items.present? ? HANDLER[type].new(params: @params, items: items).call : post_cant_find_anything
    end
  end

  private

  def items
    @_items ||= ServiceBot::Intents::ServiceItems.new(freddy_response.merge(limit: size, conversation_id: @params[:conversation_id], message_id: @params[:message_id])).process
  end

  def freddy_response
    @_freddy_response ||= @params[:responses][0]
  end

  def post_cant_find_anything
    HANDLER[:cant_find_anything].new(params: @params).call
  end

  def type
    private? ? private_type : :public
  end

  def size
    freddy_response[:intent_meta][:service_items].size
  end

  def private?
    dm_scope? || items.private_items_present?
  end

  def private_type
    v2_account? ? :v2_private : :v1_private
  end

  def v2_account?
    Account.current.msteams_v2_account?
  end
end
