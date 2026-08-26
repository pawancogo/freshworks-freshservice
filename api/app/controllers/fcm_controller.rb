# frozen_string_literal: true
class FcmController < ApiApplicationController
  skip_before_action :load_object, :verify_authenticity_token

  before_action :validate_params, :format_custom_domain

  def validate_domain
    render_json({ success: DomainGenerator.valid_custom_domain?(params[:fcm][:custom_domain]) })
  end

  def validate_cname
    fcm_response = Fcm::ApiWrapper.success?(Fcm::ApiWrapper.get_instance.validate_custom_domain(params[:fcm][:cname_domain], params[:fcm][:custom_domain], PodConfig['CURRENT_REGION']))
    portal = Account.current.portals.find_by(portal_url: params[:fcm][:custom_domain])
    render_json({ success: fcm_response })
  end

  def create_cname
    fcm_response = Fcm::ApiWrapper.get_instance.create_cname_domain(params[:fcm][:custom_domain], PodConfig['CURRENT_REGION'])
    if Fcm::ApiWrapper.success?(fcm_response)
      render_json({ success: true, cname_domain: fcm_response.first.cname_domain })
    else
      render_json({ success: false })
    end
  end

  def get_certificate_status
    fcm_response = Fcm::ApiWrapper.get_instance.get_certificate(params[:fcm][:custom_domain])
    status_hash = Fcm::ApiWrapper.get_certificate_request_status(fcm_response)
    success_msg = Fcm::ApiWrapper.success?(fcm_response)
    success_msg = '404' if status_hash.empty?
    portal = Account.current.portals.find_by(portal_url: params[:fcm][:custom_domain])
    Fcm::ApiWrapper.update_status(status_hash[:status_code], portal.id) if portal.present?
    render_json({ success: success_msg }.merge(status_hash))
  end

  private

  def render_json(response_json)
    @json_response = response_json.to_json
    render '/json_response'
  end

  def validate_params
    filter_hash = {
      validate_domain: [:custom_domain],
      create_cname: [:custom_domain],
      validate_cname: [:custom_domain, :cname_domain],
      get_certificate_status: [:custom_domain]
    }
    action = params[:action].to_sym
    params[:fcm].permit(filter_hash[action])
  end

  def format_custom_domain
    params[:fcm][:custom_domain] = Fcm::ApiWrapper.format_custom_domain(params[:fcm][:custom_domain])
  end
end
