# frozen_string_literal: true

# This class is responsible for handling file conversion requests to the FCS (File Conversion Service) API.
class FcsProxy < HttpBaseProxy
  include FileConverter::Constants
  attr_accessor :url, :request_method, :file_path, :file_url, :from_format, :to_format

  PEM_FILE_PATH = Rails.root.join('config/cert/fcs_private.pem')
  RSA_PRIVATE_KEY = OpenSSL::PKey::RSA.new(Rails.env.test? ? 2048 : File.read(PEM_FILE_PATH))

  def initialize(url:, request_method:, from_format:, to_format:, file_path: nil, file_url: nil, presigned_upload_url: nil, output_file_name: nil)
    raise ArgumentError, 'Provide either file_path or file_url, not both' if file_path && file_url
    raise ArgumentError, 'Either file_path or file_url must be provided' if file_path.nil? && file_url.nil?
    raise ArgumentError, 'Either output_file_name must be provided if presigned_upload_url is provided' if output_file_name.nil? && presigned_upload_url.present?

    super(
      url: url,
      request_method: request_method,
      headers: default_headers,
      body: nil,
      handler_type: :fcs
    )

    @file_path = file_path
    @file_url = file_url
    @from_format = from_format
    @to_format = to_format
    @presigned_upload_url = presigned_upload_url
    @output_file_name = output_file_name
  end

  def perform_request
    connection = Faraday.new do |f|
      f.request :multipart
      f.request :url_encoded
      f.adapter Faraday.default_adapter
    end

    payload = {
      fromFormat: @from_format,
      toFormat: @to_format,
      outputFileName: @output_file_name,
      presignedUploadUrl: @presigned_upload_url
    }

    if @file_path
      payload[:file] = Faraday::UploadIO.new(@file_path, mime_type(@file_path))
    elsif @file_url
      payload[:fileUrl] = @file_url
    end

    start_time = Time.zone.now
    log_request(payload)

    response = connection.send(@request_method.downcase.to_sym, @url) do |req|
      req.headers = @headers
      req.body = payload
    end

    log_response(response, start_time)
    response
  end

  private

  def default_headers
    {
      'X-Request-Id' => Thread.current[:message_uuid] || SecureRandom.uuid,
      'x-fwi-client-id' => 'freshservice',
      'x-fwi-client-token' => "Bearer #{jwt_token}",
      'kid' => FCS_CONFIG[:fcs_kid]
    }
  end

  def mime_type(path)
    case File.extname(path).downcase
    when '.docx' then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    when '.doc' then 'application/msword'
    when '.pdf' then 'application/pdf'
    else 'application/octet-stream'
    end
  end

  def jwt_token
    payload = {
      iss: 'freshservice',
      sub: 'freshservice',
      exp: (Time.now.to_i + AuthHelper.token_expiry_time),
      iat: Time.zone.now.to_i,
      account_id: Account.current.id.to_s,
      account_domain: Account.current.full_domain,
      org_id: Account.current.organisation.id
    }

    auth_header = { kid: FCS_CONFIG[:fcs_kid] }

    JWT.encode(payload, RSA_PRIVATE_KEY, 'RS256', auth_header)
  end

  def log_request(payload)
    safe_payload = payload.dup
    safe_payload[:file] = '[binary]' if safe_payload[:file]
    Rails.logger.info("FCS Request: uuid=#{Thread.current[:message_uuid]} url=#{@url} payload=#{safe_payload}")
  end

  def log_response(response, start_time)
    Rails.logger.info("FCS Response: uuid=#{Thread.current[:message_uuid]} status=#{response.status} body=#{response.body.bytesize} bytes time=#{Time.zone.now - start_time} seconds")
  end
end
