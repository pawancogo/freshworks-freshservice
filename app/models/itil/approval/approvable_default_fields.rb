# frozen_string_literal: true
class Itil::Approval::ApprovableDefaultFields
  def initialize(approval:)
    @approval = approval
  end

  def call
    default_fields_json.compact
  end

  private

  def default_fields_json
    default_fields.map do |field|
      Itil::Approval::ApprovableDefaultFieldHelper.new(approval: @approval, field: field).call
    end
  end

  def visibile_to_approver
    Account.current.ticket_fields.map { |field| field.name if field.field_options&.dig('meta', 'visible_in_approvals_page') }.compact
  end

  def default_fields_visibile_to_approver
    ServiceBot::APPROVABLE_TICKET_FIELDS & visibile_to_approver
  end

  def default_fields
    @_default_fields ||= ServiceBot::APPROVABLE_DEFAULT_FIELDS + default_fields_visibile_to_approver
  end
end
