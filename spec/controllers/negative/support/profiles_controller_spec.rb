require 'spec_helper'

describe Support::ProfilesController do
  setup :activate_authlogic

  def contact
    contact = FactoryBot.build(:user, account: @acc, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE)
    contact.save
    dept = FactoryBot.build(:itil_department)
    dept.save
    contact
  end

  it "should not allow to edit an existing contact email" do
    log_in(contact)
    updated_email = Faker::Internet.email
    response = put :update, id: contact.id, user: { email: updated_email } rescue false
    expect(response).to eq(false)
    expect(@account.users.find(contact.id).email).not_to eq(updated_email)
  end

  it 'should not allow to update an existing contact to be an helpdesk_agent' do
    log_in(contact)
    response = put :update, id: contact.id, user: { helpdesk_agent: true } rescue false
    expect(response).to eq(false)
    expect(@account.users.find(contact.id).helpdesk_agent).not_to eq(true)
  end
end
