# frozen_string_literal: true
class ServiceBot::UpdateApprovalCard
  include ServiceBot::Helpers::TranslationsHelper
  include ServiceBot::Helpers::ApprovalHelper
  def initialize(approval:, reply_to_id:)
    @approval = approval
    @reply_to_id = reply_to_id
  end

  def call
    update_approval_card
  end

  private

  def update_approval_card
    ServiceBot::Actions::V1::PostMessage.new(payload: approval_card_payload).call
  end

  def approval_card_payload
    ServiceBot::Message::PayloadFactory.new(template: :approval_detail, values: template_values, reply_to_id: @reply_to_id).call
  end

  def template_values
    note_action = add_action_button?(@approval)
    Itil::ApprovalBlueprint.render_as_hash(@approval, view: :channel_detail, root: :approval, meta: { reply_note: note_action[:reply_note], private_note: note_action[:private_note] })
                           .merge(translations: translation)
  end

  def translation
    translations(ServiceBot::Intents::InteractiveActionIntent::APPROVAL_I18N_KEYS, { human_display_id: @approval.approvable.human_display_id, status: Itil::Approval.translate_status_by_key(@approval.approval_status)&.downcase })
  end
end
