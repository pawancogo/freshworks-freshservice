# frozen_string_literal: true

class ServiceBot::ExperienceHandler::Msteams::Approval::OpenOtherDetailsModal
  include ServiceBot::ExperienceHandler::Msteams::ApprovalFinder

  def initialize(params:)
    @params = params
  end

  def call
    open_other_details_modal
  end

  private

  def page_number
    action_block_data.dig(:page_number) || 1
  end

  def action_block_data
    @params.dig(:action_block, :payload, :value, :data)
  end

  def open_other_details_modal
    ServiceBot::Actions::MessagePayloadFactory.new(template_params: template_params, template: :open_other_details).task_fetch_payload
  end

  def approval_info
    Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail)
  end

  def template_params
    pagy, items = paginated_results
    {
      title: I18n.t('accounts.other_details'),
      height: 'medium',
      width: 'medium',
      custom_fields: items,
      approval: approval_info,
      meta: {
        show_next_button: pagy.next.present?,
        show_previous_button: pagy.prev.present?,
        to: pagy.to, from: pagy.from,
        prev_page: pagy.prev || 0,
        next_page: pagy.next,
        page_count: pagy.pages
      },
      approval_id: approval_id
    }
  end

  def paginated_results
    ServiceBot::Approval::PaginateCustomFields.new(items: custom_fields, page_number: page_number, per_page: ServiceBot::MAX_MSTEAMS_OTHER_DETAILS).call
  end

  def custom_fields
    Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail)[:custom_fields]
  end
end
