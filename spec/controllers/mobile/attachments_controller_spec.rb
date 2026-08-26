require 'spec_helper'

describe Helpdesk::AttachmentsController do
	include TicketHelper
  include MobileHelper
  include AttachmentHelper

  before(:each) do
  	api_login
	end

	it "should return attachment array" do
    stub_attachment_virus_check
		ticket = create_ticket({ :status => 2, 
                             :requester_id => @agent.id,
                             :attachments => { :resource => fixture_file_upload('image.gif', 'image/gif'),
                                               :description => Faker::Lorem.characters(number: 10) 
                                              } })
		get :show, params: { :id => ticket.attachments.first.id }, :format => "json"
		json_response.should include("url")
	end
end