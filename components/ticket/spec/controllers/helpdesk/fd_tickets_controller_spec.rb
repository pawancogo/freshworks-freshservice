# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Helpdesk::FdTicketsController do
  include TicketHelper

  setup :activate_authlogic

  before do
    @account.reload
    @agent.reload
    @ticket1 = create_ticket
    @account ||= Account.current
    installed_application = Integrations::Application.install_or_update('freshdesk', @account.id, { domain: @account.full_domain})
    @ticket2 = create_ticket
    @ticket2.integrated_resources.new( remote_integratable_id: @ticket1.display_id, installed_application_id: installed_application.id)
    @ticket2.save!
    login_admin
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end
end
