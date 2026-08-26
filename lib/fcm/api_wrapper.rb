# frozen_string_literal: true
class Fcm::ApiWrapper
  FCM_CERT_STATUS = {
    failed: %w(FAILED RENEWAL_FAILED DOMAIN_VALIDATION_FAILED UPLOAD_TO_ACM_FAILED ATTACH_TO_ELB_FAILED CERTIFICATE_NOT_FOUND DETACHMENT_FAILED EXPIRY_TEST_FAILED_CERTIFICATE_DETACH_FAILED),
    in_progress: %w(INITIATED IN_PROGRESS UPLOAD_TO_ACM_SUCCESS ATTACH_TO_ELB_SUCCESS CERTIFICATE_REPLACED EXPIRY_TEST_FAILED_CERTIFICATE_DETACH_SUCCESS),
    active: %w(ACTIVE)
  }.deep_freeze

  DELETE_IN_PROGRESS_STATUS = %w(DETACHMENT_SUCCESS DETACHMENT_FAILED CERTIFICATE_DELETE_FAILED DELETE_AND_DETACH_FAILED).freeze

  DEL_CERT_TYPE = 'DELETE_CERTIFICATE'

  def initialize
    @certificate_client = Fcm::CertificatesControllerApi.new
    @certificate_request_client = Fcm::CertificateRequestsControllerApi.new
    @domain_client = Fcm::DomainsControllerApi.new
  end

  def create_cname_domain(custom_domain, region)
    configure_auth
    generate_cname_dto = Fcm::GenerateCnameDTO.new(custom_domain: custom_domain, region: region)
    self.class.log_response_with_time(:create_cname_domain, generate_cname_dto) do
      @domain_client.create_cname_domain(generate_cname_dto)
    end
  end

  def validate_custom_domain(cname_domain, custom_domain, region)
    configure_auth
    domain_dto = Fcm::DomainDTO.new(cname_domain: cname_domain, custom_domain: custom_domain, region: region)
    self.class.log_response_with_time(:validate_custom_domain, domain_dto) do
      @domain_client.validate_custom_domain(domain_dto)
    end
  end

  # rubocop:disable Metrics/AbcSize
  def create_certificate(custom_domain)
    fcm_response = create_cname_domain(custom_domain, PodConfig['CURRENT_REGION'])
    cname_domain = fcm_response.first.cname_domain
    fcm_response = validate_custom_domain(cname_domain, custom_domain, PodConfig['CURRENT_REGION'])
    return { status: false, err_msg: I18n.t(:'account.custom_ssl.error.cname_verification') } unless self.class.success?(fcm_response)
    create_certificate_dto = Fcm::CreateCertificateDTO.new(custom_domain: custom_domain, cname_domain: cname_domain, region: PodConfig['CURRENT_REGION'])
    fcm_response = self.class.log_response_with_time(:create_certificate, create_certificate_dto) do
      @certificate_client.create_certificate(create_certificate_dto)
    end
    return { status: false, err_msg: I18n.t(:'account.custom_ssl.error.cert_create_error') } unless self.class.success?(fcm_response)
    { status: true }
  end
  # rubocop:enable Metrics/AbcSize

  def get_certificate(custom_domain)
    configure_auth
    self.class.log_response_with_time(:get_certificate, custom_domain) do
      @certificate_client.get_certificate(custom_domain)
    end
  end

  def delete_certificate(custom_domain)
    configure_auth
    fcm_response = self.class.log_response_with_time(:delete_certificate, custom_domain) do
      @certificate_client.delete_certificate(custom_domain)
    end
    self.class.success?(fcm_response)
  end

  # def delete_certificates
  #   configure_auth
  #   fcm_response = log_response_with_time(:delete_certificates, nil) do
  #     @certificate_client.delete_certificates
  #   end
  #   self.class.success?(fcm_response)
  # end

  # def get_certificate_request(certificate_request_id)
  #   configure_auth
  #   self.class.log_response_with_time(:get_certificate_request, certificate_request_id) do
  #     @certificate_request_client.get_certificate_request(certificate_request_id)
  #   end
  # end

  class << self
    def format_custom_domain(domain)
      domain&.strip&.downcase
    end

    def log_error(err, method, params, response)
      Fcm::Error.log(request_info(method, params), err)
    end

    def log_response_with_time(method, params)
      response = nil
      status_code = 200
      start_time = Time.zone.now
      begin
        response = yield
      rescue Fcm::ApiError => e
        log_error(e, method, params, response)
        response = e.response_body
        status_code = e.code
      rescue StandardError => e
        log_error(e, method, params, response)
      end
      time_taken = (Time.zone.now - start_time)
      Rails.logger.info "FCM API_CALL_INFO request_info=#{request_info(method, params).inspect}, response=#{response.inspect}, response_time=#{time_taken.presence}"
      [response, status_code]
    end

    def request_info(method, params)
      {
        account_id: Account.current.id,
        user_id: User.current.id,
        method: method,
        params: params
      }
    end

    # rubocop:disable Metrics/AbcSize
    def generate_jwt
      org_user_id = User.current.freshid_authorization&.uid
      payload = {
        product: AppConfig['fcm_product_name'],
        user_id: User.current.id.to_s,
        account_id: Account.current.id.to_s,
        org_user_id: org_user_id || '0',
        org_id: '0',
        type: 'agent',
        privileges: User.current.privileges.to_s,
        iat: (Time.zone.now).to_i,
        exp: (Time.zone.now + 60 * 60).to_i,
        account_domain: Account.current.full_domain
      }
      rsa_private = OpenSSL::PKey::RSA.new(File.read('config/cert/fcm.pem'))
      token = JWT.encode payload, rsa_private, 'RS256', { alg: 'RS256', typ: 'JWT', kid: AppConfig['fcm_kid'] }
      token.to_s
    end
    # rubocop:enable Metrics/AbcSize

    def success?(fcm_response)
      fcm_response&.last == 200
    end

    def get_certificate_request_status(fcm_response)
      return {} unless success?(fcm_response)
      return response_msg(:active) if fcm_response.first.certificate.present?
      cert_req_arr = fcm_response.first.certificate_requests.reject { |cert_req| cert_req.type == DEL_CERT_TYPE }
      cert_req_arr.sort_by! { |l| l.updated_at }
      status_code = cert_req_arr.last&.status
      return {} if status_code.nil?
      Fcm::ApiWrapper::FCM_CERT_STATUS.each do |status, codes|
        return response_msg(status) if codes.include?(status_code)
      end
    end

    def response_msg(status)
      { status: I18n.t("account.custom_ssl.status.#{status}"), msg: I18n.t("account.custom_ssl.status.#{status}_content"), status_code: status }
    end

    def certificate?(fcm_response)
      fcm_response.first.certificate.present?
    end

    def delete_in_progress?(fcm_response)
      cert_req_arr = fcm_response.first.certificate_requests
      cert_req_arr.sort_by! { |l| l.updated_at }
      (cert_req_arr.last&.type == DEL_CERT_TYPE) && (DELETE_IN_PROGRESS_STATUS.include?(cert_req_arr.last&.status))
    end

    def update_status(status_code, portal_id)
      return unless status_code == :active
      portal = Account.current.portals.find(portal_id)
      portal.update( ssl_enabled: 1 ) # for failure case we will not update status
    end

    def enqueue_status_poller(portal_id)
      args = { method: 'enque_job', id: portal_id, scheduled_time: 5.minutes.from_now.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: Account.current.id, current_user_id: User.current.id, to_invoke: 'ssl_status_poller' } }
      SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    end

    def get_instance
      @@instance ||= Fcm::ApiWrapper.new
    end
  end

  def configure_auth
    Fcm.configure do |config|
      config.api_key['Authorization'] = 'Bearer ' + Fcm::ApiWrapper.generate_jwt
    end
  end
end
