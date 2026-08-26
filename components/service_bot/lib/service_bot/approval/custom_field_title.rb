# frozen_string_literal: true
class ServiceBot::Approval::CustomFieldTitle
  def initialize(approval:)
    @approval = approval
  end

  def call
    {
      ms_teams: custom_field_title('ms_teams'),
      slack: custom_field_title('slack')
    }
  end

  private

  def custom_field_title(channel)
    case
    when @approval.approvable.attachments.present? && @approval.approvable_custom_fields.present?
      I18n.t("answer_bot.templates.other_details_with_attachment_emoji#{translation_key(channel)}", count: @approval.approvable_custom_fields.size, attachment_count: @approval.approvable.attachments.size)
    when @approval.approvable.attachments.present?
      I18n.t("answer_bot.templates.attachments_with_emoji#{translation_key(channel)}", attachment_count: @approval.approvable.attachments.size)
    else
      I18n.t("answer_bot.templates.other_details_with_count_emoji#{translation_key(channel)}", count: @approval.approvable_custom_fields.size)
    end
  end

  def translation_key(channel)
    '_name' if channel == 'slack'
  end
end
