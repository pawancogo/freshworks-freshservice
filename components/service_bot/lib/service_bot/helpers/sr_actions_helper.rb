# frozen_string_literal: true

module ServiceBot::Helpers
  module SrActionsHelper
    include ServiceBot::Constants
    include ServiceBot::Helpers::TranslationsHelper
    include ServiceBot::Helpers::TicketHelper
    include Support::Catalog::Items::Access

    def perform_sr_action
      load_catalog_item
      show_err_message(I18n.t('answer_bot.request_access_denied')) and return if item_not_visible?(@item, User.current)
      send(@action.to_sym)
    rescue ActiveRecord::RecordNotFound
      show_err_message(I18n.t('answer_bot.item_not_found'))
    end

    private

    def construct_sr_info
      @response.values = Catalog::ItemBlueprint.render_as_hash(@item, view: :channel_info, root: :item, meta: {
          account_id: Account.current.id,
          trace_id: params[:trace_id],
          conversation_id: params[:conversation_id]
      })
      @response.translations = translations([:continue, :place_request, :delivery_time], {delivery_time: @response.values[:item][:delivery_time]})
      @response.template = :sr_info
    end

    def construct_sr_form
      construct_sr_form_payload(@item)
    end

    def place_sr_order
      # TODO we can remove validation logic when MSTeams Support Adaptive Card 1.3 version which supports client side input validation
      place_order = ServiceBot::Services::SrPlaceOrder.new(item: @item, payload: params, freddy_feedback: { trace_id: @params[:trace_id], conversation_id: @params[:conversation_id]} )
      return construct_sr_form_payload(@item, place_order.validator.errors) unless place_order.validator.valid?
      place_order.execute
      @response.task_type = 'message'
      @response.message = I18n.t('answer_bot.ticket_create_failed') and return if place_order.errors.present?
      build_restricted_ticket_response(place_order.service_request) and return unless place_order.service_request.user_can_access_ticket?(User.current)
      v2_account? ? send_v2_ticket_created_notification(place_order.service_request) : build_json_ticket_response(place_order.service_request)
    end

    def send_v2_ticket_created_notification(ticket)
      params = { message: I18n.t("answer_bot.sr_created"), ticket: ticket, user_email: @params[:emailId], item_name: @item.name }
      send_feature_based_notification(params)
      build_success_msg
    end

    def build_success_msg
      @response.task_type = 'continue'
      @response.task_action = :place_sr_order_v2
      @response.message = I18n.t("answer_bot.templates.sr_created")
      @response.template = :default_card
    end

    def construct_sr_form_payload(item, errors = nil)
      @response.values = Catalog::ItemBlueprint.render_as_hash(
          item, view: :channel_form, root: :item,
          meta: {account_id: Account.current.id, trace_id: params[:trace_id],  conversation_id: params[:conversation_id] },
          params: params,
          errors: errors
      )
      @response.translations = translations([:requester, :choose_quantity, :place_request, :cost, :cost_per_item, :mandatory_field_message])
      @response.template = :sr_form
    end

    def load_catalog_item
      @item ||= Account.current.catalog_items.active.visible.find_by_param(params['display_id'])
    end

    def send_feature_based_notification(params)
      if chatgpt_enabled?
        ServiceBot::Msteams::SrCreatedMessage.new(params: params).call
      else
        ServiceBot::Msteams::Notifications::TicketUpdateNotification.new(params).call
      end
    end

    def chatgpt_enabled?
      FreddyConfigs.va_summary_enabled? && Account.current.servicebot_chatgpt?
    end

    # Check if msteams account is installed with v2 version
    def v2_account?
      Account.current.msteams_v2_account?
    end
  end
end
