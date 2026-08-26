# frozen_string_literal: true

require 'spec_helper'

describe Support::Delegator::TicketContactDelegator, type: :validation do
  include ClientHelper

  let(:client) { Account.current.workspaces.primary_workspace }
  let(:email_domain) { Faker::Internet.domain_name }
  let(:email) { "#{Faker::Name.first_name}@#{email_domain}" }

  before(:each) do
    allow(Portal).to receive(:current).and_return(@account.main_portal)
    allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
    allow_any_instance_of(Workspace).to receive(:email_domains).and_return([email_domain])
  end

  describe '#valid?', account_mode: :msp do
    context 'when email is missing' do
      it 'adds error for blank email' do
        delegator = described_class.new(requester_email: nil)
        expect(delegator).to be_invalid
        expect(delegator.errors[:requester]).to include('support_portal_invalid_contact')
      end
    end

    context 'when contact is deactivated' do
      let(:deactivated_contact) { @account.users.create(name: Faker::Name.name, email: "#{Faker::Name.first_name}@#{email_domain}", deleted: true) }

      it 'adds error if contact is deactivated' do
        deactivated_contact.make_current
        delegator = described_class.new(requester_email: deactivated_contact.email)
        expect(delegator).to be_invalid
        expect(delegator.errors[:requester]).to include('support_portal_invalid_contact')
      end
    end

    context 'when logged in user is present' do
      let(:contact) { @account.users.create(name: Faker::Name.name, email: "#{Faker::Name.first_name}@#{email_domain}", helpdesk_agent: false, member_workspaces: [client]) }

      context 'when user is an contact' do
        before { contact.make_current }

        it 'returns false when client is nil' do
          allow(contact).to receive(:member_workspaces).and_return([])
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_invalid
        end

        it 'returns true when domain matches client email domains' do
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_valid
        end

        it 'returns true when client has no domains and user domain does not match any other client' do
          allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_valid
        end

        it 'returns true when requester email has no contact record but domain matches' do
          unknown_email = "unknown@#{email_domain}"
          expect(Account.current.users.find_by(email: unknown_email)).to be_nil
          delegator = described_class.new(requester_email: unknown_email)
          expect(delegator).to be_valid
        end

        it 'returns true when client has no domains and user domain does not match any other client' do
          allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([])
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_valid
        end
      end

      context 'when user is an agent' do
        let(:other_agent) { @account.users.create(name: 'Agent', email: "agent1#{Faker::Name.first_name}@#{email_domain}", helpdesk_agent: true, member_workspaces: [client]) }
        let(:msp_agent) { @account.users.create(name: 'Agent', email: "agent2#{Faker::Name.first_name}@#{email_domain}", helpdesk_agent: true, member_workspaces: [@account.msp_client]) }
        let(:msp_client) { @account.msp_client }

        before do
          msp_agent.make_current
        end

        context 'when contact is present and contact is not part of msp client' do
          it 'returns false' do
            msp_agent.make_current
            delegator = described_class.new(requester_email: contact.email)
            expect(delegator).to be_invalid
          end
        end

        context 'when contact is present and contact is part of msp client' do

          it 'returns true if email domain matches client' do
            msp_contact = @account.users.create(name: Faker::Name.name, email: "#{Faker::Name.first_name}@#{email_domain}", helpdesk_agent: false, member_workspaces: [@account.msp_client])
            delegator = described_class.new(requester_email: msp_contact.email)
            expect(delegator).to be_valid
          end

          it 'returns false if email domain does not match client' do
            msp_contact = @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, helpdesk_agent: false, member_workspaces: [@account.msp_client])
            delegator = described_class.new(requester_email: msp_contact.email)
            expect(delegator).to be_invalid
          end
        end

        context 'when contact is not present' do
          it 'returns true if email domain matches client' do
            delegator = described_class.new(requester_email: "#{Faker::Name.first_name}@#{email_domain}")
            expect(delegator).to be_valid
          end

          it 'returns false if email domain does not match client' do
            delegator = described_class.new(requester_email: Faker::Internet.email)
            expect(delegator).to be_invalid
          end
        end

        context 'when client has no email domains' do
          before do
            allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
          end

          it 'returns true if domain does not match any client' do
            delegator = described_class.new(requester_email: msp_agent.email)
            expect(delegator).to be_valid
          end
        end
      end
    end

    context 'when logged in user is not present' do
      context 'and contact is present' do
        let(:contact) { @account.users.create(name: Faker::Name.name, email: "#{Faker::Name.first_name}@#{email_domain}", member_workspaces: [client]) }

        before(:each) do
          User.reset_current
        end

        it 'returns true when domain matches contact client domain' do
          delegator = described_class.new(requester_email: contact.email)
          expect(delegator).to be_valid
        end

        it 'returns false when domain does not match contact client domain' do
          contact.update(email: Faker::Internet.email)
          delegator = described_class.new(requester_email: contact.email)
          expect(delegator).to be_invalid
        end

        it 'returns true if contact has no domain and contact domain does not match any other client' do
          allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
          delegator = described_class.new(requester_email: contact.email)
          expect(delegator).to be_valid
        end

        it 'returns true if client has no domain and contact domain does not match any other client' do
          contact_without_client = @account.users.create(name: Faker::Name.name, email: "#{Faker::Name.first_name}@#{email_domain}", member_workspaces: [client])
          allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
          allow_any_instance_of(described_class).to receive(:domain_matches_any_workspace?).and_return(false)
          delegator = described_class.new(requester_email: contact_without_client.email)
          expect(delegator).to be_valid
        end
      end

      context 'and contact is not present' do
        it 'returns false if domain matches an existing client' do
          allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([])
          allow_any_instance_of(described_class).to receive(:domain_matches_any_workspace?).and_return(true)
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_invalid
        end

        it 'returns false if domain does not match any client' do
          allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
          delegator = described_class.new(requester_email: Faker::Internet.email)
          expect(delegator).to be_invalid
        end

        it 'returns true for fallback guest validation when matching workspace IDs exist' do
          allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_valid
        end

        it 'returns false for fallback guest validation when no matching workspace IDs exist' do
          allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([])
          delegator = described_class.new(requester_email: email)
          expect(delegator).to be_invalid
        end
      end
    end
  end

  describe 'requested_for validations', account_mode: :msp do
    let(:client) { Account.current.workspaces.primary_workspace }
    let(:email_domain) { Faker::Internet.domain_name }
    let(:requester) { @account.users.create(name: Faker::Name.name, email: "req@#{email_domain}", helpdesk_agent: false, member_workspaces: [client]) }

    before do
      allow(Portal).to receive(:current).and_return(@account.main_portal)
      allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([email_domain])
      requester.make_current
    end

    it 'does not validate requested_for when same as requester' do
      delegator = described_class.new(requester_email: requester.email, requested_for_email: requester.email)
      expect(delegator).to be_valid
      expect(delegator.errors[:requested_for]).to be_blank
    end

    it 'adds error when requested_for contact is deactivated' do
      requested_for = @account.users.create(name: 'Deactivated', email: "rf@#{email_domain}", deleted: true, member_workspaces: [client])
      delegator = described_class.new(requester_email: requester.email, requested_for_email: requested_for.email)
      expect(delegator).to be_invalid
      expect(delegator.errors[:requested_for]).to include('support_portal_invalid_contact')
    end

    it 'is valid when requested_for belongs to workspace and domain matches' do
      requested_for = @account.users.create(name: 'Active', email: "rf_active@#{email_domain}", deleted: false, member_workspaces: [client])
      delegator = described_class.new(requester_email: requester.email, requested_for_email: requested_for.email)
      expect(delegator).to be_valid
    end

    it 'validates requested_for for service requests' do
      requested_for = @account.users.create(name: 'Active', email: "rf_sr@#{email_domain}", deleted: false, member_workspaces: [client])
      delegator = described_class.new(requester_email: requester.email, requested_for_email: requested_for.email, ticket_type: :service_request)
      expect(delegator).to be_valid
      expect(delegator.errors[:requested_for]).to be_blank
    end

    it 'handles nil requested_for_email when forced applicable in service request' do
      delegator = described_class.new(requester_email: requester.email, requested_for_email: nil, ticket_type: :service_request)
      allow(delegator).to receive(:requested_for_applicable?).and_return(true)
      expect(delegator).to be_invalid
      expect(delegator.errors[:requested_for]).to include('support_portal_invalid_contact')
    end
  end

  describe 'logged-in with no workspace domains and conflicting domain', account_mode: :msp do
    let(:client) { Account.current.workspaces.primary_workspace }
    let(:email_domain) { Faker::Internet.domain_name }
    let(:contact) { @account.users.create(name: 'Contact', email: "c@#{email_domain}", helpdesk_agent: false, member_workspaces: [client]) }

    before do
      allow(Portal).to receive(:current).and_return(@account.main_portal)
      allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
      contact.make_current
    end

    it 'returns invalid when domain matches another active workspace' do
      allow_any_instance_of(described_class).to receive(:domain_matches_any_workspace?).and_return(true)
      delegator = described_class.new(requester_email: "x@#{email_domain}")
      expect(delegator).to be_invalid
      expect(delegator.errors[:requester]).to include('support_portal_invalid_contact')
    end
  end

  describe 'guest fallback branch (workspaces without domain mapping)', account_mode: :msp do
    let(:client) { Account.current.workspaces.primary_workspace }
    let(:email_domain) { Faker::Internet.domain_name }

    before do
      User.reset_current
      allow(Portal).to receive(:current).and_return(@account.main_portal)
      allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_return([client])
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([])
    end

    it 'returns true when no domain matches any workspace' do
      allow_any_instance_of(described_class).to receive(:domain_matches_any_workspace?).and_return(false)
      delegator = described_class.new(requester_email: "guest@#{email_domain}")
      expect(delegator).to be_valid
      expect(delegator.errors[:requester]).to be_blank
    end

    it 'returns false when domain matches some workspace' do
      allow_any_instance_of(described_class).to receive(:domain_matches_any_workspace?).and_return(true)
      delegator = described_class.new(requester_email: "guest@#{email_domain}")
      expect(delegator).to be_invalid
      expect(delegator.errors[:requester]).to include('support_portal_invalid_contact')
    end
  end

  describe 'portal workspaces integration', account_mode: :msp do
    let(:email_domain) { Faker::Internet.domain_name }

    before do
      User.reset_current
      allow(Portal).to receive(:current).and_return(@account.main_portal)
      allow_any_instance_of(described_class).to receive(:current_portal_workspaces).and_call_original
      allow_any_instance_of(Workspace).to receive(:email_domains).and_return([email_domain])
    end

    it 'consults portal workspaces when validating guest contact membership' do
      portal_workspace = @account.main_portal.workspaces.active_workspaces.first
      contact = @account.users.create(name: 'GuestContact', email: "guestc@#{email_domain}", helpdesk_agent: false, member_workspaces: [portal_workspace])
      delegator = described_class.new(requester_email: contact.email)
      expect(delegator).to be_valid
    end
  end
end
