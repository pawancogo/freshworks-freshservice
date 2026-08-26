class Import::Zen::TicketImport 

  include Import::Zen::Ticket
  include Import::Zen::FlexiField
  include Import::CommonFunctions

  attr_accessor :username, :password

  def initialize(parameters={})
    self.username = parameters[:username]
    self.password = parameters[:password]
  	@current_account = Account.current
    return if @current_account.blank?
    set_current_context(parameters[:workspace_name])
    disable_notification
    save_ticket(parameters[:file_path], parameters[:fields_mapping_opted], parameters[:alternate_email], parameters[:workspace_name])
    enable_notification
  end
end