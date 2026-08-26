# frozen_string_literal: true
require 'spec_helper'
describe Helpdesk::TicketField do
  include Ticket::TicketFieldsSpecHelper

  before_all do
    @user = @agent
    Itil::BusinessObject.delete_all
    ActsAsTenant.current_tenant = @account
  end

  it 'checking of < and > characters' do
    res = create_custom_dropdown_field_and_add_section({first_choice: '<' , second_choice: '>'})
    output = res.api_choices
    expect(output[0][:value]).to eql('<')
    expect(output[1][:value]).to eql('>')
  end
  it 'checking for amp character and script tag' do
    res = create_custom_dropdown_field_and_add_section({first_choice: '<script> alert("hi")</script>' , second_choice: '&'})
    output = res.api_choices
    expect(output[0][:value]).to eql('')
    expect(output[1][:value]).to eql('&')
  end

  describe '#translated_label_in_portal' do
    context 'when the admin form field for requester is set to requester' do
      context 'when the user is a requester' do
        it 'shows the appropriate translation for the word requester' do
          add_new_user(@account).make_current
          expect(@account.ticket_fields.find_by(name: 'requester').translated_label_in_portal).to eql(I18n.t('ticket_fields.fields.requester_field'))
        end
      end
      context 'when the user is not logged' do
        it 'shows the appropriate translation for the word requester' do
          User.reset_current
          expect(@account.ticket_fields.find_by(name: 'requester').translated_label_in_portal).to eql(I18n.t('ticket_fields.fields.requester_field'))
        end
      end
      context 'when user is an agent' do
        it 'shows the appropriate translation for the word requester' do
          @agent.make_current
          expect(@account.ticket_fields.find_by(name: 'requester').translated_label_in_portal).to eql(I18n.t('ticket_fields.fields.requester_field'))
        end
      end
    end
  end
end
