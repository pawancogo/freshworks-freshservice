# frozen_string_literal: true
module Cmdb
  module Device42Helper
    def stub_req_resp_for_downloads_api
      stub_request(:post, 'https://fs-website-api.stg.device42.io/downloads').
        to_return(status: 200, body: downloads_api_success_response.to_json, headers: {})
    end

    def stub_req_resp_for_contact_api
      stub_request(:post, 'https://fs-website-api.stg.device42.io/contact')
        .to_return(status: 200, body: {status: 'ok'}.to_json, headers: {})
    end

    def downloads_api_success_response
      {
        "lic_key": 'dummy_license_key',
        "ovf": 'dummy_link',
        "ovf_rc": 'dummy_link',
        "qcow2": 'dummy_link',
        "qcow2_rc": 'dummy_link',
        "vhd": 'dummy_link',
        "vhd_rc": 'dummy_link',
        "xva": 'dummy_link'
      }
    end

    def stub_req_resp_certificate_issue(endpoint)
      stub_request(:post, "https://fs-website-api.stg.device42.io/#{endpoint}").
        to_return(status: 400, body: 'null', headers: {})
    end
  end
end
