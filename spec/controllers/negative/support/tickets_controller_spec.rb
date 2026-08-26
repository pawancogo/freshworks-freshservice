require 'spec_helper'

describe Support::TicketsController do
  include TicketHelper
  include GroupHelper

  setup :activate_authlogic

  it "should not allow a user view tickets wwithout logging in" do
    get :index
    response.should redirect_to '/login'
  end

  it "should not allow a user to update inaccessible attributes" do
    user1 = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email,
                              :user_role => 3)
    user1.save
    user2 = FactoryBot.build(:user, :account => @acc, :email => Faker::Internet.email,
                              :user_role => 3)
    user2.save
    now = (Time.now.to_f*1000).to_i
    ticket = create_ticket({ :status => 2, :requester_id => user1.id, :subject => "#{now}" })
    put :update, params: { :id => ticket.display_id, 
                 :helpdesk_ticket => { :status => "2", 
                                       :priority => "1",
                                       :requester_id => user2,
                                       :source => "6",
                                       :spam => true,
                                       :deleted => true
                                      } }
    ticket = @acc.tickets.find_by(subject: now)
    ticket.requester_id.should be_eql(user1.id)
    ticket.source.should_not be_eql(6)
    ticket.spam.should be_falsey
    ticket.deleted.should be_falsey
  end
end 