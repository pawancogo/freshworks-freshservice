# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FcmController, type: :controller, v2_controller: true do
  before { setup }

  CUSTOM_DOMAIN = 'minitest.freshservice.com'
  CNAME_DOMAIN = 'minitestcname.freshservice.com'

  it 'test_validate_domain' do
    get :validate_domain, controller_params({ version: 'private', fcm: { custom_domain: CUSTOM_DOMAIN } }, false)
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(response_data[:success]).to be_truthy
  end

  it 'test_create_cname' do
    fcm_stub(:create_cname_domain, [Fcm::DomainDTO.new(custom_domain: CUSTOM_DOMAIN, region: PodConfig['CURRENT_REGION'], cname_domain: CNAME_DOMAIN), 200])
    post :create_cname, controller_params({ version: 'private', fcm: { custom_domain: CUSTOM_DOMAIN } }, false)
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(response_data[:success]).to be_truthy
    expect(response_data[:cname_domain]).to eql(CNAME_DOMAIN)
  end

  it 'test_validate_cname' do
    fcm_stub(:validate_custom_domain, [nil, 200])
    post :validate_cname, controller_params({ version: 'private', fcm: { custom_domain: CUSTOM_DOMAIN, cname_domain: CNAME_DOMAIN } }, false)
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(response_data[:success]).to be_truthy
  end

  it 'test_get_certificate_status' do
    fcm_stub(:get_certificate, [Fcm::GetCertificateResponseDTO.new(certificate_requests: [Fcm::CertificateRequestDTO.new(custom_domain: CUSTOM_DOMAIN, cname_domain: CNAME_DOMAIN, status: 'IN_PROGRESS', updated_at: Time.zone.now)]), 200])
    get :get_certificate_status, controller_params({ version: 'private', fcm: { custom_domain: CUSTOM_DOMAIN } }, false)
    response_data = JSON.parse(response.body).symbolize_keys
    expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
    expect(response_data[:success]).to be_truthy
    expect(response_data[:status_code]).to eql('in_progress')
  end

  def fcm_stub(method_name, fcm_response)
    allow_any_instance_of(::Fcm::ApiWrapper).to receive(method_name).and_return(fcm_response)
  end
end
