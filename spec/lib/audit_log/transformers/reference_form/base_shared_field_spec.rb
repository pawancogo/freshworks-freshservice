# frozen_string_literal: true
RSpec.describe AuditLog::Transformers::ReferenceForm::BaseSharedField do
  describe 'transform description' do
    it 'should transform create action description' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label' }, changes: {} }, action: :create }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.create', field_name: 'Test Label')])
    end

    it 'should transform delete action description' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label', deleted: true }, changes: {} }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.delete', field_name: 'Test Label')])
    end

    it 'should transform update action description' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label' }, changes: { required: [true, false] } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.update', field_name: 'Test Label')])
    end

    it 'should transform update action description when label is changed' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label' }, changes: { label: ['Old Label', 'Test Label'] } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.update', field_name: 'Test Label'), [I18n.t('audit_log.shared_field.description.rename', old_value: 'Old Label', new_value: 'Test Label')]])
    end

    it 'should transform update action description when field is archived' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label' }, changes: { fo_archived: [nil, 'true'] } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.update', field_name: 'Test Label'), [I18n.t('audit_log.shared_field.description.archive', field_name: 'Test Label')]])
    end

    it 'should transform update action description when field is unarchived' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label' }, changes: { fo_archived: %w(true false) } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.transform_description).to eq([I18n.t('audit_log.shared_field.description.update', field_name: 'Test Label'), [I18n.t('audit_log.shared_field.description.unarchive', field_name: 'Test Label')]])
    end

    it 'should transform object_name' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Label', type: 1010 }, changes: { label: ['Old Label', 'Test Label'] } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.send(:object_name, entry[:content][:properties])).to eq('Test Label')
    end

    it 'should transform object_name of a content field' do
      entry = { content: { type: :shared_field, properties: { label: 'Test Content', type: 1024, field_options: { content_name: 'Test Label' } }, changes: { label: ['Old Label', 'Test Label'] } }, action: :update }
      transformer = described_class.new(entry, { some_option: 'value' })
      expect(transformer.send(:object_name, entry[:content][:properties])).to eq('Test Label')
    end
  end
end
