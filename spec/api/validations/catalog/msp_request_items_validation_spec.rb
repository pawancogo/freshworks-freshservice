# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Catalog::RequestItemsValidation, type: :model, account_mode: :msp do
  include ClientHelper
  include Catalog::ItemHelper
  describe 'MSP request items validation' do
    let(:client) { create_client(@account) }
    let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:item) { create_service_item(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    let(:requester) { Account.current.contacts.first }

    let(:params) do
      {
        workspace_id: client.display_id,
        email: Faker::Internet.email,
        requested_for: Faker::Internet.email,
        requested_for_id: requester.id
      }
    end
    let(:validator) { described_class.new(params, item, requester) }

    before do
      allow(CustomTranslate).to receive(:by_strategy).and_return('error')
    end
    describe 'workspace_object' do
      before do
        allow_any_instance_of(Account).to receive_message_chain(:workspaces_from_cache, :find_by).and_return(client)
      end

      it 'fetches workspace from cache' do
        expect(validator.send(:workspace_object)).to eq(client)
      end

      it 'uses workspace_id when present on validator' do
        validator.workspace_id = client.display_id
        expect(validator.send(:workspace_object)).to eq(client)
      end

      it 'falls back to current_context display_id when workspace_id is nil' do
        validator.workspace_id = nil
        validator.instance_variable_set(:@current_context, double(display_id: client.display_id))
        expect(validator.send(:workspace_object)).to eq(client)
      end
    end

    describe '#requester_domain_validation' do
      before do
        allow(requester).to receive(:present?).and_return(true)
        allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(true)
      end

      it 'returns early when requester present and exactly_one_workspace_without_permissible_domain? is true' do
        expect { validator.send(:requester_domain_validation) }.not_to change { validator.errors[:requester] }
      end

      context 'when requester is nil' do
        before do
          validator.instance_variable_set(:@requester, nil)
        end

        it 'returns early with no errors' do
          expect { validator.send(:requester_domain_validation) }.not_to change { validator.errors[:requester] }
        end
      end
    end

    describe '#requested_for_email_validation' do
      context 'when workspace_object is nil' do
        before do
          allow(validator).to receive(:workspace_object).and_return(nil)
        end

        it 'returns early' do
          expect { validator.send(:requested_for_email_validation) }.not_to change { validator.errors[:requested_for] }
        end
      end

      context 'when workspace_object is not nil' do
        before do
          allow(validator).to receive(:workspace_object).and_return(client)
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Account).to receive_message_chain(:helpdesk_permissible_domains, :find_by).and_return(nil)
        end

        it 'calls validate_existing_user when workspace is not primary' do
          expect(validator).to receive(:validate_existing_user).with(attribute_name: :requested_for, email: params[:requested_for]).and_call_original
          validator.send(:requested_for_email_validation)
        end
      end

      context 'when workspace is primary - skips validate_existing_user' do
        before do
          workspace_double = double(primary?: true, email_domains: [])
          allow(validator).to receive(:workspace_object).and_return(workspace_double)
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
          allow_any_instance_of(Account).to receive_message_chain(:helpdesk_permissible_domains, :find_by).and_return(nil)
        end

        it 'does not invoke validate_existing_user' do
          expect(validator).not_to receive(:validate_existing_user)
          validator.send(:requested_for_email_validation)
        end
      end
    end

    describe '#email_validation' do
      before do
        allow(validator).to receive(:workspace_object).and_return(client)
        allow(validator).to receive(:contact_by_email).and_return(nil)
      end

      it 'invokes validate_email_domain when no email errors' do
        expect(validator).to receive(:validate_email_domain).with(attribute_name: :email, email: params[:email]).and_return(nil)
        validator.send(:email_validation)
      end

      context 'when email already has errors' do
        before do
          validator.errors.add(:email, 'some error')
          allow(validator).to receive(:validate_existing_user).and_return(nil)
        end

        it 'does not invoke validate_email_domain' do
          expect(validator).not_to receive(:validate_email_domain)
          validator.send(:email_validation)
        end
      end
    end

    describe '#validate_email_domain' do
      context 'when reset context with single workspace without permissible domain' do
        before do
          validator.instance_variable_set(:@reset_context, true)
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(true)
        end

        it 'returns when reset context with single workspace without permissible domain' do
          expect { validator.send(:validate_email_domain, attribute_name: :email, email: 'a@b.com') }.not_to change { validator.errors[:email] }
        end
      end

      context 'when domain is explicitly allowed for workspace' do
        let(:client_with_email_domain) { create_client(@account, email_domains: ['ok.com']) }
        before do
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
          allow(validator).to receive(:workspace_object).and_return(client_with_email_domain)
        end
        it 'returns when domain is explicitly allowed for workspace' do
          expect { validator.send(:validate_email_domain, attribute_name: :email, email: 'x@ok.com') }.not_to change { validator.errors[:email] }
        end
      end

      context 'when domain is not mapped to another workspace' do
        before do
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
          allow(validator).to receive(:workspace_object).and_return(client)
          allow_any_instance_of(Account).to receive_message_chain(:helpdesk_permissible_domains, :find_by).and_return(nil)
        end

        it 'returns when domain is not mapped to another workspace' do
          expect { validator.send(:validate_email_domain, attribute_name: :email, email: 'x@unknown.com') }.not_to change { validator.errors[:email] }
        end
      end

      context 'when domain is mapped to another workspace' do
        before do
          allow(validator).to receive(:contact_by_email).and_return(nil)
          allow_any_instance_of(Helpdesk::Email::Msp::DomainUtil).to receive(:exactly_one_workspace_without_permissible_domain?).and_return(false)
          allow(validator).to receive(:workspace_object).and_return(client)
          allow_any_instance_of(Account).to receive_message_chain(:helpdesk_permissible_domains, :find_by).and_return(double('Domain'))
        end

        it 'adds error for domain mapped to another client' do
          validator.send(:validate_email_domain, attribute_name: :email, email: 'x@mapped.com')
          expect(validator.errors[:email]).to include('error')
        end
      end
    end

    describe '#validate_existing_user' do
      before do
        allow(validator).to receive(:workspace_object).and_return(client)
      end

      it 'returns early when contact is agent and attribute is :email' do
        contact = double(agent?: true)
        allow(validator).to receive(:contact_by_email).with(email: 'a@b.com').and_return(contact)
        expect { validator.send(:validate_existing_user, attribute_name: :email, email: 'a@b.com') }.not_to change { validator.errors[:email] }
      end

      it 'adds error when contact is agent for non-email attribute and does not belong to workspace' do
        contact = double(agent?: true, belongs_to_workspace?: false)
        allow(validator).to receive(:contact_by_email).with(email: 'a@b.com').and_return(contact)
        validator.send(:validate_existing_user, attribute_name: :requested_for, email: 'a@b.com')
        expect(validator.errors[:requested_for]).to include('error')
      end
    end
  end
end
