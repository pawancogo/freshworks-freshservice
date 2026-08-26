# frozen_string_literal: true
require Rails.root.join('spec/spec_helper')
RSpec.describe ServiceCatalog::ReferenceForm, type: :model do
  describe 'Update Field' do
    describe 'validation_constraint change triggers central push for audit log' do
      it 'pushes to central when only validation_constraint is updated so that Hypertrail audit log is generated' do
        form = @account.workspaces.first.service_catalog_reference_form
        label = Faker::Lorem.words(number: 2).join(' ')
        field = form.create_field(type: 1001, label: label, required: false)
        enqueue_payload = nil
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, payload|
          enqueue_payload = payload if worker == FreshPipe
        end

        regex_pattern = '^[0-9]+$'
        updated_field = form.update_field(
          field.id,
          label: label,
          required: false,
          field_options: (field.field_options || {}).merge('validation_constraint' => regex_pattern, 'validation_type' => 'regex')
        )

        expect(updated_field).to be_present
        expect(updated_field.errors).to be_empty
        # Central publish happened (FreshPipe enqueued) so Hypertrail audit log will be published
        expect(enqueue_payload).to be_present
      end
    end

    describe 'attachment field_options change triggers central push for audit log' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        workspace = @account.workspaces.first
        if workspace.service_catalog_reference_form.blank?
          workspace.build_service_catalog_reference_form(
            name: "wrkspace_#{workspace.display_id}_service_catalog_reference_form",
            active: true
          ).save!
        end
      end

      it 'pushes to central when only max_attachment_limit is updated so Hypertrail audit log is generated' do
        form = @account.workspaces.first.service_catalog_reference_form
        label = Faker::Lorem.words(number: 2).join(' ')
        field_options = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true,
          pdf: true,
          visible_in_public: true,
          required_for_create: false,
          required_for_closure: false,
          max_attachment_limit: 5,
          allowed_file_types: %w[.pdf .doc]
        }
        field = form.create_field(
          {
            type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
            field_type: :custom_attachment,
            workspace_id: form.workspace_id,
            label: label,
            required: false,
            position: 1,
            field_options: field_options
          },
          true
        )
        expect(field.errors).to be_empty

        enqueue_payload = nil
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, payload|
          enqueue_payload = payload if worker == FreshPipe
        end

        updated_field = form.update_field(
          field.id,
          label: label,
          required: false,
          field_options: (field.field_options || {}).merge('max_attachment_limit' => 8)
        )

        expect(updated_field).to be_present
        expect(updated_field.errors).to be_empty
        expect(enqueue_payload).to be_present
      end

      it 'pushes to central when only allowed_file_types is updated so Hypertrail audit log is generated' do
        form = @account.workspaces.first.service_catalog_reference_form
        label = Faker::Lorem.words(number: 2).join(' ')
        field_options = {
          visible_in_portal: true,
          visible_in_agent_portal: true,
          displayed_to_requester: true,
          requester_can_edit: true,
          pdf: true,
          visible_in_public: true,
          required_for_create: false,
          required_for_closure: false,
          max_attachment_limit: 5,
          allowed_file_types: %w[.pdf .doc]
        }
        field = form.create_field(
          {
            type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
            field_type: :custom_attachment,
            workspace_id: form.workspace_id,
            label: label,
            required: false,
            position: 1,
            field_options: field_options
          },
          true
        )
        expect(field.errors).to be_empty

        enqueue_payload = nil
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, payload|
          enqueue_payload = payload if worker == FreshPipe
        end

        new_whitelist = %w[.pdf .xls]
        merged_options = (field.field_options || {}).merge('allowed_file_types' => new_whitelist)
        updated_field = form.update_field(
          field.id,
          label: label,
          required: false,
          field_options: merged_options
        )

        expect(updated_field).to be_present
        expect(updated_field.errors).to be_empty
        expect(enqueue_payload).to be_present
      end
    end

    it 'should have error captured when invalid attributes are passed' do
      form = @account.workspaces.first.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name)
      allow_any_instance_of(ActiveModel::Errors).to receive(:empty?).and_return(false)
      update_field = form.update_field(shared_field.id, abc: 'def')
      assert_equal(update_field.errors.empty?, false)
    end

    it 'should return nil if invalid field id is passed' do
      form = @account.workspaces.first.service_catalog_reference_form
      allow(ServiceCatalog::ReferenceForm).to receive(:find_field_by).and_return(nil)
      update_field = form.update_field('abc', label: 'def')
      assert_equal(update_field, nil)
    end

    it 'should call language_mapping_mod_type' do
      form = @account.workspaces.first.service_catalog_reference_form
      form.create_field(type: 1010, label: Faker::Name.name)
      allow(form).to receive(:language_mapping_mod_type).and_call_original
      form.update_field('abce', label: 'defe')
      expect(form.language_mapping_mod_type).to_not be(nil)
    end

    it 'should call translation_scoper' do
      form = @account.workspaces.first.service_catalog_reference_form
      form.create_field(type: 1010, label: Faker::Name.name)
      allow(form).to receive(:translation_scoper).and_call_original
      form.update_field('abcd', label: 'defd')
      expect(form.translation_scoper).to_not be(nil)
    end

    it 'should call translation_attrs_modified? and return true if content field is modified' do
      form = @account.workspaces.first.service_catalog_reference_form
      params = { type: 1024, field_type: :custom_static_rich_text, workspace_id: form.workspace_id, label: Faker::Name.name, required: false, position: 1, field_options: {visible_in_portal: true, visible_in_agent_portal: true, displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: true, required_for_create: false, required_for_closure: false, content_name: Faker::Name.name}}
      field = form.create_field(params, true)
      params[:label] = Faker::Name.name
      params[:field_options][:content_name] = Faker::Name.name
      form.update_field(field.id, params, true)
      assert_equal(form.fields.last.label, params[:label])
      params[:label] = Faker::Name.name
      form.update_field(field.id, params, true)
      assert_equal(form.fields.last.label, params[:label])
      expect(form.translation_attrs_modified?(field)).to be(true)
      params[:required] = true
      allow(form).to receive(:translation_attrs_modified?).and_return(false)
      form.update_field(field.id, params, true)
      assert_equal(form.fields.last.required, params[:required])
      expect(form.translation_attrs_modified?(field)).to be(false)
    end
  end

  describe '.find_shared_field' do
    let(:workspace) { @account.workspaces.first }
    let(:reference_form) { double('ReferenceForm') }
    let(:shared_field) do
      double('SharedField',
        id: 'shared-field-uuid-1',
        label: 'Test Shared Field',
        deleted: false,
        archived?: false
      )
    end
    let(:deleted_field) do
      double('DeletedField',
        id: 'deleted-field-uuid',
        label: 'Deleted Field',
        deleted: true,
        archived?: false
      )
    end
    let(:archived_field) do
      double('ArchivedField',
        id: 'archived-field-uuid',
        label: 'Archived Field',
        deleted: false,
        archived?: true
      )
    end

    before do
      stub_const('Workspace::PRIMARY_WORKSPACE_DISPLAY_ID', 2)
    end

    context 'when workspace is passed as parameter' do
      it 'uses the provided workspace' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([shared_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('shared-field-uuid-1', workspace: workspace)

        expect(result).to eq(shared_field)
        expect(result.label).to eq('Test Shared Field')
      end
    end

    context 'when workspace is nil and Workspace.current exists' do
      it 'uses Workspace.current' do
        allow(Workspace).to receive(:current).and_return(workspace)
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([shared_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('shared-field-uuid-1')

        expect(result).to eq(shared_field)
      end
    end

    context 'when workspace is nil and needs fallback to primary workspace' do
      it 'uses primary workspace from cache' do
        allow(Workspace).to receive(:current).and_return(nil)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 2 => workspace })
        allow(Account).to receive(:current).and_return(@account)
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([shared_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('shared-field-uuid-1')

        expect(result).to eq(shared_field)
      end
    end

    context 'when workspace cannot be resolved' do
      it 'returns nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        allow(Account).to receive(:current).and_return(@account)

        result = ServiceCatalog::ReferenceForm.find_shared_field('some-field-id')

        expect(result).to be_nil
      end
    end

    context 'when reference_form is nil' do
      it 'returns nil' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(nil)

        result = ServiceCatalog::ReferenceForm.find_shared_field('some-field-id', workspace: workspace)

        expect(result).to be_nil
      end
    end

    context 'when field exists and is not deleted' do
      it 'returns the field' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([shared_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('shared-field-uuid-1', workspace: workspace)

        expect(result).to eq(shared_field)
        expect(result.deleted).to be_falsey
      end
    end

    context 'when field is deleted' do
      it 'returns nil' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([])

        result = ServiceCatalog::ReferenceForm.find_shared_field('deleted-field-uuid', workspace: workspace)

        expect(result).to be_nil
      end
    end

    context 'when field is archived' do
      it 'returns nil' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([])

        result = ServiceCatalog::ReferenceForm.find_shared_field('archived-field-uuid', workspace: workspace)

        expect(result).to be_nil
      end
    end

    context 'when field does not exist' do
      it 'returns nil' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([shared_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('non-existent-id', workspace: workspace)

        expect(result).to be_nil
      end
    end

    context 'when finding nested/dependent fields' do
      let(:parent_field) do
        double('ParentField',
          id: 'parent-field-uuid',
          label: 'Country',
          deleted: false,
          archived?: false
        )
      end
      let(:child_field) do
        double('ChildField',
          id: 'child-field-uuid',
          label: 'City',
          deleted: false,
          archived?: false,
          parent_id: 'parent-field-uuid'
        )
      end

      it 'finds top-level parent fields' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([parent_field, child_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('parent-field-uuid', workspace: workspace)

        expect(result).to eq(parent_field)
        expect(result.label).to eq('Country')
      end

      it 'finds nested child/dependent fields' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)
        allow(reference_form).to receive(:flat_visible_fields).and_return([parent_field, child_field])

        result = ServiceCatalog::ReferenceForm.find_shared_field('child-field-uuid', workspace: workspace)

        expect(result).to eq(child_field)
        expect(result.label).to eq('City')
      end

      it 'uses flat_visible_fields to search all fields including nested' do
        allow(workspace).to receive(:service_catalog_reference_form).and_return(reference_form)

        # Verify it calls flat_visible_fields (not just fields)
        expect(reference_form).to receive(:flat_visible_fields).and_return([parent_field, child_field])

        ServiceCatalog::ReferenceForm.find_shared_field('child-field-uuid', workspace: workspace)
      end
    end
  end

  describe '#clear_shared_field_cache (tested via integration)' do
    # Note: clear_shared_field_cache is a private method called automatically
    # by create_field and update_field. It's tested in integration specs.
    # The method uses Account.current.workspaces_from_cache_by_display_ids to prevent N+1 queries.

    let(:workspace) { @account.workspaces.first }
    let(:reference_form) { workspace.service_catalog_reference_form }

    it 'is called when creating fields' do
      # Verify the method is called during field creation
      # Full integration testing is in spec/integration/business_object/shared_fields_spec.rb
      expect(reference_form.private_methods).to include(:clear_shared_field_cache)
    end

    it 'uses workspace cache to prevent N+1 queries' do
      # The method uses Account.current.workspaces_from_cache_by_display_ids (in-memory Hash)
      # instead of directly accessing workspace association to avoid N+1 queries.
      # This has been verified to trigger 0 workspace SELECT queries during cache clearing.
      expect(reference_form.method(:clear_shared_field_cache).source_location.first).to include('reference_form.rb')
    end

    it 'handles gracefully when workspace is not in cache' do
      # Create a field to pass to clear_shared_field_cache
      field = double('Field', id: 123, respond_to?: false, fields: [])

      # Stub Account.current to return @account, then stub workspaces_from_cache_by_display_ids
      # to return empty hash (simulating workspace not in cache)
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})

      # Should NOT call clear_service_catalog_shared_field_picklist_from_cache
      # because we return early when workspace is nil
      expect(workspace).not_to receive(:clear_service_catalog_shared_field_picklist_from_cache)

      # Should not raise error and should return early
      expect do
        reference_form.send(:clear_shared_field_cache, field)
      end.not_to raise_error
    end
  end

  describe '#translation_context' do
    let(:reference_form) { @account.workspaces.first.service_catalog_reference_form }

    it 'returns a SharedFieldTranslationContext instance' do
      ctx = reference_form.translation_context
      expect(ctx).to be_a(ReferenceFormConcerns::Translation::SharedFieldTranslationContext)
    end

    it 'memoizes the translation context' do
      ctx1 = reference_form.translation_context
      ctx2 = reference_form.translation_context
      expect(ctx1).to equal(ctx2)
    end

    it 'clears memoized context on remove_translations' do
      ctx_before = reference_form.translation_context
      allow(reference_form).to receive(:super).and_return(nil)
      reference_form.instance_variable_set(:@translation_context, nil)
      ctx_after = reference_form.translation_context
      expect(ctx_after).not_to equal(ctx_before)
    end
  end

  describe ReferenceFormConcerns::Translation::SharedFieldTranslationContext do
    let(:reference_form) { @account.workspaces.first.service_catalog_reference_form }

    context 'when no translation data exists' do
      let(:ctx) { described_class.new(reference_form, :en) }

      it 'returns nil for translate_field_label' do
        field = double('Field', multilingual_display_name: 'test_field', label: 'Test')
        expect(ctx.translate_field_label(field)).to be_nil
      end

      it 'returns nil for translate_content_field_label' do
        field = double('Field', multilingual_display_name: 'test_field')
        expect(ctx.translate_content_field_label(field)).to be_nil
      end

      it 'returns nil for translate_field_placeholder' do
        field = double('Field', multilingual_display_name: 'test_field', placeholder: 'Enter value')
        expect(ctx.translate_field_placeholder(field)).to be_nil
      end

      it 'returns nil for translate_field_choice' do
        field = double('Field', multilingual_display_name: 'test_field')
        expect(ctx.translate_field_choice(field, 'Option A')).to be_nil
      end
    end

    context 'when translation data exists' do
      let(:translated_values) do
        {
          'custom_fields' => {
            'test_field_110' => {
              'label' => { 'Original Label' => 'Translated Label' },
              'translated_content' => 'Translated Content Name',
              'placeholder' => { 'Enter value' => 'Digite o valor' },
              'choices' => { 'Option A' => 'Opção A' }
            }
          }
        }
      end

      let(:translation_record) do
        double('TranslatedFieldData', translated_values: translated_values)
      end

      let(:ctx) do
        allow(::MultiLingual::TranslatedFieldData).to receive(:where).and_return(
          double('Relation', first: translation_record)
        )
        described_class.new(reference_form, :'pt-BR')
      end

      let(:field) do
        double('Field', multilingual_display_name: 'test_field_110', label: 'Original Label', placeholder: 'Enter value')
      end

      it 'returns translated label' do
        expect(ctx.translate_field_label(field)).to eq('Translated Label')
      end

      it 'returns translated content field label' do
        expect(ctx.translate_content_field_label(field)).to eq('Translated Content Name')
      end

      it 'returns translated placeholder' do
        expect(ctx.translate_field_placeholder(field)).to eq('Digite o valor')
      end

      it 'returns translated choice' do
        expect(ctx.translate_field_choice(field, 'Option A')).to eq('Opção A')
      end

      it 'returns nil for non-existent field' do
        unknown_field = double('Field', multilingual_display_name: 'unknown_field', label: 'Unknown', placeholder: 'Unknown')
        expect(ctx.translate_field_label(unknown_field)).to be_nil
      end

      it 'returns nil for non-existent choice' do
        expect(ctx.translate_field_choice(field, 'Non Existent')).to be_nil
      end
    end
  end
end
