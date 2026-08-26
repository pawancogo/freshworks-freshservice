module ResponseFormatHelper
  
  def format_date_for_api(date_val)
    date_val.utc.iso8601 rescue nil
  end

end
