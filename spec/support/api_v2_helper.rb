# frozen_string_literal: true
require Rails.root.join('spec/support/test_case_methods.rb')
require Rails.root.join('spec/support/test_class_methods.rb')
require Rails.root.join('spec/support/json_pattern.rb')
%w[cmdb_test_helper.rb product_helper.rb vendor_helper.rb].each { |file| require "#{Rails.root}/components/cmdb/spec/helpers/cmdb/#{file}" }
%w[itil/problem_helper.rb itil/change_helper.rb itil/release_helper.rb itil/catalog_item_helper.rb].each { |file| require "#{Rails.root}/spec/support/#{file}" }
require Rails.root.join('spec/support/ticket_fields_spec_helper.rb')
require(Rails.root.join('components/ticket/spec/helpers/ticket/tickets_test_helper.rb'))
require 'authlogic/test_case'

module ApiV2Helper
  include TestClassMethods
  include TestCaseMethods
  include JsonPattern
  include RolesHelper

  def setup
    activate_authlogic
    @account.make_current
    create_session
    set_request_params
    set_key(account_key, 1000, nil)
    set_key(default_key, 100, nil)
  end

  # To be deprecated, use stub_private_api instead
  def set_private_api
    Current.private_api = true
  end

  # To be deprecated, use stub_public_api instead
  def set_public_api
    Current.private_api = false
  end
  
  def stub_private_api
    allow(Current).to receive(:private_api?).and_return(true)
  end

  def stub_public_api
    allow(Current).to receive(:private_api?).and_return(false)
  end

  def with_private_api_stub
    stub_private_api
    yield
  ensure
    stub_public_api
  end

  def stub_api_translate
    allow(Current).to receive(:api_translate?).and_return(true)
  end

  def set_authorization_nil
    @request.env['HTTP_AUTHORIZATION'] = nil
  end

  def ember_source?
    Current.private_api? && request.authorization.nil?
  end

  def strong_params(hash = {})
    ActionController::Parameters.new(hash).permit!
  end

  def html_amp_sanitize(value)
    RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&'))
  end

  def match_json(json)
    if [400, 409, 422].include?(response.status) && json.is_a?(Array)
      json = {
        description: ErrorConstants::ERROR_MESSAGES[:validation_failure],
        errors: json
      }
    end
    expect(response.body).to match_json_expression(json)
  end

  def match_custom_json(response, json)
    expect(response).to match_json_expression(json)
  end

  def parsed_response
    JSON.parse(response.body)
  end

  def fd_response_builder(status:, body: nil)
    Faraday::Response.new(status: status, body: body)
  end
end
