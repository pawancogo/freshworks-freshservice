# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../../components/ticket/spec/helpers/ticket/archival_helper.rb'
require  Rails.root.join('components/ams/spec/helpers/ams/configs_helper.rb')

RSpec.describe ServiceObjects::User::Forget do
  include Itil::ReleaseHelper
  include Ticket::ArchivalHelper

  let(:user) { add_new_user(@account) }

  describe '#hard_forget!' do
    include Ams::ConfigsHelper
    context 'AMS' do

      let(:ams_queue) { Sidekiq::Queue.new('alert_management_low') }

      it 'enqueues Ams::ForgetUser if Ams Config is present' do
        Config.destroy_alert_management!
        save_alert_config unless Ams.account_config.present?

        Sidekiq::Testing.disable! do
          expect do
            described_class.new(user).hard_forget!
          end.to change(ams_queue, :size).by(1)
          expect { user.reload }.to raise_error ActiveRecord::RecordNotFound
        end
      end

      it 'does not enqueues Ams::ForgetUser if Ams config is absent' do
        Config.destroy_alert_management!

        Sidekiq::Testing.disable! do
          expect do
            described_class.new(user).hard_forget!
          end.to change(ams_queue, :size).by(0)
          expect { user.reload }.to raise_error ActiveRecord::RecordNotFound
        end
      end
    end

    context 'ocs' do
      it "forgetting an ocs user" do
        expect(Oncall::Api::User).to receive(:forget).with(user.id, @account.id)
        expect_any_instance_of(User).to receive(:ocs_in_sync?).at_least(:once).and_return(true)

        Sidekiq::Testing.inline! do
          described_class.new(user).forget
        end
      end
    end

    context 'gdpr' do
      before_all do
        @account.make_current
      end

      it "forgetting an user who requested_for archived tickets" do
        tkt = @account.tickets.create(requester_id: user.id, status: 5)
        stub_archived_lego_record(tkt.id)
        Sidekiq::Testing.inline! do
          described_class.new(user).hard_forget!
        end

        arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt.id)
        arch_ticket.should be_nil
        expect { user.reload }.to raise_error ActiveRecord::RecordNotFound
      end

      it "forgetting an user for whom archived tickets where requested" do
        requestor = add_new_user(@account)
        tkt = @account.tickets.create(requester_id: requestor.id, status: 5)
        tkt.build_itil_ticket(requested_for: user.id).save
        stub_archived_lego_record(tkt.id)
        Sidekiq::Testing.inline! do
          described_class.new(user).hard_forget!
        end

        arch_ticket = Account.current.archived_tickets.find_by(ticket_id: tkt.id)
        arch_ticket.should be_nil
        expect { user.reload }.to raise_error ActiveRecord::RecordNotFound
      end
    end
  end

  describe 'has_made_system_changes?' do
    it 'should return true if user has created release' do
      create_release(requester_id: user.id)
      expect(described_class.new(user).send(:has_made_system_changes?)).to be_truthy
    end

    it 'should return false if user has not created any items' do
      expect(described_class.new(user).send(:has_made_system_changes?)).to be_falsey
    end
  end

  describe 'appcues' do
    it "forgetting an user should get removed from appcues" do
      allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
      Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
      allow(Rails.env).to receive(:production?).and_return(true)
      Account::AppcuesUserDeleteWorker.jobs.clear
      response = {'uid' => 123}.to_json
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(response)
      Sidekiq::Testing.inline! do
        described_class.new(user).forget
      end
      expect(user.forgotten?).to(be_truthy)
    end

    it "forgetting an user should get removed but throws 404 from appcues" do
      allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
      Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
      allow(Rails.env).to receive(:production?).and_return(true)
      Account::AppcuesUserDeleteWorker.jobs.clear
      error = OpenStruct.new
      error.code = 404
      error.body = 'Not Found'
      exception = RestClient::NotFound.new(error)
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(exception)
      Sidekiq::Testing.inline! do
        described_class.new(user).forget
      end
      expect(user.forgotten?).to(be_truthy)
    end

    it "raises InternalServerError when Appcues handler returns 500" do
      allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
      Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
      allow(Rails.env).to receive(:production?).and_return(true)

      Account::AppcuesUserDeleteWorker.jobs.clear

      error = RestClient::InternalServerError.new
      allow(error).to receive(:message).and_return("500 Internal Server Error")
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(error)

      Sidekiq::Testing.inline! do
        expect do
          described_class.new(user).forget
        end.to raise_error(RestClient::InternalServerError)
      end
    end

    it "raises RestClient::BadRequest when Appcues returns 400" do
      allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(false)
      Account.current.clear_analytics_disabled! if Account.current.analytics_disabled?
      allow(Rails.env).to receive(:production?).and_return(true)

      Account::AppcuesUserDeleteWorker.jobs.clear

      error = RestClient::BadRequest.new
      allow(error).to receive(:message).and_return("400 Invalid Params")
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(error)

      Sidekiq::Testing.inline! do
        expect do
          described_class.new(user).forget
        end.to raise_error(RestClient::BadRequest)
      end
    end
  end

  describe 'email domain validation during forget' do
    include WorkspaceHelper

    context 'when account mode is MSP', account_mode: :msp do
      let(:amazon_ws) { create_workspaces(name: "amazon@#{Time.now.to_i}", primary: false) }
      let(:flipkart_ws) { create_workspaces(name: "flipkart@#{Time.now.to_i}", primary: false) }

      it 'allows forgetting a contact from default client when primary email domain belongs to another client' do
        # Create contact FIRST with email domain that will later be mapped to another client
        contact = add_new_user(@account, {
          email: "testuser#{Time.now.to_i}@amazon.com",
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        })
        expect(contact.tagged_workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)

        # THEN map the domain to another workspace (simulating the bug scenario)
        create_permissible_domain(ws_id: amazon_ws.display_id, domains: ['amazon.com'])

        # Now try to forget - this should succeed with our fix
        result = described_class.new(contact).forget

        expect(result).to be_truthy
        expect(contact.forgotten?).to be_truthy
        expect(contact.email).to be_nil
      end

      it 'allows forgetting a contact from default client when secondary email domain belongs to another client' do
        primary_email = "testuser#{Time.now.to_i}@test.com"
        secondary_email = "secondary#{Time.now.to_i}@amazon.com"

        # Create contact FIRST with primary email
        contact = add_new_user(@account, {
          email: primary_email,
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        })
        # Add secondary email with domain that will later be mapped to another client
        contact.user_emails.build(email: secondary_email, primary_role: false)
        contact.save!
        contact.reload

        expect(contact.tagged_workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        expect(contact.user_emails.count).to eq(2)

        # THEN map the domain to another workspace (simulating the bug scenario)
        create_permissible_domain(ws_id: amazon_ws.display_id, domains: ['amazon.com'])

        # Now try to forget - this should succeed with our fix
        result = described_class.new(contact).forget

        expect(result).to be_truthy
        expect(contact.forgotten?).to be_truthy
        expect(contact.email).to be_nil
      end

      it 'allows forgetting a contact from non-primary client when email domain belongs to another client' do
        # Create contact FIRST in flipkart client with email domain that will later be mapped to amazon client
        contact = add_new_user(@account, {
          email: "testuser#{Time.now.to_i}@amazon.com",
          workspace_id: flipkart_ws.display_id
        })
        expect(contact.tagged_workspace_id).to eq(flipkart_ws.display_id)

        # THEN map the domain to another workspace (simulating the bug scenario)
        create_permissible_domain(ws_id: amazon_ws.display_id, domains: ['amazon.com'])

        # Now try to forget - this should succeed with our fix
        result = described_class.new(contact).forget

        expect(result).to be_truthy
        expect(contact.forgotten?).to be_truthy
        expect(contact.email).to be_nil
      end
    end

    def create_permissible_domain(ws_id:, domains:)
      ws = Account.current.workspaces.find_by(display_id: ws_id)
      ws.helpdesk_permissible_domains.destroy_all
      ws.clear_helpdesk_permissible_domains_from_cache
      domains.each do |domain|
        domain_record = Account.current.helpdesk_permissible_domains.new
        domain_record.workspace_id = ws_id
        domain_record.domain = domain
        domain_record.save!
      end
    end
  end
end
