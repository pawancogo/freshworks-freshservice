# frozen_string_literal: true
class Ticket::TicketFieldChoiceValidation < ApiValidation
  attr_accessor :name
  validates :name, data_type: { rules: String }, length: { maximum: 50, minimum: 1}, exclusion: {in: proc {
  	Helpdesk::TicketSource.sources_key_by_name.values }, message:I18n.t('source_name_uniqueness') }
end
