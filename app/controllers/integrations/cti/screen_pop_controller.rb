class Integrations::Cti::ScreenPopController < ApplicationController

  def click_to_dial
    installed_app = current_account.installed_app_data(:cti)
    if installed_app && installed_app.configs[:inputs]["click_to_dial"].to_bool
      inputs = installed_app.configs[:inputs].symbolize_keys
      ticket = nil
      if(params[:ticket_id].present?)
        ticket = current_account.tickets.where(:display_id => params[:ticket_id]).first
      end
      requester_id = ticket.present? ? ticket.requester_id : params[:requester_id]
        http_params = {}
        if inputs[:cti_ctd_req_auth].to_bool
          if inputs[:cti_ctd_user_name].present?
            http_params[:username] = inputs[:cti_ctd_user_name]
            http_params[:password] = installed_app.configsdecrypt_password
          else
            http_params[:username] = inputs[:cti_ctd_api]
            http_params[:password] = "X"
          end
        end
        http_params[:method] = inputs[:cti_ctd_method]
        http_params[:domain] = Liquid::Template.parse(inputs[:cti_ctd_url].gsub(/\n+/, "")).render( 'requester_number' => params[:requester_number], 'agent_id' => current_user.id, 'ticket_id' => params[:ticket_id] || "", 'requester_id' => requester_id)
        http_params[:body] = Liquid::Template.parse(inputs[:cti_ctd_content].gsub(/\n+/, "")).render( 'requester_number' => params[:requester_number], 'agent_id' => current_user.id, 'ticket_id' => params[:ticket_id] || "", 'requester_id' => requester_id) if inputs[:cti_ctd_method] == "post"
        http_params[:content_type] = inputs[:cti_ctd_encoding] if inputs[:cti_ctd_method] == "post"
        httpRequestProxy = HttpRequestProxy.new
        http_resp = httpRequestProxy.fetch(http_params,nil)
        render :json => {:msg => http_resp[:text]}, :status => http_resp[:status]
    else
      render :json => {:message => "Cti Integration/Softphone feature is not enabled"}, :status => :not_found
    end
  end
end
