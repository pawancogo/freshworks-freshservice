class AuditLog::RequestBuilder

  ALLOWED_FILTERS = [:action, :actor, :type, :workspace_display_id]

  attr_reader :uri, :query_params

  def initialize(acc_id)
    @query_params = {}
    @account_uri = "#{acc_id}"
    @uri = @account_uri
  end

  def next(next_token)
    @query_params[:"nextToken"] = next_token
    self
  end

  def before(timestamp)
    @uri = "#{@account_uri}/before/#{timestamp}"
    self
  end

  def between(from_timestamp, to_timestamp)
    @uri = "#{@account_uri}/before/#{to_timestamp}/since/#{from_timestamp}"
    self
  end

  def filter_by_actor(value)
    @query_params[:actor] = value
    self
  end

  def filter_by_action(value)
    @query_params[:action] = value
    self
  end

  def filter_by_type(value)
    @query_params[:type] ||= []
    @query_params[:type].push(value)
    self
  end

  def filter_by_export_source(value)
    @query_params[:source] = value
    self
  end

  def filter_by_name(value)
    @query_params[value[0]] ||= []
    @query_params[value[0]] = value[1]&.split(',')
    self
  end

  def filter_by_workspace(value)
    @query_params[:workspace_display_id] = value
    self
  end

  def query_params
    @query_params.reduce("") { |query, (key, value)| 
      if value.is_a?(Array)
        value.each { |val|
          query << "#{key}=#{CGI.escape(val)}&"
        }
      else
        query << "#{key}=#{CGI.escape(value)}&"
      end
      query
    }[0..-2]
  end

end
