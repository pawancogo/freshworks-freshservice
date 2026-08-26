# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/lib/data_version/model_spec.rb')

describe Helpdesk::Attachment, type: :model do
  before(:each) do
    @account.reload
    @account.make_current
  end

  let(:attachment) { Account.current.attachments.build(description: Faker::Lorem.characters(number: 10), account_id: Account.current.id) }
  let(:notable) { instance_double('Helpdesk::Ticket') }
  let(:user) { instance_double('User') }

  before do
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
    allow(attachment).to receive(:doc_generator_attachment?).and_return(true)
    allow(User).to receive(:current).and_return(user)
    allow(attachment).to receive(:doc_requested_for_current_user?).and_return(false)
    allow(attachment).to receive(:requested_document_restricted?).and_return(false)
    allow(user).to receive(:privilege?).and_return(true)
    allow(attachment).to receive_message_chain(:attachable, :notable).and_return(notable)
    allow(notable).to receive(:try).with(:workspace_id).and_return(1)
  end

  describe '#accessible?' do
    context 'when hr_data_management_config is disabled' do
      it 'returns true' do
        allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(true)
        expect(attachment.accessible?).to be true
      end
    end

    context 'when doc_generator_attachment is false' do
      it 'returns true' do
        allow(attachment).to receive(:doc_generator_attachment?).and_return(false)
        expect(attachment.accessible?).to be true
      end
    end

    context 'when User.current is nil' do
      it 'returns true' do
        allow(User).to receive(:current).and_return(nil)
        expect(attachment.accessible?).to be true
      end
    end

    context 'when doc_requested_for_current_user is true' do
      it 'returns true' do
        allow(attachment).to receive(:doc_requested_for_current_user?).and_return(true)
        expect(attachment.accessible?).to be true
      end
    end

    context 'when user does not have the required privilege' do
      it 'returns false' do
        allow(user).to receive(:privilege?).and_return(false)
        expect(attachment.accessible?).to be false
      end
    end

    context 'when all conditions are met' do
      it 'returns true' do
        expect(attachment.accessible?).to be true
      end
    end

    context 'when attachable type conditions are met' do
      it 'returns true' do
        attachable = double('Attachable')
        allow(attachment).to receive(:attachable_type).and_return('Itil::ChangeReason')
        allow(attachment).to receive(:attachable).and_return(attachable)
        allow(attachable).to receive(:respond_to?).with(:parent).and_return(true)
        expect(attachment.send(:attachable_with_parent?)).to be true
      end

      it 'returns false for other attachable types' do
        attachable = double('Attachable')
        allow(attachment).to receive(:attachable_type).and_return('Itil::BuildPlan')
        allow(attachable).to receive(:respond_to?).with(:parent).and_return(false)
        expect(attachment.send(:attachable_with_parent?)).to be false
      end
    end
  end

  describe 'esm_doc_list_view_m1 feature flag behavior' do
    let(:current_user) { instance_double('User', id: 123) }
    let(:notable) { instance_double('Helpdesk::Ticket') }
    before do
      allow(User).to receive(:current).and_return(current_user)
      # Stub privilege? to accept any arguments for all tests in this describe block
      allow(current_user).to receive(:privilege?).with(any_args).and_return(true)
    end

    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'handles RequestedDocument attachments correctly' do
        document_template = double('DocumentTemplate', restricted: false)
        requested_document = double('RequestedDocument',
          status_completed?: true,
          active: true,
          restricted: false,
          user_id: 123,
          document_template: document_template
        )
        requested_item = double('RequestedItem', service_request: double('ServiceRequest'))
        allow(requested_document).to receive(:requested_item).and_return(requested_item)

        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment.doc_generator_attachment?).to be true
        expect(attachment.inactive_generated_doc?).to be false
        expect(attachment.requested_document_restricted?).to be false
        expect(attachment.doc_requested_for_current_user?).to be true
        expect(attachment.attachable_ticket).to eq(requested_item.service_request)
      end

      it 'skips attachment mapping for doc generator attachments' do
        requested_document = double('RequestedDocument', status_completed?: true)
        attachment = Account.current.attachments.build(
          attachable_type: 'Catalog::RequestedDocument',
          attachable_id: 1
        )
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment).not_to receive(:create_attachment_mapping)
        attachment.run_callbacks(:commit)
      end

      it 'handles doc_generator_attachment? for Note attachments when flag is enabled' do
        requested_document = double('RequestedDocument')
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_generator_attachment?).to be true
      end

      it 'handles inactive_generated_doc? for RequestedDocument attachments when flag is enabled' do
        requested_document = double('RequestedDocument', active: false)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)

        expect(attachment.inactive_generated_doc?).to be true
      end

      it 'handles requested_document_restricted? for Note attachments when flag is enabled' do
        document_template = double('DocumentTemplate', restricted: true)
        requested_document = double('RequestedDocument', document_template: document_template, restricted: true)
        note = double('Note', requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.requested_document_restricted?).to be true
      end

      it 'handles doc_requested_for_current_user? for Note attachments when flag is enabled' do
        requested_document = double('RequestedDocument', user_id: current_user.id)
        note = double('Note', requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_requested_for_current_user?).to be true
      end
    end

    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'handles Note attachments correctly' do
      document_template = double('DocumentTemplate', restricted: false)
      requested_document = double('RequestedDocument',
        restricted: false,
        user_id: 123,
        document_template: document_template
      )
      note = double('Note', document?: true, requested_document: requested_document)
      attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
      allow(attachment).to receive(:attachable).and_return(note)

      expect(attachment.doc_generator_attachment?).to be true
      expect(attachment.requested_document_restricted?).to be false
      expect(attachment.doc_requested_for_current_user?).to be true
    end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'handles Note attachments correctly' do
        document_template = double('DocumentTemplate', restricted: false)
        requested_document = double('RequestedDocument',
          restricted: false,
          user_id: 123,
          document_template: document_template
        )
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_generator_attachment?).to be true
        expect(attachment.requested_document_restricted?).to be false
        expect(attachment.doc_requested_for_current_user?).to be true
      end

      it 'handles doc_generator_attachment? for Note attachments' do
        note = double('Note', document?: true)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_generator_attachment?).to be true
      end

      it 'handles inactive_generated_doc? for Note attachments' do
        requested_document = double('RequestedDocument', active: false)
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.inactive_generated_doc?).to be true
      end

      it 'handles doc_requested_for_current_user? for Note attachments' do
        requested_document = double('RequestedDocument', user_id: current_user.id)
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_requested_for_current_user?).to be true
      end

      it 'handles accessible? with flag disabled path' do
        requested_document = double('RequestedDocument', user_id: current_user.id + 1)
        note = double('Note', document?: true, requested_document: requested_document, notable: notable)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)
        allow(attachment).to receive(:doc_requested_for_current_user?).and_return(false)
        allow(attachment).to receive(:requested_document_restricted?).and_return(false)
        allow(notable).to receive(:try).with(:workspace_id).and_return(1)

        expect(attachment.accessible?).to be true
      end
    end
  end

  describe '#doc_generator_attachment?' do
    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'returns true for Catalog::RequestedDocument attachments' do
        requested_document = double('RequestedDocument', status_completed?: true)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment.doc_generator_attachment?).to be true
      end

      it 'returns false for Catalog::RequestedDocument attachments when not completed' do
        requested_document = double('RequestedDocument', status_completed?: false)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment.doc_generator_attachment?).to be false
      end

      it 'returns true for Note attachments with document' do
        requested_document = double('RequestedDocument')
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_generator_attachment?).to be true
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'returns true for Note attachments with document' do
        note = double('Note', document?: true)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_generator_attachment?).to be true
      end
    end
  end

  describe '#inactive_generated_doc?' do
    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'returns true when attachable is not active' do
        requested_document = double('RequestedDocument', active: false)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)

        expect(attachment.inactive_generated_doc?).to be true
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false) }

      it 'returns true when requested_document is not active' do
        requested_document = double('RequestedDocument', active: false)
        note = double('Note', document?: true, requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)

        expect(attachment.inactive_generated_doc?).to be true
      end
    end
  end

  describe '#requested_document_restricted?' do
    context 'when attachable is Catalog::RequestedDocument' do
      it 'checks document_template.restricted' do
        document_template = double('DocumentTemplate', restricted: true)
        requested_document = double('RequestedDocument', document_template: document_template, restricted: true)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment.requested_document_restricted?).to be true
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when attachable is Helpdesk::Note' do
      it 'checks requested_document.document_template.restricted' do
        document_template = double('DocumentTemplate', restricted: true)
        requested_document = double('RequestedDocument', document_template: document_template, restricted: true)
        note = double('Note', requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.requested_document_restricted?).to be true
      end
    end
  end

  describe '#doc_requested_for_current_user?' do
    let(:test_user) { instance_double('User', id: 123) }

    before do
      allow(User).to receive(:current).and_return(test_user)
    end

    context 'when attachable is Catalog::RequestedDocument' do
      it 'checks attachable.user_id' do
        requested_document = double('RequestedDocument', user_id: test_user.id)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)

        expect(attachment.doc_requested_for_current_user?).to be true
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when attachable is Helpdesk::Note' do
      it 'checks requested_document.user_id' do
        requested_document = double('RequestedDocument', user_id: test_user.id)
        note = double('Note', requested_document: requested_document)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)

        expect(attachment.doc_requested_for_current_user?).to be true
      end
    end
  end

  describe '#accessible?' do
    let(:test_user) { instance_double('User', id: 123) }

    before do
      allow(User).to receive(:current).and_return(test_user)
      allow(test_user).to receive(:privilege?).with(any_args).and_return(true)
    end

    context 'when flag is enabled' do
      before { allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(true) }

      it 'uses attachable for privilege check' do
        requested_document = double('RequestedDocument', user_id: test_user.id + 1, status_completed?: true)
        attachment = Account.current.attachments.build(attachable_type: 'Catalog::RequestedDocument')
        allow(attachment).to receive(:attachable).and_return(requested_document)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)
        allow(attachment).to receive(:doc_requested_for_current_user?).and_return(false)
        allow(attachment).to receive(:requested_document_restricted?).and_return(false)
        allow(requested_document).to receive(:try).with(:workspace_id).and_return(1)

        expect(attachment.accessible?).to be true
      end
    end

    # TODO: Remove this entire context block during esm_doc_list_view_m1 cleanup
    context 'when flag is disabled' do
      let(:notable) { instance_double('Helpdesk::Ticket') }

      before do
        allow(Account.current).to receive(:esm_doc_list_view_m1?).and_return(false)
        allow(notable).to receive(:try).with(:workspace_id).and_return(1)
      end

      it 'uses attachable.notable for privilege check' do
        requested_document = double('RequestedDocument', user_id: test_user.id + 1)
        note = double('Note', document?: true, requested_document: requested_document, notable: notable)
        attachment = Account.current.attachments.build(attachable_type: 'Helpdesk::Note')
        allow(attachment).to receive(:attachable).and_return(note)
        allow(attachment).to receive(:doc_generator_attachment?).and_return(true)
        allow(attachment).to receive(:doc_requested_for_current_user?).and_return(false)
        allow(attachment).to receive(:requested_document_restricted?).and_return(false)

        expect(attachment.accessible?).to be true
      end
    end
  end

  describe '#collect_model_changes' do
    it 'includes field_label in attachments payload when parent_type is set and attachable has item with matching field' do
      attachment = Account.current.attachments.build(account_id: Account.current.id, parent_type: 'attachment_ri_01', content_file_name: 'doc.pdf')
      attachment.id = 99
      attachment.instance_variable_set(:@central_changes, {})
      attachment.instance_variable_set(:@model_changes, {})
      field = double('Field', column_name: 'attachment_ri_01', label: 'Attach_One')
      item = double('Item', flat_fields: [field])
      requested_item = double('RequestedItem', item: item)
      allow(attachment).to receive(:attachable).and_return(requested_item)
      allow(attachment).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

      attachment.send(:collect_model_changes)

      central = attachment.instance_variable_get(:@central_changes)
      expect(central).to be_present
      expect(central[:attachment][:attachments][:added]).to include(id: 99, name: 'doc.pdf')
      expect(central[:attachment][:attachments][:field_label]).to eq('Attach_One')
    end

    it 'does not add field_label when parent_type is blank (else branch of condition)' do
      attachment = Account.current.attachments.build(account_id: Account.current.id, parent_type: nil, content_file_name: 'doc.pdf')
      attachment.id = 100
      attachment.instance_variable_set(:@central_changes, {})
      attachment.instance_variable_set(:@model_changes, {})
      allow(attachment).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

      attachment.send(:collect_model_changes)

      central = attachment.instance_variable_get(:@central_changes)
      expect(central).to be_present
      expect(central[:attachment][:attachments][:added]).to include(id: 100, name: 'doc.pdf')
      expect(central[:attachment][:attachments]).not_to have_key(:field_label)
    end

    it 'does not add field_label when attachable is nil (else branch of condition)' do
      attachment = Account.current.attachments.build(account_id: Account.current.id, parent_type: 'attachment_ri_01', content_file_name: 'doc.pdf')
      attachment.id = 103
      attachment.instance_variable_set(:@central_changes, {})
      attachment.instance_variable_set(:@model_changes, {})
      allow(attachment).to receive(:attachable).and_return(nil)
      allow(attachment).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

      attachment.send(:collect_model_changes)

      central = attachment.instance_variable_get(:@central_changes)
      expect(central).to be_present
      expect(central[:attachment][:attachments][:added]).to include(id: 103, name: 'doc.pdf')
      expect(central[:attachment][:attachments]).not_to have_key(:field_label)
    end

    it 'does not add field_label when attachable does not respond to :item (else branch of condition)' do
      attachment = Account.current.attachments.build(account_id: Account.current.id, parent_type: 'attachment_ri_01', content_file_name: 'doc.pdf')
      attachment.id = 101
      attachment.instance_variable_set(:@central_changes, {})
      attachment.instance_variable_set(:@model_changes, {})
      ticket = double('Ticket', item: nil)
      allow(ticket).to receive(:respond_to?).with(:item).and_return(false)
      allow(attachment).to receive(:attachable).and_return(ticket)
      allow(attachment).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

      attachment.send(:collect_model_changes)

      central = attachment.instance_variable_get(:@central_changes)
      expect(central).to be_present
      expect(central[:attachment][:attachments]).not_to have_key(:field_label)
    end

    it 'does not add field_label when no flat_field matches parent_type (find returns nil, field_label blank)' do
      attachment = Account.current.attachments.build(account_id: Account.current.id, parent_type: 'attachment_ri_99', content_file_name: 'doc.pdf')
      attachment.id = 102
      attachment.instance_variable_set(:@central_changes, {})
      attachment.instance_variable_set(:@model_changes, {})
      other_field = double('Field', column_name: 'attachment_ri_01', label: 'Other')
      item = double('Item', flat_fields: [other_field])
      requested_item = double('RequestedItem', item: item)
      allow(attachment).to receive(:attachable).and_return(requested_item)
      allow(attachment).to receive(:transaction_include_any_action?).with([:destroy]).and_return(false)

      attachment.send(:collect_model_changes)

      central = attachment.instance_variable_get(:@central_changes)
      expect(central).to be_present
      expect(central[:attachment][:attachments][:added]).to include(id: 102, name: 'doc.pdf')
      expect(central[:attachment][:attachments]).not_to have_key(:field_label)
    end
  end
end
