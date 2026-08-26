# frozen_string_literal: true
require "spec_helper"

RSpec.describe Itil::Note do
  include NoteHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Itil::ItilModuleHelper

  describe "accessible attributes" do

    subject { Itil::Note }

    @attr_protected = %W(attachments notable_id account_id)

    @attr_accessible = %W(body body_html to_emails cc_emails deleted notable_type user_id header_info)

    it_should_behave_like :AccessibleAttributesSpecs, @attr_accessible, @attr_protected

  end

  describe "#send_notification" do
    context 'when fst_data_migration is true' do
      before do
        Current::StatusPage.fst_data_migration!
      end

      let!(:change) { create_change }

      it 'should not send notification' do
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          change.notes.build([{ user_id: @agent.id, body: Faker::Lorem.sentence }])
          change.save!
          job = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
          expect(job.size).to be_zero
        end
      end
    end

    %W(problem change release).each do |parent_type|

      describe "when parent is #{parent_type}" do

        let(:note) do
          create_note(
                      notable_id: parent_object.id,
                      notable_type: "Itil::#{parent_type.capitalize}")
        end

        let(:parent_object) { send("create_#{parent_type}") }

        it "should send notification" do
          Sidekiq::Worker.clear_all
          Sidekiq::Testing.fake! do
            note
            handler_object_text = "Itil::#{parent_type.capitalize}:#{parent_object.id}"
            job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
            expect( job.size == 1 )
            job[0]["args"][0]["performable"].should include(handler_object_text)
          end
        end
      end
    end

    it 'should verify notificaiton is sent when note are added to a problem' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        problem = create_problem
        @agent_one = add_new_user(@account)
        @agent_two = add_new_user(@account)
        problem.watchers.create(user_id: @agent_one.id)
        problem.watchers.create(user_id: @agent_two.id)
        problem.notes.create(notable_id: problem.id, notable_type: 'Itil::Problem', user_id: @agent.id)
        jobs = Sidekiq::Queues.jobs_by_queue['deliver_emails_trial']
        success = jobs.detect do |job|
          job['args'].first['performable'].should include('notify_on_reply') if job.key?('args') && job['args'].first['performable'].include?('Itil::WatcherNotifier')
        end
        expect(success).to be_truthy
      end
    end
  end

  describe "PUBLIC_NOTE_CC notification" do
    before(:each) do
      @ticket = Helpdesk::Ticket.new()
      @ticket.requester_id = 1
      @ticket.subject = Faker::Lorem.sentence
      @ticket.source = Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]
      @ticket.priority = 2
      @ticket.account_id = @account.id
      @ticket.ticket_type = "Service Request"
      @ticket.impact = 1
      @ticket.urgency = 1
      @ticket.cc_email = Helpdesk::Ticket.default_cc_hash.merge(cc_emails: ['test@example.com'], fwd_emails: [], reply_cc: ['test@example.com'])
      @ticket.status = Ticket::TicketField::TicketStatus::CLOSED
      @ticket.save!
    end

    it 'verify that survey feedback note should not trigger PUBLIC_NOTE_CC notification' do
      Sidekiq::Worker.clear_all
      note = Helpdesk::Note.new()
      note.user_id = 1
      note.notable_id = @ticket.id
      note.notable_type = "Helpdesk::Ticket"
      note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["feedback"]
      note.account_id = @account.id
      note.private = false
      note.save!
      Sidekiq::Testing.fake! do
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        expect(job.size).to eq(0)
      end
    end

    it 'verify that survey normal note should trigger PUBLIC_NOTE_CC notification' do
      Sidekiq::Worker.clear_all
      note = Helpdesk::Note.new()
      note.user_id = create_dummy_customer.id
      note.notable_id = @ticket.id
      note.notable_type = "Helpdesk::Ticket"
      note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["form"]
      note.account_id = @account.id
      note.private = false
      note.save!
      Sidekiq::Testing.fake! do
        handler_object_text = "Helpdesk::Ticket:#{@ticket.id}"
        job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
        expect(job.size).to eq(1)
        job[0]["args"][0]["performable"].should include(handler_object_text)
        job[0]["args"][0]["performable"].should include('method_name: :notify_comment')
      end
    end

  end

  %W(problem).each do |parent_type|

    describe "should update #{parent_type} updated_at" do
      before(:each) do
        @notable = send("create_#{parent_type}")
        @notable.updated_at = Time.zone.now - 1.day
        @notable.save!
        @updated_at = @notable.updated_at
        note_params = {
                    to_emails: [Faker::Internet.email],
                    body: Faker::Lorem.paragraph,
                    notable_type: "Itil::#{parent_type.capitalize}",
                    notable_id: "#{@notable.id}"
                }
        @note = create_itil_note(note_params)
      end
      it 'when note is created' do
        expect(@notable.reload.updated_at).not_to eql(@updated_at)
      end

      it 'when note is deleted' do
        updated_at = @notable.updated_at
        @note.deleted = 1
        @note.save!
        expect(@notable.reload.updated_at).not_to eql(updated_at)
      end
    end
  end
end
