# frozen_string_literal: true
class Itil::Approval::ApprovableCustomFields
  def initialize(approval:)
    @approval = approval
  end

  def call
    custom_fields_json
  end

  private

  def custom_fields_json
    custom_fields.filter_map do |field|
      next if field[:type].to_s == 'attachment'

      Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call
    end
  end

  def custom_fields
    @_custom_fields ||= loaner_custom_fields + (@approval.approvable.requested_catalog_items.first&.custom_fields_va_hash || [])
  end

  def loaner_date(date)
    {
      label: I18n.t("answer_bot.templates.loan_#{date}"),
      type: 'date',
      value: requested_catalog_items.first.send(date)
    }
  end

  def loaner_custom_fields
    approvable_loaned_fields = []
    return approvable_loaned_fields unless show_loaner_fields?
    approvable_loaned_fields << loaner_date('from_date')
    approvable_loaned_fields << loaner_date('to_date')
    approvable_loaned_fields
  end

  def requested_catalog_items
    @_requested_catalog_items ||= @approval.approvable.requested_catalog_items
  end

  def show_loaner_fields?
    Account.current.context_enhancement_in_ticket_view_phase2? && requested_catalog_items.first&.loaned?
  end
end
