require 'spec_helper'

RSpec.describe Helpdesk::AttachmentsController do
  include TicketHelper
  include S3Helper
  include AttachmentHelper
  include CannedResponsesHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
    stub_s3_writes
    stub_attachment_virus_check
    file = fixture_file_upload('image.gif', 'image/gif')
    @test_ticket = create_ticket({ :status => 2, 
                                   :attachments => { :resource => file,
                                                     :description => Faker::Lorem.characters(number: 10) 
                                                    } })
  end

  it "show not allow an unauthorized user to view an attachment" do
    now = (Time.now.to_f*1000).to_i
    canned_response = create_response( {:title => "Recent Canned_Responses Hepler #{now}",:content_html => Faker::Lorem.paragraph, 
      :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
      :attachments => { :resource => fixture_file_upload('image.gif', 'image/gif'), 
        :description => Faker::Lorem.characters(number: 10)
      }
    })
    shared_attachment = canned_response.shared_attachments.first
    note = @test_ticket.notes.build(note_body_attributes: {body: Faker::Lorem.characters(number: 10)}, :private => true, 
      :account_id => @test_ticket.account_id, :user_id => @agent.id)
    note.shared_attachments.build(:account_id => canned_response.account_id, 
                                  :attachment => shared_attachment.attachment)
    note.save
    user = @test_ticket.requester
    log_in(user)
    
    get :show, params: { id: note.shared_attachments.first.attachment.id }
    flash[:notice].should eql I18n.t(:'flash.general.access_denied')
  end

  it "should not allow an unauthorized user to delete a shared attachment" do
    now = (Time.now.to_f*1000).to_i
    canned_response = create_response( {:title => "Recent Canned_Responses Hepler #{now}",:content_html => Faker::Lorem.paragraph, 
      :visibility => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
      :attachments => { :resource => fixture_file_upload('image.gif', 'image/gif'), 
        :description => Faker::Lorem.characters(number: 10)
      }
    })
    shared_attachment = canned_response.shared_attachments.first
    note = @test_ticket.notes.build(note_body_attributes: {body: Faker::Lorem.characters(number: 10)}, 
                              :private => false, 
                              :account_id => @test_ticket.account_id,
                              :user_id => @agent.id)
    note.shared_attachments.build(:account_id => canned_response.account_id, 
                                  :attachment => shared_attachment.attachment)
    note.save
    user = add_new_user(@account)
    log_in(user)
    delete :unlink_shared, params: { :note_id => note.id, :id => note.shared_attachments.first.attachment.id }
    note.reload
    note.shared_attachments.first.should be_an_instance_of(Helpdesk::SharedAttachment)
  end

  it "should not allow an unauthorized user to delete an attachment" do
    user = add_new_user(@account)
    log_in(user)
    delete :destroy, params: { :id => @test_ticket.attachments.first.id }
    @test_ticket.reload
    @test_ticket.attachments.first.should be_an_instance_of(Helpdesk::Attachment)
  end
end