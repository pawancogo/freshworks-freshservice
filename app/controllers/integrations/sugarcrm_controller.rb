class Integrations::SugarcrmController < ApplicationController

  include Integrations::Sugarcrm::Constants

  before_action :get_installed_app, only: [:check_session_id, :renew_session_id]

  

  def renew_session_id
    session_id_response = fetch_session_id
    data_json = if(!session_id_response[:response_status])
      {"status" => false}
    else
      update_session_id(session_id_response[:data])
      {"status" => true }
    end
    render :json => data_json
  end

  def check_session_id
    data_json = { "status" => false }
    if(@installed_app["configs"][:inputs]["session_id"])
      data_json = { "status" => true }
    end
    render :json => data_json
  end

private

  def get_installed_app
    @installed_app = current_account.installed_app_data("sugarcrm")
    render :json => {"status" => false} unless @installed_app
  end

  def fetch_session_id
    rest_data = SESSION_REST_DATA % {:username => @installed_app["configs"][:inputs]["username"], :password => @installed_app["configs"][:inputs]["password"] }
    content = SUGARAPI % {:method => "login", :rest_data => rest_data }
    session_response = get_data(content)
    parse_response(session_response, ID)
  end

  def update_session_id session_id
    begin
      @installed_app["configs"][:inputs]["session_id"] = session_id
      @installed_app.save!
    rescue => e
      Rails.logger.info "Exception due to :::::::::: #{e}"
    end 
  end

  def get_data content
    params = QUERY_PARAMS
    params[:domain] = @installed_app["configs"][:inputs]["domain"]
    params[:body] = content 
    httpRequestProxy = HttpRequestProxy.new
    response = httpRequestProxy.fetch_using_req_params(params, {})
  end

  def parse_response response, evt
    if (response[:text] != "null" && response[:status] == 200)
      if((ERROR_CODE.has_value? (JSON.parse(response[:text])["number"])) rescue nil)
        {:response_status => false, :error_name => JSON.parse(response[:text])["name"]}
      else 
        if((JSON.parse(response[:text])[evt].present?) rescue nil)
          {:response_status => true, :data => JSON.parse(response[:text])[evt]}
        else
          {:response_status => false, :error_name => t(:'integrations.sugarcrm.form.error') } 
        end
      end
    else
      {:response_status => false, :error_name => t(:'integrations.sugarcrm.form.error') }
    end
  end

end