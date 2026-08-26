# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Slack::Approval::OpenOtherDetailsModal
  include ServiceBot::ExperienceHandler::Slack::ApprovalFinder

  def initialize(params:)
    @params = params
  end

  def call
    open_other_details_modal
  end

  private

  def open_other_details_modal
    {
      "type": 'VIEW_UPDATE',
      "view": SlackBlockKitBuilder.new(params: template_params, template: :slack_other_details_modal).render
    }
  end

  def template_params
    pagy, items = paginated_results
    {
      custom_fields: items,
      approval: approval_info,
      title: title,
      meta: {
        show_next_button: pagy.next.present?,
        show_previous_button: pagy.prev.present?,
        to: pagy.to, from: pagy.from,
        prev_page: pagy.prev || 0,
        next_page: pagy.next,
        page_count: pagy.pages,
        total_size: attachments_and_custom_fields.size,
        attachment_size: attachments_size
      },
      approval_id: approval.id
    }
  end

  def attachments
    approval_info[:attachments]
  end

  def custom_fields
    approval_info[:custom_fields]
  end

  def attachments_and_custom_fields
    attachments + custom_fields
  end

  def title
    case
    when attachments.present? && custom_fields.present?
      I18n.t('answer_bot.templates.all_details')
    when attachments.present?
      I18n.t('admin.placeholders.attachments')
    else
      I18n.t('accounts.other_details')
    end
  end

  def paginated_results
    @_paginated_results ||= ServiceBot::Approval::PaginateCustomFields.new(items: attachments_and_custom_fields, page_number: page_number, per_page: ServiceBot::MAX_SLACK_MODAL_OTHER_DETAILS).call
  end

  def page_number
    preserved_context['page_number'] || 1
  end

  def approval_info
    Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail)
  end

  def attachments_size
    items = paginated_results[1]
    cf_index = items.index { |cf| cf[:link].nil? }
    cf_index.nil? ? items.size : cf_index
  end
end
