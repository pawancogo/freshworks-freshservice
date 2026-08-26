# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal
  include SlackBlockKitHelpers::TicketHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalParamsHelper
  include ServiceBot::ExperienceHandler::Slack::ServiceRequest::ModalObjectsHelper
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def initialize(params:)
    @params = params
  end

  def call
    SlackBlockKitBuilder.new(params: @params.merge(template_params), template: 'requested_item_modal_open').render
  end

  private

  def callback_id
    "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_#{slack_scope}_SUBMIT"
  end

  def template_params
    {
      item: item,
      item_fields: item_fields,
      requester_id: user_email,
      callback_id: callback_id,
      private_metadata: private_metadata.merge(metadata_from_button).reverse_merge(channel_context),
      scope: slack_scope,
      state: state,
      hash: hash,
      field_value_map: meta_data_context['field_value_map']
    }
  end

  def metadata_from_button
    meta_data_context.slice('display_id')
  end

  def channel_context
    {
      group_id: button_action_value['group_id'],
      parent_thread_id: button_action_value['parent_thread_id'],
      ext_channel_id: button_action_value['ext_channel_id'],
      conversation_id: button_action_value['conversation_id'],
      group_thread_id: parent_message_ts,
      ext_parent_channel_id: slack_channel_id
    }
  end

  def group_scope?
    @params.dig(:action_block, :scope).eql?('GROUP')
  end
end
