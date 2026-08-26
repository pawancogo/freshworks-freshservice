module Marketplace::DataApiConcern
  extend ActiveSupport::Concern

  def data_api_as_json(options = {})
    options = {:tailored_json => true}
    model_name = self.class.name.demodulize
    options[:only] = Marketplace::Constants.const_get("#{model_name.upcase}_ATTRIBUTES")
    data_json = self.as_json(options.merge(:root => model_name.downcase))
    data_json[model_name.downcase]["id".freeze] = data_json[model_name.downcase] && data_json[model_name.downcase].delete("display_id".freeze)
    data_json
  end  
end
