module Utils; module Http

  class HttpUtil

    def initialize(url, params)
      @url = URI.parse(url)
      @http = Net::HTTP.new(@url.host, @url.port)
      @http.read_timeout = 180
      @use_ssl = @http.use_ssl = true if @url.scheme == 'https'
      @params = params
      @req = nil
    end

    def execute_get(raise_error_if_http_failure = true)
      req_params = @params[:req_params]
      @req = Net::HTTP::Get.new(@url.request_uri)
      build_headers(@params[:headers])
      res = @http.request(@req)
      raise_error_if_http_failure ? validate_response_code!(res, :execute_get) : res
    end

    def execute_post
      time_started = Time.now.to_f
      @req = Net::HTTP::Post.new(@url.request_uri)
      build_headers(@params[:headers])
      #Can be removed based on stability
      p "************ batch_size in JSON ************"
      p ActiveSupport::JSON.encode(@params[:body]).size
      puts @params[:body].to_json
      @req.body = @params[:body].to_json
      res = @http.start{|http| @http.request(@req) }
      Rails.logger.debug("TimeTaken: #{(Time.now.to_f-time_started).round(2)}ms")
      validate_response_code!(res, :execute_post)
    end

    def execute_patch
      req_params = @params[:req_params]
      @req = Net::HTTP::Patch.new(@url.request_uri)
      build_headers(@params[:headers])
      @req.body = @params[:body].to_json
      res = @http.start{|http| @http.request(@req) }
      validate_response_code!(res, :execute_patch)
    end

    def execute_delete
      req_params = @params[:req_params]
      @req = Net::HTTP::Delete.new(@url.request_uri)
      build_headers(@params[:headers])
      res = @http.start{|http| @http.request(@req) }
      validate_response_code!(res, :execute_delete)
    end

    private

    def validate_response_code!(res, method_name)
      #Can be removed based on stability
      Rails.logger.debug("******************")
      Rails.logger.debug(res.code)
      Rails.logger.debug(res.body)
      Rails.logger.debug("******************")
      unless res.is_a?(Net::HTTPSuccess)
        raise StandardError.new("HttpUtil##{method_name} code:#{res.code} message:#{res.message}"[0..50])
      end
    end

    def build_headers(headers)
      headers.each do |k,v| @req[k] = v end
    end

  end
end; end