class Import::Freshdesk::TicketImport 

  include Import::Freshdesk::Ticket
  include Import::Freshdesk::FlexiField
  include Import::CommonFunctions

  attr_accessor :api_key

  def initialize(parameters={})
    self.api_key = parameters[:api_key]
  	@current_account = Account.current
    return if @current_account.blank?
    set_current_context(parameters[:workspace_name])
    disable_notification
    save_ticket(parameters[:file_path], parameters[:source], parameters[:fields_mapping_opted], parameters[:alternate_email], parameters[:workspace_name])
    enable_notification
  end
end