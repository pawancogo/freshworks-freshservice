# to not use rails 4 standard json time format
# stick to use our existing datetime format for json - ISO 8601
# https://stackoverflow.com/questions/34685006/rails-4-globally-format-to-json-time

ActiveSupport.use_standard_json_time_format = false
ActiveSupport.escape_html_entities_in_json = false

class DateTime
  def as_json(options = nil) #:nodoc:
    iso8601
  end
end

class ActiveSupport::TimeWithZone
  def as_json(options = {})
    iso8601
  end
  def to_json(*args) #:nodoc:
    as_json.to_json(*args)
  end
end

class Time
  def as_json(options = nil) #:nodoc:
    iso8601
  end
  def to_json(*args) #:nodoc:
    as_json.to_json(*args)
  end
end

class Date
  def as_json(options = nil) #:nodoc:
    iso8601
  end
end
