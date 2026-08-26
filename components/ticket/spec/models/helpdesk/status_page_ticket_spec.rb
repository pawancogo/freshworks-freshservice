# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe 'Helpdesk::Ticket Status Page', type: :model do
  include TicketHelper

  before_all do
    @account = Account.current
    @agent = add_test_agent(@account)
  end

  describe 'status_page_ref_id' do
    it 'is pushed to central' do
      @account.make_current
      @account.features.status_page.create
      ticket = create_ticket
      params = { status_page_ref_id: Faker::Number.number(digits: 8).to_i }
      Sidekiq::Testing.fake! do
        ticket.update(params)
      end
      job_args = FreshPipe.jobs.last['args'][0]['params']
      expect(job_args['central_properties']['status_page_ref_id']).to eq(params[:status_page_ref_id])
    end
  end

  describe 'status_page_ref_id validations' do
    context 'when account does not have status_page feature' do
      it 'should not update the ticket status_page_ref_id fields' do
        @account.features.status_page.destroy
        ticket = create_ticket
        ticket.status_page_ref_id = Faker::Number.number(digits: 8).to_i
        expect(ticket.save).to be_falsey
        expect(ticket.errors.messages[:status_page_ref_id].first).to be_eql(I18n.t('ticket.status_page.invalid_ticket'))
      end
    end

    context 'when account has status_page feature' do
      let_it_be(:ticket) { create_ticket }

      before_all do
        @account.reload
        @agent.reload
        @account.clear_account_additional_settings_from_cache
        @account.reset_feature_from_cache_variable
        @account.features.status_page.create
      end

      before do
        ticket.reload
        ticket.update_columns(status: Ticket::TicketField::TicketStatus::OPEN, spam: false, deleted: false)
      end

      it 'should not save when publishing a closed ticket' do
        ticket.update_column(:status, Ticket::TicketField::TicketStatus::CLOSED)
        ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        expect(ticket.valid?).to be_falsey
        expect(ticket.errors.messages[:status_page_ref_id].first).to be_eql(I18n.t('ticket.status_page.publish_closed_ticket'))
      end

      it 'should not save when publishing a spam ticket' do
        ticket.update_column(:spam, true)
        ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        expect(ticket.valid?).to be_falsey
        expect(ticket.errors.messages[:status_page_ref_id].first).to be_eql(I18n.t('ticket.status_page.publish_spam_ticket'))
      end

      it 'should not save when publishing a deleted ticket' do
        ticket.update_column(:deleted, true)
        ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        expect(ticket.valid?).to be_falsey
        expect(ticket.errors.messages[:status_page_ref_id].first).to be_eql(I18n.t('ticket.status_page.publish_spam_ticket'))
      end

      it 'responds bad request on service request' do
        sr_ticket = create_ticket({ticket_type: TicketConstants::SERVICE_REQUEST })
        sr_ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        expect(sr_ticket.valid?).to be_falsey
        expect(sr_ticket.errors.messages[:status_page_ref_id].first).to be_eql(I18n.t('ticket.status_page.invalid_ticket'))
      end

      it 'should allow publishing multiple incidents' do
        ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        ticket.save

        ticket.status_page_ref_id = Faker::Number.number(digits: 8)
        expect(ticket.valid?).to be_truthy
        expect(ticket.errors.messages[:status_page_ref_id]).to be_blank
      end
    end
  end
end
