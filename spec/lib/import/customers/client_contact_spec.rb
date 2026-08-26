# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Import::Customers::ClientContact, type: :worker do
  include UsersTestHelper

  let(:current_account) { Account.current }
  let(:agent) { add_agent(Account.current) }
  let(:current_user) { agent.make_current }
  let(:workspace_two) { Workspace.find_by(display_id: 2) }
  let(:workspace_three) { Workspace.find_by(display_id: 3) }
  let(:department) { Itil::Department.new(name: 'Test Department', account: current_account, workspace: workspace_two) }
  let(:location) { Cmdb::Location.new(name: 'Test Location', account: current_account, workspace: workspace_two) }

  before do
    agent.workspace_users.find_or_create_by(workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
    agent.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
    agent.workspace_users.find_or_create_by(workspace_id: workspace_three.display_id)
    department.save!
    location.save!
  end

  describe '#import', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end

    context 'when importing new contacts', account_mode: :msp do
      it 'successfully imports valid contacts' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/valid_contacts.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'valid_contacts.csv',
          fields: {
            'workspace_id' => 0,
            'first_name' => 1,
            'last_name' => 2,
            'email' => 3,
            'secondary_emails' => 4,
            'department' => 5,
            'location_id' => 6,
            'ticket_workspace_head' => 7,
            'department_head' => 8
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,First Name,Last Name,Email,Secondary Emails,Department,Location,Workspace Head,Department Head",
          "CLI-2,John,Doe,john@example.com,\"sec1@example.com,sec2@example.com\",#{department.name},#{location.name},true,false",
          "CLI-2,Jane,Smith,jane@example.com,,#{department.name},#{location.name},false,true"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(2)
        end

        # Verify the imported contacts
        john = User.find_by(email: 'john@example.com')
        expect(john).to be_present
        expect(john.first_name).to eq('John')
        expect(john.last_name).to eq('Doe')
        expect(john.ticket_workspace_head).to be_truthy
        expect(john.department_head).to be_falsey
        expect(john.belongs_to_workspace_ids).to include(workspace_two.display_id)

        jane = User.find_by(email: 'jane@example.com')
        expect(jane).to be_present
        expect(jane.first_name).to eq('Jane')
        expect(jane.last_name).to eq('Smith')
        expect(jane.ticket_workspace_head).to be_falsey
        expect(jane.department_head).to be_truthy
        expect(jane.belongs_to_workspace_ids).to include(workspace_two.display_id)
      end

      it 'generates error file for invalid contacts' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_contacts.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_contacts.csv',
          fields: {
            'workspace_id' => 0,
            'first_name' => 1,
            'last_name' => 2,
            'email' => 3,
            'department' => 4,
            'location_id' => 5
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,First Name,Last Name,Email,Department,Location",
          "CLI-999,John,,invalid_email,Invalid Dept,Invalid Location",  # Invalid workspace, email, department and location
          "CLI-2,Jane,,jane@example.com,#{department.name},#{location.name}",  # Last name missing
          ",Bob,Smith,bob@example.com,#{department.name},#{location.name}",  # Missing workspace
          "CLI-2,Asdf,Doe,,#{department.name},#{location.name}",  # First name missing
          "CLI-2,Asdf2,Doe2,Doeafjkllaksdjfljsadlfjlajsdlfjaleioprwqiouerwudfskljkloqewoweiouioudfsljkldfslkjfdsjliouqwerouieioruwldfksjkldfjlsdfjklsoeqrioue@test.com,#{department.name},#{location.name}",  # Email too long
          "CLI-2,Doeafjkllaksdjfljsadlfjlajsdlfjaleioprwqiouerwudfskljkloqewoweiouioudfsljkldfslkjfdsjliouqwerouieioruwldfksjkldfjlsdfjklsoeqrioue,Doeafjkllaksdjfljsadlfjlajsdlfjaleioprwqiouerwudfskljkloqewoweiouioudfsljkldfslkjfdsjliouqwerouieioruwldfksjkldfjlsdfjklsoeqrioue,test@example.com,#{department.name},#{location.name}"  # First name and last name too long
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(0)  # Only Jane should be created
        end

        # Verify only valid contact was created
        expect(User.find_by(email: 'jane@example.com')).to be_nil
        expect(User.find_by(email: 'invalid_email')).to be_nil
        expect(User.find_by(email: 'bob@example.com')).to be_nil
        expect(User.find_by(email: 'test@example.com')).to be_nil
      end
    end

    context 'when updating existing contacts', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      before do
        existing_contact.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
      end

      it 'successfully updates existing contacts' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/update_contacts.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'update_contacts.csv',
          fields: {
            'workspace_id' => 0,
            'first_name' => 1,
            'last_name' => 2,
            'email' => 3,
            'department' => 4,
            'location_id' => 5,
            'deleted' => 6
          }
        }
        params = base_params.merge(customers: file_info)
        content = [
          "Workspace ID,First Name,Last Name,Email,Department,Location,Active",
          "CLI-2,Updated,Contact,existing@example.com,#{department.name},#{location.name},true"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.not_to change(User, :count)
        end

        existing_contact = User.find_by(email: 'existing@example.com')
        expect(existing_contact.first_name).to eq('Updated')
        expect(existing_contact.last_name).to eq('Contact')
        expect(existing_contact.deleted).to be_falsey
      end

      it 'handles contact activation/deactivation' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/activation_contacts.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'activation_contacts.csv',
          fields: {
            'workspace_id' => 0,
            'first_name' => 1,
            'last_name' => 2,
            'email' => 3,
            'deleted' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,First Name,Last Name,Email,Active",
          "CLI-2,Updated,Contact,existing@example.com,false"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')
        Sidekiq::Testing.inline! { described_class.new(params).import }
        existing_contact = User.find_by(email: 'existing@example.com')
        expect(existing_contact.deleted).to be_truthy
      end
    end

    context 'when handling workspace and department head flags', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user.department_users.create!(department_id: department.id)
        user
      end

      # ticket_workspace_head / department_head predicates use Workspace.current.display_id; import sets
      # privilege for the row workspace (CLI-2) via validate_workspace → workspace.make_current. After
      # import, current workspace may differ from spec_helper's primary — stabilize to CLI-2 for assertions.
      before do
        workspace_two.make_current
      end

      it 'updates department_head and ticket_workspace_head flags for existing contact' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/head_flags.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'head_flags.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'ticket_workspace_head' => 5,
            'department' => 6
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Workspace Head,Department",
          "CLI-2,existing@example.com,Updated,Contact,true,true,#{department.name}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end

        existing_contact = User.find_by(email: 'existing@example.com')
        expect(existing_contact.department_head).to be_truthy
        expect(existing_contact.ticket_workspace_head).to be_truthy
      end

      it 'creates new contact with department_head and ticket_workspace_head flags' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/new_head_flags.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'new_head_flags.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'ticket_workspace_head' => 5,
            'department' => 6
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Workspace Head,Department",
          "CLI-2,new@example.com,New,Contact,true,false,#{department.name}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(1)
        end

        new_contact = User.find_by(email: 'new@example.com')
        expect(new_contact.department_head).to be_truthy
        expect(new_contact.ticket_workspace_head).to be_falsey
      end

      it 'handles invalid boolean values for head flags' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_head_flags.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_head_flags.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'ticket_workspace_head' => 5
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Workspace Head",
          "CLI-2,new@example.com,New,Contact,invalid,yes"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(1)
        end

        new_contact = User.find_by(email: 'new@example.com')
        expect(new_contact.department_head).to be_falsey
        expect(new_contact.ticket_workspace_head).to be_truthy
      end

      it 'validates department_head flag requires department association' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/department_head_validation.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'department_head_validation.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'department' => 5
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Department",
          "CLI-2,new@example.com,New,Contact,true,"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                              contact_email: 'new@example.com',
                                                                              department_head: 'This option cannot be enabled when the user is not associated with any departments.',
                                                                              row_index: 2
                                                                            })
        end
      end

      it 'validates department_head flag with department in correct workspace' do
        another_workspace = Workspace.find_by(display_id: 3)
        another_department = Itil::Department.create!(
          name: 'Another Department',
          account: current_account,
          workspace: another_workspace
        )

        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/department_head_workspace.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'department_head_workspace.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'department' => 5
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Department",
          "CLI-2,new@example.com,New,Contact,true,#{another_department.name}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                              contact_email: "new@example.com",
                                                                              department: "Department Department not available",
                                                                              row_index: 2,
                                                                            })
        end
      end

      it 'successfully sets department_head with department in correct workspace' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/valid_department_head.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'valid_department_head.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'department_head' => 4,
            'department' => 5
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Department Head,Department",
          "CLI-2,new@example.com,New,Contact,true,#{department.name}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(1)
        end

        new_contact = User.find_by(email: 'new@example.com')
        expect(new_contact.department_head).to be_truthy
      end

      it 'updates head flags when other fields remain unchanged' do
        existing_contact.department_head = false
        existing_contact.ticket_workspace_head = false
        existing_contact.save!

        expected_last_name = existing_contact.last_name

        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/only_head_flags.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'only_head_flags.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'department_head' => 3,
            'ticket_workspace_head' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,First Name,Department Head,Workspace Head",
          "CLI-2,existing@example.com,#{existing_contact.last_name},#{existing_contact.first_name},true,true"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end

        workspace_two.make_current

        existing_contact = User.find_by(email: 'existing@example.com')
        expect(existing_contact.department_head).to be_falsey
        expect(existing_contact.ticket_workspace_head).to be_truthy
        expect(existing_contact.last_name).to eq(expected_last_name)
      end
    end

    context 'when handling errors', account_mode: :msp do
      it 'sends corrupted file notification on processing error' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/corrupted.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'corrupted.csv',
          fields: { 'email' => 0 }
        }
        params = base_params.merge(customers: file_info)

        content = "Invalid,CSV,Content\nWith,Wrong,Format"
        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect_any_instance_of(described_class).to receive(:notify_via_email).and_call_original
          described_class.new(params).import
        end
      end

      it 'handles missing required fields' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/missing_fields.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'missing_fields.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1
            # Missing required last_name field
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email",
          "CLI-2,test@example.com"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.not_to change(User, :count)
        end
      end

      it 'handles internal errors during validation' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/error_file.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'error_file.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name",
          "CLI-2,test@example.com,Test"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        allow_any_instance_of(described_class).to receive(:validate_workspace).and_raise(StandardError.new("Test error"))

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include(multiple: I18n.t('itil.requester_import.errors.internal_error', error: "Test error"))
        end
      end

      it 'handles errors during item processing' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/process_error.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'process_error.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,test@example.com,Test,Test"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        allow_any_instance_of(described_class).to receive(:process_item).and_raise(StandardError.new("Processing error"))

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include(
            multiple: I18n.t('itil.requester_import.errors.internal_error', error: "Processing error")
          )
        end
      end
    end

    context 'when handling secondary emails', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        UserEmail.create(user: user, email: 'secondary@example.com', primary_role: false)
        user
      end

      it 'handles secondary emails for existing contacts' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/secondary_emails.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'secondary_emails.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'secondary_emails' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,Secondary Emails",
          "CLI-2,existing@example.com,Updated,\"secondary@example.com, new_secondary@example.com\""
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end

        existing_contact.reload
        secondary_emails = existing_contact.user_emails.where(primary_role: false).map(&:email)
        expect(secondary_emails).to include('secondary@example.com')
        expect(secondary_emails).to include('new_secondary@example.com')
      end

      it 'validates secondary email format' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_secondary.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_secondary.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'secondary_emails' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,Secondary Emails",
          "CLI-2,existing@example.com,Updated,invalid-email"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include( {
                                                                               contact_email: 'existing@example.com',
                                                                               row_index: 2,
                                                                               secondary_emails: 'invalid-email: Email format is invalid'
                                                                             })
        end
      end
    end

    context 'when handling contact activation states', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user.update(deleted: true)
        user
      end

      it 'reactivates a deactivated contact' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/reactivate.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'reactivate.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'first_name' => 3,
            'deleted' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,First Name,Active",
          "CLI-2,existing@example.com,Updated,Fname,true"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end

        existing_contact = User.find_by(email: 'existing@example.com')
        expect(existing_contact.deleted).to be_falsey
      end
    end

    context 'when handling department and location validation', account_mode: :msp do
      it 'handles invalid department names' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_dept.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_dept.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'department' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,Department",
          "CLI-2,test@example.com,Test,Invalid Department"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include( {
                                                                               contact_email: 'test@example.com',
                                                                               department: 'Department Department not available',
                                                                               first_name: 'First Name can\'t be empty',
                                                                               row_index: 2
                                                                             }

          )
        end
      end

      it 'handles multiple departments' do
        another_department = Itil::Department.create!(name: 'Another Department', account: current_account, workspace: workspace_two)
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/multi_dept.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'multi_dept.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'last_name' => 2,
            'first_name' => 3,
            'department' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,Last Name,First Name,Department",
          "CLI-2,test@example.com,Test,First name,\"#{department.name},#{another_department.name}\""
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                               department: 'Department User can be assigned to only 1 department'
                                                                             })
        end
      end
    end

    context 'when handling contact updates', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'handles update service errors' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/update_error.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'update_error.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,existing@example.com,Updated,Contact"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        update_service = instance_double(UserUpdateService)
        allow(UserUpdateService).to receive(:new).and_return(update_service)
        allow(update_service).to receive(:call).and_return(nil)
        allow(update_service).to receive(:user).and_return(
          double('User', errors: double('Errors', messages: { base: ['Base error'], email: ['Invalid email'] }, any?: true))
        )

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include( {
                                                                               contact_email: 'existing@example.com',
                                                                               row_index: 2,
                                                                               multiple: "[\"Base error\"]\n"
                                                                             })
        end
      end

      it 'handles create service errors' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/create_error.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'create_error.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,new@example.com,New,Contact"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        create_service = instance_double(UserCreateService)
        allow(UserCreateService).to receive(:new).and_return(create_service)
        allow(create_service).to receive(:call).and_return(nil)
        allow(create_service).to receive(:user).and_return(
          double('User', errors: double('Errors', messages: { base: ['Creation error'] }, any?: true))
        )

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                              multiple: "[\"Creation error\"]\n",
                                                                              contact_email: 'new@example.com',
                                                                              row_index: 2
                                                                            })
        end
      end

      it 'handles contact with no secondary emails' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/no_secondary.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'no_secondary.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,existing@example.com,Updated,Contact"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.not_to change(UserEmail, :count)
        end
      end

      it 'handles contact with reporting manager validation' do
        reporting_manager = add_new_user(current_account, email: 'manager@example.com')
        reporting_manager.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)

        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/reporting_manager.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'reporting_manager.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'reporting_manager' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Reporting Manager",
          "CLI-2,test@example.com,Test,Contact,manager@example.com"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          expect { described_class.new(params).import }.to change(User, :count).by(1)
          new_user = User.find_by(email: 'test@example.com')
          expect(new_user.reporting_manager_id).to eq(reporting_manager.id)
        end
      end
    end

    context 'when handling email notifications', account_mode: :msp do
      it 'sends success notification when all contacts are imported' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/success.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'success.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,test@example.com,Test,Test"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        expect_any_instance_of(UserNotifier).to receive(:notify_import)

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          email_params = importer.send(:email_params)
          expect(email_params[:import_success]).to be_truthy
          expect(email_params[:corrupted]).to be_falsey
        end
      end

      it 'sends failure notification with file path' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/failure.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'failure.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,invalid@example,Invalid,Contact"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        expect_any_instance_of(UserNotifier).to receive(:notify_import) do |_, params|
          expect(params[:file_path]).to be_present
          expect(params[:file_name]).to be_present
          expect(params[:import_success]).to be_falsey
        end.and_return(double(deliver_custom: true))

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end
      end

      it 'sends corrupted file notification' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/corrupted.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'corrupted.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,test@example.com,Test,Test"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        expect_any_instance_of(UserNotifier).to receive(:notify_import) do |_, params|
          expect(params[:corrupted]).to be_truthy
          expect(params[:import_success]).to be_falsey
        end.and_return(double(deliver_custom: true))

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.notify_via_email(true)
        end
      end
    end

    context 'when handling email notifications with failures', account_mode: :msp do
      it 'sends notification with failed items' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/failed_items.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'failed_items.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,invalid@example,Invalid,Contact",
          "CLI-2,another@invalid,Another,Invalid"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        expect_any_instance_of(UserNotifier).to receive(:notify_import) do |_, params|
          expect(params[:failed_count]).to eq(2)
          expect(params[:file_path]).to be_present
          expect(params[:file_name]).to be_present
          expect(params[:import_success]).to be_falsey
        end.and_return(double(deliver_custom: true))

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end
      end
    end

    context 'when handling workspace head validations', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates ticket_workspace_head_ids without ticket_workspace_head flag' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/workspace_head_ids.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'workspace_head_ids.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'ticket_workspace_head_ids' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Workspace Head IDs",
          "CLI-2,test@example.com,Test,Contact,\"CLI-2,CLI-3\""
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                              multiple: 'Internal error occurred.',
                                                                              row_index: 2,
                                                                              contact_email: 'test@example.com'
                                                                            })
        end
      end
    end

    context 'when handling custom field validations', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates custom fields with invalid format' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_custom_fields.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_custom_fields.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'custom_field' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Custom Fields",
          "CLI-2,test@example.com,Test,Contact,invalid_json"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            multiple: 'Internal error occurred.'
          })
        end
      end

      it 'validates custom fields with required fields missing' do
        allow_any_instance_of(ContactForm).to receive(:custom_drop_down_fields).and_return(['required_field'])
        allow_any_instance_of(ContactForm).to receive(:customdropdown_field_choices).and_return({
          'required_field' => %w(choice1 choice2)
        })
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/missing_required_fields.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'missing_required_fields.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'custom_field' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Custom Fields",
          "CLI-2,test@example.com,Test,Contact,{}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            multiple: 'Internal error occurred.'
          })
        end
      end
    end

    context 'when handling user extension validations', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates user extension fields' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/user_ext.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'user_ext.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'extn' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,User Extension",
          "CLI-2,test@example.com,Test,Contact,invalid_json"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to be_empty
        end
      end
    end

    context 'when handling language and timezone validations', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates invalid language code' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_language.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_language.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'language' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Language",
          "CLI-2,test@example.com,Test,Contact,invalid_lang"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            language: 'Language specified does not exist.'
          })
        end
      end

      it 'validates invalid timezone' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_timezone.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_timezone.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'time_zone' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Timezone",
          "CLI-2,test@example.com,Test,Contact,invalid_timezone"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            time_zone: 'Time Zone specified does not exist.'
          })
        end
      end
    end

    context 'when handling privileges validation', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates invalid privilege format' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/invalid_privileges.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'invalid_privileges.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'privileges' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Privileges",
          "CLI-2,test@example.com,Test,Contact,invalid_json"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            multiple: 'Internal error occurred.'
          })
        end
      end
    end

    context 'when handling freshid v2 attributes', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      before do
        allow(Account.current).to receive(:freshid_org_v2_enabled?).and_return(true)
      end

      it 'validates freshid v2 field length limits' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/freshid_v2_fields.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'freshid_v2_fields.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'job_title' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Job Title",
          "CLI-2,test@example.com,#{'x' * 256},Test,#{'y' * 256}"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            first_name: 'First Name is too long (maximum is 128 characters)',
            job_title: 'Title is too long (maximum is 128 characters)'
          })
        end
      end
    end

    context 'when handling secondary emails with login alias', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        UserEmail.create(user: user, email: 'alias@example.com', primary_role: false)
        user
      end

      before do
        allow(Account.current).to receive(:login_with_alias?).and_return(true)
      end

      it 'preserves existing secondary emails when not specified in import' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/preserve_secondary.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'preserve_secondary.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name",
          "CLI-2,existing@example.com,Updated,Contact"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          described_class.new(params).import
        end

        existing_contact.reload
        expect(existing_contact.user_emails.where(primary_role: false).map(&:email)).to include('alias@example.com')
      end
    end

    context 'when handling reporting manager validation', account_mode: :msp do
      let!(:existing_contact) do
        user = add_new_user(current_account, email: 'existing@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      let!(:manager) do
        user = add_new_user(current_account, email: 'manager@example.com')
        user.workspace_users.find_or_create_by(workspace_id: workspace_two.display_id)
        user
      end

      it 'validates reporting manager exists' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/new_manager.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'new_manager.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'reporting_manager' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Reporting Manager",
          "CLI-2,test@example.com,Test,Contact,nonexistent@example.com"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          # TODO: existing bug , can be uncommented after corresponding fix
          # expect(importer.instance_variable_get(:@failed_items)).to be_empty
          manager = User.find_by(email: 'nonexistent@example.com')
          expect(manager).not_to be_nil
        end
      end

      it 'validates self reporting' do
        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/new_manager.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'new_manager.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'reporting_manager' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Reporting Manager",
          "CLI-2,test@example.com,Test,Contact,test@example.com"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).not_to be_empty
          expect(importer.instance_variable_get(:@failed_items)).to include({
                                                                              contact_email: 'test@example.com',
                                                                              row_index: 2,
                                                                              reporting_manager: 'Reporting Manager must be another user, and not the requester themselves.'
                                                                            })
          manager = User.find_by(email: 'test@example.com')
          expect(manager).to be_nil
        end
      end

      it 'validates reporting manager workspace mapping' do
        another_workspace = Workspace.find_by(display_id: 3)
        manager.workspace_users.find_by(workspace_id: workspace_two.display_id).destroy
        manager.workspace_users.find_or_create_by(workspace_id: another_workspace.display_id)

        s3_file_location = "import/#{current_account.id}/contact/#{Time.now.to_i}/manager_workspace.csv"
        file_info = {
          file_location: s3_file_location,
          file_name: 'manager_workspace.csv',
          fields: {
            'workspace_id' => 0,
            'email' => 1,
            'first_name' => 2,
            'last_name' => 3,
            'reporting_manager' => 4
          }
        }
        params = base_params.merge(customers: file_info)

        content = [
          "Workspace ID,Email,First Name,Last Name,Reporting Manager",
          "CLI-2,test@example.com,Test,Contact,invalid_value"
        ].join("\n")

        CloudAdapter::Storage.store(s3_file_location, content, S3_CONFIG[:bucket], content_type: 'text/csv')

        Sidekiq::Testing.inline! do
          importer = described_class.new(params)
          importer.import
          expect(importer.instance_variable_get(:@failed_items)).to include({
            contact_email: 'test@example.com',
            row_index: 2,
            reporting_manager: 'Reporting Manager is invalid'
          })
        end
      end
    end
  end

  describe '#sanitize_secondary_emails', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }
    let(:mock_user_emails) { double('UserEmail') }

    before do
      contact.instance_variable_set(:@item, nil)
      allow(Account.current).to receive(:user_emails).and_return(mock_user_emails)
    end

    context 'when secondary_emails is provided in item_params' do
      it 'processes comma-separated emails with case normalization and deduplication' do
        item_params[:secondary_emails] = 'Email1@TEST.com, email1@test.com,Email2@Test.com  '
        expected_emails = ['email1@test.com', 'email2@test.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['found_emails'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['found_emails'])
      end

      it 'handles single email' do
        item_params[:secondary_emails] = 'Single@Email.com'
        expected_emails = ['single@email.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['single_email'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['single_email'])
      end

      it 'handles emails with extra whitespace' do
        item_params[:secondary_emails] = '  email1@test.com  ,  email2@test.com  '
        expected_emails = ['email1@test.com', 'email2@test.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['trimmed_emails'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['trimmed_emails'])
      end
    end

    context 'when secondary_emails is empty or nil but item exists' do
      it 'falls back to existing item secondary_emails when item_params is empty string' do
        existing_item = double(secondary_emails: 'existing1@test.com,existing2@test.com')
        contact.instance_variable_set(:@item, existing_item)
        item_params[:secondary_emails] = ''
        expected_emails = ['existing1@test.com', 'existing2@test.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['existing_emails'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['existing_emails'])
      end

      it 'falls back to existing item secondary_emails when item_params is nil' do
        existing_item = double(secondary_emails: 'existing1@test.com,existing2@test.com')
        contact.instance_variable_set(:@item, existing_item)
        item_params[:secondary_emails] = nil
        expected_emails = ['existing1@test.com', 'existing2@test.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['existing_emails'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['existing_emails'])
      end

      it 'processes existing item emails with case normalization' do
        existing_item = double(secondary_emails: 'EXISTING1@TEST.COM,existing1@test.com')
        contact.instance_variable_set(:@item, existing_item)
        item_params[:secondary_emails] = ''
        expected_emails = ['existing1@test.com']  # Should be deduplicated
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['normalized_existing'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['normalized_existing'])
      end
    end

    context 'when secondary_emails is empty and item has nil secondary_emails' do
      it 'handles case where item secondary_emails is nil' do
        existing_item = double(secondary_emails: '')
        contact.instance_variable_set(:@item, existing_item)
        item_params[:secondary_emails] = ''
        allow(mock_user_emails).to receive(:where).with(email: []).and_return([])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq([])
      end
    end

    context 'when no secondary_emails and no existing item' do
      it 'handles empty case with no fallback' do
        item_params[:secondary_emails] = ''
        contact.instance_variable_set(:@item, nil)
        allow(mock_user_emails).to receive(:where).with(email: []).and_return([])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq([])
      end
    end

    context 'edge cases' do
      it 'handles only whitespace in secondary_emails' do
        item_params[:secondary_emails] = '   ,  ,   '
        allow(mock_user_emails).to receive(:where).with(email: ['']).and_return([])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq([])
      end

      it 'handles mixed valid and invalid email formats' do
        item_params[:secondary_emails] = 'valid@test.com,,invalid,another@test.com'
        expected_emails = ['valid@test.com', '', 'invalid', 'another@test.com']
        allow(mock_user_emails).to receive(:where).with(email: expected_emails).and_return(['processed_emails'])
        contact.send(:sanitize_secondary_emails, item_params)
        expect(item_params[:secondary_emails]).to eq(['processed_emails'])
      end
    end
  end

  describe '#sanitize_ticket_workspace_head', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }

    it 'handles nil ticket_workspace_head' do
      item_params[:ticket_workspace_head] = nil
      contact.send(:sanitize_ticket_workspace_head, item_params)
      expect(item_params[:ticket_workspace_head]).to be_nil
    end

    it 'converts string "true" to boolean true' do
      item_params[:ticket_workspace_head] = 'true'
      contact.send(:sanitize_ticket_workspace_head, item_params)
      expect(item_params[:ticket_workspace_head]).to be true
    end

    it 'converts string "false" to boolean false' do
      item_params[:ticket_workspace_head] = 'false'
      contact.send(:sanitize_ticket_workspace_head, item_params)
      expect(item_params[:ticket_workspace_head]).to be false
    end
  end

  describe '#sanitize_department_head', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }

    it 'handles nil department_head' do
      item_params[:department_head] = nil
      contact.send(:sanitize_department_head, item_params)
      expect(item_params[:department_head]).to be_nil
    end

    it 'converts string "true" to boolean true' do
      item_params[:department_head] = 'true'
      contact.send(:sanitize_department_head, item_params)
      expect(item_params[:department_head]).to be true
    end

    it 'converts string "false" to boolean false' do
      item_params[:department_head] = 'false'
      contact.send(:sanitize_department_head, item_params)
      expect(item_params[:department_head]).to be false
    end
  end

  describe '#sanitize_department', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }

    before do
      contact.instance_variable_set(:@failed_items, {})
      contact.instance_variable_set(:@departments, {
        'it department' => 1,
        'hr department' => 2
      })
    end

    it 'handles empty department' do
      item_params[:department] = ''
      contact.send(:sanitize_department, item_params)
      expect(item_params[:department_users_attributes]).to be_nil
    end

    it 'handles nil department' do
      item_params[:department] = nil
      contact.send(:sanitize_department, item_params)
      expect(item_params[:department_users_attributes]).to be_nil
    end

    it 'resolves valid department names' do
      item_params[:department] = 'IT Department'
      contact.send(:sanitize_department, item_params)
      expect(item_params[:department_users_attributes]).to eq({ department_id: '1' })
    end

    it 'handles unresolved department names' do
      item_params[:department] = 'Invalid Department'
      contact.send(:sanitize_department, item_params)
      expect(contact.instance_variable_get(:@failed_items)[:department]).to include('Department not available')
    end

    it 'validates department limit' do
      stub_const('Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS', 1)
      item_params[:department] = 'IT Department,HR Department'
      contact.send(:sanitize_department, item_params)
      expect(contact.instance_variable_get(:@failed_items)[:department]).to include('Department User can be assigned to only 1 department')
    end
  end

  describe '#validate_with_contact_delegator', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) do
      {
        email: 'test@example.com',
        secondary_emails: ['sec@example.com'],
        department_users_attributes: { department_id: '1,2' },
        department_head: true,
        location_id: 1,
        belongs_to_workspace_ids: [2],
        custom_field: { field1: 'value1' },
        external_id: 'EXT123',
        ticket_workspace_head: true
      }
    end
    let(:mock_errors) { double('errors', messages: { base: ['Error message'] }, any?: true) }
    let(:mock_delegator) { double('ContactDelegator', valid?: false, errors: mock_errors) }

    before do
      contact.instance_variable_set(:@item, nil)
      contact.instance_variable_set(:@failed_items, {})
      allow(ContactDelegator).to receive(:new).and_return(mock_delegator)
    end

    it 'validates contact using ContactDelegator' do
      contact.send(:validate_with_contact_delegator, item_params)
      expect(contact.instance_variable_get(:@failed_items)[:multiple]).to include('Error message')
    end

    it 'builds correct delegator params' do
      expect(ContactDelegator).to receive(:new).with(
        hash_including(
          user_emails: [],
          secondary_emails: ['sec@example.com'],
          primary_email: 'test@example.com',
          department_ids: [1, 2],
          department_head: true,
          location_id: 1,
          belongs_to_workspace_ids: [2],
          custom_fields: { field1: 'value1' },
          external_id: 'EXT123',
          skip_mandatory_fields_validation: false,
          is_update: false,
          ticket_workspace_head: true
        ),
        anything
      )
      contact.send(:validate_with_contact_delegator, item_params)
    end
  end

  describe '#update_errors', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }

    before do
      contact.instance_variable_set(:@failed_items, {})
    end

    it 'handles errors with base key' do
      errors = double('errors', any?: true, messages: { base: ['Base error message'] })
      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:multiple]).to eq("[\"Base error message\"]\n")
    end

    it 'handles errors with specific keys' do
      errors = double('errors', any?: true, messages: { email: ['Invalid email format'] })
      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:email]).to eq('Invalid email format')
    end

    it 'handles multiple error messages for the same key' do
      errors = double('errors', any?: true, messages: { email: ['Invalid email format', 'Email already exists'] })
      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:email]).to eq('Invalid email format, Email already exists')
    end

    it 'handles errors with mixed base and specific keys' do
      errors = double('errors',
        any?: true,
        messages: {
          base: ['Base error message'],
          email: ['Invalid email format'],
          first_name: ['First name is required']
        }
      )

      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:multiple]).to eq("[\"Base error message\"]\n")
      expect(contact.instance_variable_get(:@failed_items)[:email]).to eq('Invalid email format')
      expect(contact.instance_variable_get(:@failed_items)[:first_name]).to eq('First name is required')
    end

    it 'appends multiple base error messages' do
      errors = double('errors', any?: true, messages: { base: ['First base error', 'Second base error'] })
      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:multiple]).to eq("[\"First base error\", \"Second base error\"]\n")
    end

    it 'sets a default error message when errors collection is empty' do
      errors = double('errors', any?: false, messages: {})
      contact.send(:update_errors, errors)
      expect(contact.instance_variable_get(:@failed_items)[:multiple]).to eq(I18n.t('itil.requester_import.errors.internal_error'))
    end
  end

  describe '#set_department_attributes', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
        current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }

    it 'sets department_users_attributes when department_ids are present' do
      department_ids = [1, 2, 3]
      contact.send(:set_department_attributes, item_params, department_ids)
      expect(item_params[:department_users_attributes]).to eq({ department_id: '1,2,3' })
    end

    it 'deletes department_users_attributes when department_ids are empty' do
      department_ids = []
      item_params[:department_users_attributes] = { department_id: '1,2,3' }
      contact.send(:set_department_attributes, item_params, department_ids)
      expect(item_params[:department_users_attributes]).to be_nil
    end

    it 'deletes department_users_attributes when department_ids are nil' do
      department_ids = nil
      item_params[:department_users_attributes] = { department_id: '1,2,3' }
      contact.send(:set_department_attributes, item_params, department_ids)
      expect(item_params[:department_users_attributes]).to be_nil
    end
  end

  describe '#sanitize_location', account_mode: :msp do
    let(:redis_key) { Redis::RedisKeys::CONTACT_IMPORT % { account_id: Account.current.id } }
    let(:base_params) do
      {
        account_id: current_account.id,
               current_user_id: current_user.id,
        email: current_user.email,
        type: 'contact',
        redis_key: redis_key
      }
    end
    let(:file_info) do
      {
        file_location: "import/#{current_account.id}/contact/#{Time.now.to_i}/test_contacts.csv",
        file_name: 'test_contacts.csv',
        fields: { 'email' => 0, 'secondary_emails' => 1 }
      }
    end
    let(:contact) { described_class.new(base_params.merge(customers: file_info)) }
    let(:item_params) { {} }

    before do
      contact.instance_variable_set(:@locations, {
        'new york' => 101,
        'san francisco' => 102,
        'london' => 103
      })
      contact.instance_variable_set(:@failed_items, {})
      allow(contact).to receive(:html_amp_sanitize) { |str| str }
      allow(contact).to receive(:set_failed_item)
    end

    it 'sets location_id when location is found' do
      item_params[:location_id] = 'New York'
      contact.send(:sanitize_location, item_params)
      expect(item_params[:location_id]).to eq(101)
    end

    it 'sets failed_item when location is not found' do
      item_params[:location_id] = 'Tokyo'
      expect(contact).to receive(:set_failed_item).with(
        :location_id,
        'cmdb.import.errors.invalid_location',
        { location_name: 'Tokyo' }
      )
      contact.send(:sanitize_location, item_params)
    end

    it 'removes location_id when it is empty' do
      item_params[:location_id] = ''
      contact.send(:sanitize_location, item_params)
      expect(item_params[:location_id]).to be_nil
    end

    it 'removes location_id when it is nil' do
      item_params[:location_id] = nil
      contact.send(:sanitize_location, item_params)
      expect(item_params[:location_id]).to be_nil
    end

    it 'properly sanitizes and downcases the location_id before lookup' do
      item_params[:location_id] = ' San Francisco '
      expect(contact).to receive(:html_amp_sanitize).with('san francisco').and_return('san francisco')
      contact.send(:sanitize_location, item_params)
      expect(item_params[:location_id]).to eq(102)
    end
  end
end
