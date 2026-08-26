# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::PostIncidentReport, type: :model do
  include ::Ticket::TicketsTestHelper
  include WorkspacesHelper

  before_all do
    @account.make_current
  end

  before(:each) do
    unless @account.features.major_incident?
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        @account.features.major_incident.create
      end
    end
    allow(CloudAdapter::Storage).to receive(:store)

    # Ensure Account.current returns a proper account object
    allow(Account).to receive(:current).and_return(@account)

    # Mock RTS callbacks to prevent external service calls
    allow_any_instance_of(Helpdesk::PostIncidentReport).to receive(:send_pir_event_to_rts)
  end

  let(:ticket) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
  end

  describe 'associations' do
    it { should belong_to(:ticket).class_name('Helpdesk::Ticket').inverse_of(:post_incident_report) }
    it { should belong_to(:user).inverse_of(:post_incident_reports) }
    it { should belong_to(:workspace).with_primary_key(:display_id).inverse_of(:post_incident_reports) }
    it { should belong_to(:account) }
    it { should belong_to(:post_incident_report_template).inverse_of(:post_incident_reports) }
  end

  describe 'validations' do
    it { should validate_presence_of(:ticket_id).on(:create) }
    it { should validate_presence_of(:subject).on(:create) }
    it { should validate_presence_of(:updated_by).on(:create) }

    # Test enum definition
    context 'state enum definition' do
      it 'defines standard enum values' do
        is_expected.to define_enum_for(:state).with_values({ draft: 1, published: 2 })
      end
    end

    context 'published state behavior' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

      it 'sets state to 2 when published! is called' do
        pir.published!
        expect(pir.reload.state_before_type_cast).to eq(2)
      end

      it 'returns true for published? when state is 2' do
        pir.update!(state: 2)
        expect(pir.published?).to be true
      end

      it 'sets state to 2 when state is set to "published"' do
        pir.state = 'published'
        pir.save!
        expect(pir.reload.state_before_type_cast).to eq(2)
      end
    end

    context 'state_hash method' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

      it 'returns hash with id and name for draft state' do
        pir.update!(state: 1) # draft state
        result = pir.state_hash
        expect(result).to eq({ id: 1, name: 'Draft' })
      end

      it 'returns hash with id and name for published state' do
        pir.update!(state: 2) # published state
        result = pir.state_hash
        expect(result).to eq({ id: 2, name: 'Published' })
      end

      it 'returns hash with "Unknown" name for invalid state' do
        allow(pir).to receive(:state_before_type_cast).and_return(999)
        allow(pir).to receive(:state).and_return(nil)
        result = pir.state_hash
        expect(result).to eq({ id: 999, name: 'Unknown' })
      end
    end
  end

  describe 'callbacks' do
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

    describe 'before_update :update_state_on_content_change' do
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, state: :published, workspace_id: ticket.workspace_id) }

      it 'updates the state as draft when any field other than state is changed' do
        post_incident_report.subject = 'New subject'
        post_incident_report.save

        expect(post_incident_report.state).to eq('draft')
      end

      it 'does not trigger callback when only state changes (callback guard clause works)' do
        post_incident_report.update!(state: :draft)
        post_incident_report.update!(state: :published)

        expect(post_incident_report.state).to eq('published')
      end
    end

    describe 'after_commit :store_message_to_s3' do
      it 'calls store_message_to_s3 after create' do
        post_incident_report = FactoryBot.build(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        expect(post_incident_report).to receive(:store_message_to_s3)
        post_incident_report.save
      end

      context 'when content_html is not changed' do
        it 'does not call store_message_to_s3 after update' do
          expect(post_incident_report).not_to receive(:store_message_to_s3)
          post_incident_report.instance_variable_set(:@content_html_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.update(subject: 'New subject')
        end
      end

      context 'when content_html is changed' do
        it 'calls store_message_to_s3 after update' do
          expect(post_incident_report).to receive(:store_message_to_s3)
          post_incident_report.instance_variable_set(:@content_html_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.content_html = 'New content'
          post_incident_report.save
        end
      end
    end

    describe 'before_update :set_updated_at' do
      context 'when content_html is not changed' do
        it 'does not call set_updated_at after update' do
          expect(post_incident_report).not_to receive(:set_updated_at)
          post_incident_report.instance_variable_set(:@content_html_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.update(subject: 'New subject')
        end
      end

      context 'when content_html is changed' do
        it 'calls set_updated_at after update' do
          expect(post_incident_report).to receive(:set_updated_at)
          post_incident_report.instance_variable_set(:@content_html_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.content_html = 'New content'
          post_incident_report.save
        end
      end
    end

    describe 'before_save :set_updated_by' do
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @account.system_user_from_cache.id, workspace_id: ticket.workspace_id) }

      before { @agent.make_current }

      context 'when state is changed' do
        it 'calls set_updated_by before update' do
          post_incident_report.state = Helpdesk::PostIncidentReport.states['published']
          post_incident_report.save
          expect(post_incident_report.reload.updated_by).to eq(@agent.id)
        end
      end

      context 'when subject is changed' do
        it 'calls update_updated_by before update' do
          post_incident_report.subject = 'New subject'
          post_incident_report.save
          expect(post_incident_report.reload.updated_by).to eq(@agent.id)
        end
      end

      context 'when content_html is changed' do
        it 'calls update_updated_by before update' do
          post_incident_report.content_html = 'New content'
          post_incident_report.save
          expect(post_incident_report.reload.updated_by).to eq(@agent.id)
        end
      end
    end

    describe 'after_commit :remove_message_from_s3, on: :destroy' do
      it 'calls remove_message_from_s3 after destroy' do
        expect(post_incident_report).to receive(:remove_message_from_s3)
        post_incident_report.destroy
      end
    end

    describe 'after_commit :reindex_ticket' do
      it 'calls reindex_ticket after create' do
        post_incident_report = FactoryBot.build(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        expect(post_incident_report).to receive(:reindex_ticket)
        post_incident_report.save
      end

      it 'calls reindex_ticket after delete' do
        allow(CloudAdapter::Storage).to receive(:delete)
        expect(post_incident_report).to receive(:reindex_ticket)
        post_incident_report.destroy
      end

      context 'when content_html is changed' do
        it 'does not call reindex_ticket after update' do
          expect(post_incident_report).not_to receive(:reindex_ticket)
          post_incident_report.instance_variable_set(:@state_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.update(subject: 'New subject')
        end
      end

      context 'when state is changed' do
        it 'calls reindex_ticket after update' do
          expect(post_incident_report).to receive(:reindex_ticket)
          post_incident_report.instance_variable_set(:@state_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          post_incident_report.state = Helpdesk::PostIncidentReport.states['published']
          post_incident_report.save
        end
      end

      context 'when ticket is deleted' do
        it 'does not calls reindex_ticket' do
          allow(CloudAdapter::Storage).to receive(:delete)
          expect(post_incident_report).not_to receive(:reindex_ticket)
          ticket.destroy
        end
      end
    end

    describe 'after_commit :push_ticket_to_central' do
      it 'calls push_ticket_to_central after create' do
        post_incident_report = FactoryBot.build(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2)
        post_incident_report.save
        expect(post_incident_report.persisted?).to be true
      end

      it 'calls push_ticket_to_central after delete' do
        allow(CloudAdapter::Storage).to receive(:delete)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2) do |_, arg|
          expect(arg[:central_changes][:model_changes][:post_incident_report][:removed][:id]).to eq(post_incident_report.display_id)
        end
        post_incident_report.destroy
      end

      context 'when content_html is changed' do
        it 'calls push_ticket_to_central after update' do
          post_incident_report.instance_variable_set(:@state_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2) do |_, arg|
            expect(arg[:central_changes][:model_changes][:post_incident_report][:updated][:id]).to eq(post_incident_report.display_id)
          end
          post_incident_report.content_html = 'New content'
          post_incident_report.update(subject: 'New subject')
        end
      end

      context 'when state is changed' do
        it 'calls push_ticket_to_central after update' do
          post_incident_report.instance_variable_set(:@state_changed, nil) # manually setting as nil as rspec lets are in memory and instance varibales are not reset in between tests
          allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2) do |_, arg|
            expect(arg[:central_changes][:model_changes][:post_incident_report][:updated][:id]).to eq(post_incident_report.display_id)
          end
          post_incident_report.state = Helpdesk::PostIncidentReport.states['published']
          post_incident_report.save
        end
      end

      context 'when ticket is deleted' do
        it 'does not calls push_ticket_to_central' do
          allow(CloudAdapter::Storage).to receive(:delete)
          expect(post_incident_report).not_to receive(:push_ticket_to_central)
          ticket.destroy
        end
      end
    end

    describe 'after_commit :unschedule_delete_job' do
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @account.system_user_from_cache.id, workspace_id: ticket.workspace_id) }

      before(:each) do
        @agent.make_current
        Scheduler::KairosScheduler.clear
        allow(CloudAdapter::Storage).to receive(:delete)
      end

      context 'when system user is changed' do
        it 'calls unschedule_delete_job' do
          post_incident_report.state = Helpdesk::PostIncidentReport.states['published']
          post_incident_report.save
          expect(post_incident_report.reload.updated_by).to eq(@agent.id)
          expect(Scheduler::KairosScheduler.jobs.size).to be(1)
          job = Scheduler::KairosScheduler.jobs
          expect(job.first['args'][0]['method']).to eq('deque_job')
          expect(job.first['args'][0]['id']).to eq(post_incident_report.id)
          expect(job.first['args'][0]['webhook_params']['to_invoke']).to eq('delete_pir')
        end
      end

      context 'when pir is deleted' do
        it 'calls unschedule_delete_job' do
          post_incident_report.destroy
          expect(Scheduler::KairosScheduler.jobs.size).to be(1)
          job = Scheduler::KairosScheduler.jobs
          expect(job.first['args'][0]['method']).to eq('deque_job')
          expect(job.first['args'][0]['id']).to eq(post_incident_report.id)
          expect(job.first['args'][0]['webhook_params']['to_invoke']).to eq('delete_pir')
        end
      end
    end

    describe 'before_update :set_access_token' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :draft) }

      context 'when publishing and access_token is not present' do
        it 'generates an access_token' do
          expect(pir.access_token).to be_nil
          pir.update!(state: :published)
          expect(pir.reload.access_token).to be_present
        end
      end

      context 'when publishing and access_token is already present' do
        it 'does not overwrite the existing access_token' do
          existing_token = 'existing_token_123'
          pir.update!(access_token: existing_token)
          pir.reload
          pir.update!(state: :published)
          expect(pir.reload.access_token).to eq(existing_token)
        end
      end

      context 'when not publishing (e.g., updating subject)' do
        it 'does not set access_token' do
          expect(pir.access_token).to be_nil
          pir.update!(subject: 'Updated subject')
          expect(pir.reload.access_token).to be_nil
        end
      end
    end

    describe 'after_commit :revoke_all_sharers_on_unpublish' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :published) }
      let(:sharer_user) { add_new_user(@account) }

      before do
        allow(Account).to receive(:current).and_return(@account)
        # Create sharers for the PIR
        Itil::Sharer.create!(
          account_id: @account.id,
          user_id: sharer_user.id,
          module_id: pir.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )
      end

      context 'when PIR state changes from published to draft' do
        it 'revokes all sharers' do
          expect { pir.update!(state: :draft) }.to change { pir.sharers.count }.from(1).to(0)
        end

        it 'calls PirRevokeAllService with auto_revoked flag' do
          expect(::Ticket::PirRevokeAllService).to receive(:new).with(
            pir: pir,
            revoked_by: @account.system_user_from_cache,
            auto_revoked: true
          ).and_call_original

          pir.update!(state: :draft)
        end
      end

      context 'when PIR state changes from draft to published' do
        let(:another_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end
        let(:draft_pir) { FactoryBot.create(:post_incident_report, ticket_id: another_ticket.id, updated_by: @agent.id, workspace_id: another_ticket.workspace_id, state: :draft) }

        before do
          Itil::Sharer.create!(
            account_id: @account.id,
            user_id: sharer_user.id,
            module_id: draft_pir.id,
            module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
          )
        end

        it 'does not revoke sharers' do
          expect { draft_pir.update!(state: :published) }.not_to change { draft_pir.sharers.count }
        end
      end

      context 'when PIR is already in draft state and is updated' do
        let(:another_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end
        let(:draft_pir) { FactoryBot.create(:post_incident_report, ticket_id: another_ticket.id, updated_by: @agent.id, workspace_id: another_ticket.workspace_id, state: :draft) }

        before do
          Itil::Sharer.create!(
            account_id: @account.id,
            user_id: sharer_user.id,
            module_id: draft_pir.id,
            module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
          )
        end

        it 'does not revoke sharers when subject is updated (stays in draft)' do
          expect { draft_pir.update!(subject: 'Updated subject') }.not_to change { draft_pir.sharers.count }
        end
      end
    end
  end

  describe 'methods' do
    let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

    describe '#content_html' do
      let(:s3_msg_path) { "#{Digest::SHA256.hexdigest(@account.id.to_s)}/#{post_incident_report.workspace_id}/tickets/#{ticket.id}/pir/#{post_incident_report.id}/msg.json" }
      let(:json_data) { JSON.generate({ 'msg': '<p>Hello World</p>' }) }

      context 'when content_html is present in S3' do
        before do
          allow(CloudAdapter::Storage).to receive(:read).with(s3_msg_path, S3_CONFIG[:post_incident_reports_bucket]).and_return(post_incident_report.content_html)
        end

        it 'returns the parsed content_html from S3' do
          expect(post_incident_report.content_html).to eq('<p>Hello World</p>')
        end

        it 'memoizes the content_html' do
          post_incident_report.instance_variable_set(:@content_html, nil) # to remove memoization if already set.
          expect(CloudAdapter::Storage).to receive(:read).once.with(s3_msg_path, S3_CONFIG[:post_incident_reports_bucket]).and_return(json_data)
          2.times { post_incident_report.content_html }
        end
      end
    end

    describe '#move_content_html' do
      before(:each) do

        allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow(CloudAdapter::Storage).to receive(:delete)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(EmailDelivery, anything)
      end

      after(:each) {}

      let(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: primary_workspace.display_id)
      end

      let(:new_workspace) { Workspace.create(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1) }

      let(:old_s3_path) { ::Ticket::PostIncidentReport::Constants.object_path(account_id: post_incident_report.account_id, workspace_id: post_incident_report.workspace_id, ticket_id: post_incident_report.ticket_id, id: post_incident_report.id) }
      let(:new_s3_path) { ::Ticket::PostIncidentReport::Constants.object_path(account_id: post_incident_report.account_id, workspace_id: new_workspace.display_id, ticket_id: post_incident_report.ticket_id, id: post_incident_report.id) }

      it 'enqueues a Sidekiq worker to move data' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ::MoveS3DataWorker, {
          old_s3_path: old_s3_path,
          new_s3_path: new_s3_path,
          old_bucket: S3_CONFIG[:post_incident_reports_bucket],
          new_bucket: S3_CONFIG[:post_incident_reports_bucket]
        })
        post_incident_report.update(workspace_id: new_workspace.display_id)
      end
    end

    describe '#store_message_to_s3' do
      let(:s3_msg_path) { "#{Digest::SHA256.hexdigest(@account.id.to_s)}/#{post_incident_report.workspace_id}/tickets/#{ticket.id}/pir/#{post_incident_report.id}/msg.json" }

      before do
        allow(CloudAdapter::Storage).to receive(:store)
      end

      it 'stores the content_html in S3' do
        expect(CloudAdapter::Storage).to receive(:store).with(s3_msg_path, JSON.generate({ 'msg': '<p>Hello World</p>' }), S3_CONFIG[:post_incident_reports_bucket])
        post_incident_report.send(:store_message_to_s3)
      end
    end

    describe '#remove_message_from_s3' do
      let(:s3_msg_path) { "#{Digest::SHA256.hexdigest(@account.id.to_s)}/#{post_incident_report.workspace_id}/tickets/#{ticket.id}/pir/#{post_incident_report.id}/msg.json" }

      before do
        allow(CloudAdapter::Storage).to receive(:delete)
      end

      it 'removes the message from S3' do
        expect(CloudAdapter::Storage).to receive(:delete).with(s3_msg_path, S3_CONFIG[:post_incident_reports_bucket])
        post_incident_report.send(:remove_message_from_s3)
      end
    end

    describe '#s3_msg_path' do
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

      it 'returns the correct S3 object path' do
        expect(post_incident_report.send(:s3_msg_path)).to eq("#{Digest::SHA256.hexdigest(@account.id.to_s)}/#{post_incident_report.workspace_id}/tickets/#{ticket.id}/pir/#{post_incident_report.id}/msg.json")
      end
    end

    describe '#update_state_if_changed' do
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, state: Helpdesk::PostIncidentReport.states['published'], updated_by: @agent.id, workspace_id: ticket.workspace_id) }

      context 'when any field other than state is changed' do
        it 'updates the state to draft' do
          post_incident_report.subject = 'New subject'
          post_incident_report.save

          expect(post_incident_report.state).to eq('draft')
        end
      end

      context 'when only the state field is changed' do
        it 'does not trigger callback (guard clause prevents it)' do
          post_incident_report.update!(state: :draft)
          post_incident_report.update!(state: :published)

          expect(post_incident_report.state).to eq('published')
        end
      end
    end

    describe '#to_liquid' do
      it 'returns a PostIncidentReportDrop' do
        pir_drop = post_incident_report.to_liquid
        expect(pir_drop).to be_a(Helpdesk::PostIncidentReportDrop)
        expect(pir_drop.id).to eq(post_incident_report.human_display_id)
        expect(pir_drop.title).to eq(post_incident_report.subject)
        expect(pir_drop.url).to eq("#{@account.full_url}/a/tickets/#{post_incident_report.ticket.display_id}/post-incident-report")
      end
    end

    describe '#handle_record_not_unique' do
      it 'throws error' do
        FactoryBot.create(:post_incident_report, ticket_id: ticket.id, state: Helpdesk::PostIncidentReport.states['published'], updated_by: @agent.id, workspace_id: ticket.workspace_id)
        pir = FactoryBot.build(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id)
        pir.save
        expect(pir.errors[:ticket_id]).to include('has already been taken')
      end
    end

    describe '#schedule_delete_job' do
      context 'when schedule_delete_job is called' do
        it 'enqueues a job in kairos' do
          post_incident_report.send(:schedule_delete_job)
          expect(Scheduler::KairosScheduler.jobs.size).to be(1)
          job = Scheduler::KairosScheduler.jobs
          expect(job.first['args'][0]['method']).to eq('enque_job')
          expect(job.first['args'][0]['id']).to eq(post_incident_report.id)
          expect(job.first['args'][0]['webhook_params']['to_invoke']).to eq('delete_pir')
        end
      end
    end

    describe '#set_access_token' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id) }

      context 'when access_token is not present' do
        it 'generates and sets a new access_token' do
          pir.access_token = nil
          pir.send(:set_access_token)
          expect(pir.access_token).to be_present
          expect(pir.access_token).to be_a(String)
          expect(pir.access_token.length).to eq(64) # SHA256 hexdigest length
        end
      end

      context 'when access_token is already present' do
        it 'does not overwrite the existing access_token' do
          existing_token = 'existing_token_value'
          pir.access_token = existing_token
          pir.send(:set_access_token)
          expect(pir.access_token).to eq(existing_token)
        end
      end
    end

    describe '#publishing?' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :draft) }

      context 'when state is changing to published' do
        it 'returns true' do
          pir.state = 'published'
          expect(pir.send(:publishing?)).to be true
        end
      end

      context 'when state is already published and not changing' do
        it 'returns false' do
          pir.update!(state: 'published')
          pir.reload
          # No state change, should return false
          expect(pir.send(:publishing?)).to be false
        end
      end

      context 'when state is changing to draft' do
        let(:published_pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :published) }

        it 'returns false' do
          published_pir.state = 'draft'
          expect(published_pir.send(:publishing?)).to be false
        end
      end
    end

    describe '#state_changed_from_published_to_draft?' do
      # This method is provided by Itil::PirApprovalMechanism concern
      # Tests here validate the after_commit context (tracking: :saved)
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :published) }

      context 'when state changes from published to draft' do
        it 'returns true with tracking: :saved' do
          pir.update!(state: :draft)
          expect(pir.send(:state_changed_from_published_to_draft?, tracking: :saved)).to be true
        end
      end

      context 'when state changes from draft to published' do
        let(:another_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end
        let(:draft_pir) { FactoryBot.create(:post_incident_report, ticket_id: another_ticket.id, updated_by: @agent.id, workspace_id: another_ticket.workspace_id, state: :draft) }

        it 'returns false with tracking: :saved' do
          draft_pir.update!(state: :published)
          expect(draft_pir.send(:state_changed_from_published_to_draft?, tracking: :saved)).to be false
        end
      end

      context 'when state does not change (draft PIR stays draft)' do
        let(:another_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end
        let(:draft_pir) { FactoryBot.create(:post_incident_report, ticket_id: another_ticket.id, updated_by: @agent.id, workspace_id: another_ticket.workspace_id, state: :draft) }

        it 'returns false with tracking: :saved' do
          # Update subject which keeps PIR in draft state (auto-transition to draft)
          draft_pir.update!(subject: 'New subject')
          expect(draft_pir.send(:state_changed_from_published_to_draft?, tracking: :saved)).to be false
        end
      end
    end

    describe '#revoke_all_sharers_on_unpublish' do
      let(:pir) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: @agent.id, workspace_id: ticket.workspace_id, state: :published) }
      let(:sharer_user) { add_new_user(@account) }

      before do
        allow(Account).to receive(:current).and_return(@account)
        # Create a sharer for the PIR
        Itil::Sharer.create!(
          account_id: @account.id,
          user_id: sharer_user.id,
          module_id: pir.id,
          module_type: Itil::Sharer::MODULE_TYPES[:post_incident_report]
        )
      end

      it 'calls PirRevokeAllService when PIR transitions from published to draft' do
        expect(::Ticket::PirRevokeAllService).to receive(:new).with(
          pir: pir,
          revoked_by: @account.system_user_from_cache,
          auto_revoked: true
        ).and_call_original

        pir.update!(state: :draft)
      end

      it 'revokes all sharers when PIR moves from published to draft' do
        expect { pir.update!(state: :draft) }.to change { pir.sharers.count }.from(1).to(0)
      end
    end
  end

  describe 'scopes' do
    describe '.permissible' do
      let(:user) { add_new_user(@account) }
      let(:ticket) { create_ticket }
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: ticket.id, updated_by: user.id, workspace_id: ticket.workspace_id) }

      context 'when user has permission' do
        before do
          allow(Helpdesk::Ticket).to receive(:permissible_query).with(user).and_return("helpdesk_tickets.id = #{ticket.id}")
        end

        it 'returns the post incident reports associated with permissible tickets' do
          expect(Helpdesk::PostIncidentReport.permissible(user)).to eq([post_incident_report])
        end
      end

      context 'when user does not have permission' do
        before do
          allow(Helpdesk::Ticket).to receive(:permissible_query).with(user).and_return('1 = 0')
        end

        it 'returns an empty array' do
          expect(Helpdesk::PostIncidentReport.permissible(user)).to eq([])
        end
      end
    end
  end
end
