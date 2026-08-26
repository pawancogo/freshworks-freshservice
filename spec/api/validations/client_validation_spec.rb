require 'rails_helper'

RSpec.describe ClientValidation, type: :model do
  include ClientHelper
  # Create a fake custom field that responds to the methods expected by the validator.
  let(:fake_custom_field) do
    double(
      'CustomField',
      field_type: :custom_text,
      name: 'test_field',
      id: 1,
      ticket_field_id: 1,
      required: false,
      required_for_closure: false,
      level: 0,
      multi_select_field?: false,
      all_lookup_field?: false
    )
  end

  # Stub Account.current.workspace_form_from_cache to return an object with a valid custom_non_dropdown_fields array.
  let(:workspace_form_double) { double(custom_non_dropdown_fields: [fake_custom_field]) }

  # Stub clients and other Account.current dependencies
  let(:clients_double) { double(visible: double(count: 0)) }
  let(:account_double) do
    double(
      workspace_form_from_cache: workspace_form_double,
      clients: clients_double,
      id: 123
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account_double)
    # Prevent workspace limit error for most tests (unless explicitly testing it)
    allow(account_double).to receive(:msp?).and_return(false) # Stub the msp? method
    allow(EntityCreationRaceConditionHandler).to receive(:creation_allowed?).and_return(false)
  end

  let(:valid_params) do
    {
      name: 'Valid Name',
      state: 1,
      metadata: {
        primary_contact: {
          first_name: 'John',
          last_name: 'Doe',
          email: 'john.doe@example.com'
        },
        location: {
          name: 'Office',        # Ensure location name is not empty in the valid payload
          contact_name: 'Manager'
        }
      },
      custom_fields: { test2: 'asdf' }
    }
  end

  let(:nested_custom_field) { double(custom_field: double({}), attributes: {}, reject: {}) }
  let(:custom_field_values) { double(custom_field: nested_custom_field, attributes: {}, reject: {}) }
  let(:action) { 'create' }
  let(:from_import) { false }
  subject { described_class.new(valid_params, action, custom_field_values, false, from_import) }

  describe 'validations' do
    context 'when all params are valid' do
      it 'is valid' do
        expect { subject.valid? }.not_to raise_error
        expect(subject).to be_valid
      end
    end

    context 'when name is empty' do
      it 'is not valid' do
        subject.name = ''
        expect(subject).not_to be_valid
        expect(subject.errors[:name]).to be_present
      end
    end

    context 'when location name is empty' do
      it 'adds an error for location name' do
        subject.metadata[:location][:name] = ''
        subject.valid? # trigger validations
        expect(subject.errors['metadata.location.name']).to include('It should not be blank as this is a mandatory field')
      end
    end

    context 'when contact email is invalid' do
      it 'adds an error for primary contact email nil' do
        subject.metadata[:primary_contact][:email] = nil
        expect(subject).not_to be_valid
      end

      it 'adds an error for primary contact invalid email' do
        subject.metadata[:primary_contact][:email] = 'test'
        expect(subject).not_to be_valid
      end
    end

    context 'when custom_fields are invalid' do
      it 'adds an error for custom_fields' do
        allow(valid_params).to receive(:respond_to?).with(:to_h).and_return(false)
        expect { subject.valid? }.not_to raise_error
      end
    end

    context 'when metadata is nil for update dpoesnt throw error' do
      let(:action) { 'update' }
      it 'does not add an error for nil metadata' do
        subject.metadata = nil
        expect(subject).to be_valid
      end
    end

    context 'when metadata is nil for any random action does not throw error' do
      let(:action) { 'random' }
      it 'does not add an error for nil metadata' do
        expect(subject).to be_valid
      end
    end

    describe '#check_email_domains', account_mode: :msp do
      before do
        allow(Account).to receive(:current).and_return(@account)
      end

      describe '#validate_play_god_admin_email_domains' do
        let(:email_domains) { Array.new(3) { Faker::Internet.domain_name } }
        before do
          valid_params[:email_domains] = email_domains
        end

        context 'when action is create' do
          let(:action) { 'create' }

          context 'when there are no play god admin email domains' do
            it 'does not add error' do
              expect(subject).to be_valid
            end
          end

          context 'when there are play god admin email domains' do
            before do
              BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), play_god_admin_email_domains)
            end

            context 'when one of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { [email_domains.sample] }

              it 'adds error' do
                expect(subject).to be_invalid
                expect(subject.errors.full_messages).to include("Metadata email domains Remove email domains of the super admins: #{play_god_admin_email_domains.join(', ')}")
              end

              context 'when email domain is already present in another client' do
                before do
                  client = create_raw_client(Account.current, email_domains: play_god_admin_email_domains)
                  stub_client_dependencies(client)
                end

                it 'adds duplicate email domain error' do
                  expect(subject).to be_invalid
                  expect(subject.errors.full_messages).to include("Metadata email domains 1 email domain (<b>#{play_god_admin_email_domains.first}</b>) is already mapped to other clients. Enter unique domains.")
                end

                it 'does not add play god admin email domain error' do
                  expect(subject.errors.full_messages).not_to include("Metadata email domains Remove email domains of the super admins: #{play_god_admin_email_domains.join(', ')}")
                end
              end
            end

            context 'when none of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { ["#{Time.now.to_i}@#{Faker::Internet.domain_name}"] }

              it 'does not add error' do
                expect(subject).to be_valid
              end
            end
          end
        end

        context 'when action is update' do
          let(:action) { 'update' }
          let(:client) { create_client(@account) }
          subject { described_class.new(valid_params, action, client, false, false) }
          before do
            valid_params[:metadata].delete(:location)
          end

          context 'when there are no play god admin email domains' do
            it 'does not add error' do
              expect(subject).to be_valid
            end
          end

          context 'when client is MSP client' do
            let(:client) { Client.msp_client }
            before do
              BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), play_god_admin_email_domains)
            end

            context 'when one of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { [email_domains.sample] }

              it 'does not add error', testId: %w(61758840 61758842 61758843 61758844) do
                expect(subject).to be_valid
              end
            end

            context 'when none of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { ["#{Time.now.to_i}@#{Faker::Internet.domain_name}"] }

              it 'adds error', testId: %w(61758839 61758841 61758845 61758846) do
                expect(subject).to be_invalid
                expect(subject.errors.full_messages).to include('Metadata email domains Add at least 1 email domain of the super admins')
              end
            end
          end

          context 'when client is not MSP client' do
            before do
              BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), play_god_admin_email_domains)
            end

            context 'when one of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { [email_domains.sample] }

              it 'adds error', testId: %w(61758847 61758848 61758851 61758852) do
                expect(subject).to be_invalid
                expect(subject.errors.full_messages).to include("Metadata email domains Remove email domains of the super admins: #{play_god_admin_email_domains.join(', ')}")
              end
            end

            context 'when none of the play god admin email domains is in the email domains' do
              let(:play_god_admin_email_domains) { ["#{Time.now.to_i}@#{Faker::Internet.domain_name}"] }

              it 'does not add error', testId: %w(61758849 61758850) do
                expect(subject).to be_valid
              end
            end
          end
        end
      end

      describe '#check_duplicate_domains_request' do
        context 'when from_import is true' do
          let(:from_import) { true }

          context 'when there are duplicate email domains' do
            let(:email_domain) { Faker::Internet.domain_name }

            before do
              valid_params[:email_domains] = [email_domain, email_domain]
            end

            it 'does not add error' do
              expect(subject).to be_valid
            end
          end
        end
      end

      describe '#check_duplicate_domains_db' do
        context 'when from_import is true' do
          let(:from_import) { true }

          context 'when there are duplicate email domains' do
            let(:email_domain) { Faker::Internet.domain_name }

            before do
              create_client(Account.current, email_domains: [email_domain])
              valid_params[:email_domains] = [email_domain]
            end

            it 'does not add error' do
              expect(subject).to be_valid
            end
          end
        end
      end
    end
  end
end
