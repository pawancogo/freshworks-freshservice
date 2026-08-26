class Import::Csv::ImportHandler
  
  include Import::CommonFunctions

  def initialize(parameters={})
  	@current_account = Account.current
    return if @current_account.blank?
    parameters[:model_field].symbolize_keys! if parameters[:model_field]
    parameters[:custom_field].symbolize_keys! if parameters[:custom_field]
    disable_notification
    #initialize class here based on type of import
    "Import::Csv::#{parameters[:type_of_import].capitalize}".constantize.new(parameters).perform 
    enable_notification
  end
  
end