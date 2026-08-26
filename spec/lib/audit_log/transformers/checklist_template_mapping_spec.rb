# frozen_string_literal: true

require 'spec_helper'

describe AuditLog::Transformers::ChecklistTemplateMapping, type: :unit do
  let(:base_entry) do
    {
      content: {
        properties: {},
        changes: {},
        associations: {}
      },
      action: 'create',
      actor: { name: 'Test Actor' }
    }
  end

  let(:transformer) { described_class.new(base_entry) }

  before do
    allow(I18n).to receive(:t).and_call_original
  end

  describe '#initialize' do
    it 'initializes with entry and options' do
      expect(transformer).to be_a(AuditLog::Transformers::Base)
      expect(transformer.instance_variable_get(:@entry)).to eq(base_entry)
    end
  end

  describe '#transform_description' do
    it 'calls transform_mapping' do
      allow(transformer).to receive(:transform_mapping).and_return(['test'])
      expect(transformer.transform_description).to eq(['test'])
    end
  end

  describe '#transform' do
    it 'returns nil when Base#transform returns nil (no description changes)' do
      entry = {
        timestamp: 1_700_000_000_000,
        content: {
          type: 'checklist_template_mapping',
          properties: { id: 'CLTM-1' },
          changes: {},
          associations: {}
        },
        action: 'update',
        actor: { id: 1, type: 1, name: 'Actor' }
      }
      instance = described_class.new(entry)
      expect(instance.transform).to be_nil
    end

    it 'overwrites object_id, object_name, action, object_type, and color_flag from checklist template' do
      entry = {
        timestamp: 1_700_000_000_000,
        content: {
          type: 'checklist_template_mapping',
          properties: {
            id: 'CLTM-99',
            workspace_display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          },
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-7', name: 'Onboarding' },
            checklistable: { id: 1, name: 'Catalog item' }
          }
        },
        action: 'create',
        actor: { id: 1, type: 1, name: 'Actor' }
      }
      instance = described_class.new(entry)
      result = instance.transform

      expect(result).to be_a(Hash)
      expect(result[:object_id]).to eq('CLT-7')
      expect(result[:object_name]).to eq('Onboarding')
      expect(result[:action]).to eq(I18n.t('admin.audit_log.action.update'))
      expect(result[:object_type]).to eq('checklist_template')
      expect(result[:color_flag]).to eq('update')
    end
  end

  describe '#transform_mapping' do
    context 'when action is create' do
      let(:entry) do
        {
          content: {
            properties: {},
            changes: {},
            associations: {
              checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
              checklistable: { id: 1, name: 'Test Item' }
            }
          },
          action: 'create',
          actor: { name: 'Test Actor' }
        }
      end

      it 'calls handle_link' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to be_an(Array)
        expect(result.first).to include('Test Checklist')
        expect(result.first).to include('Test Item')
      end
    end

    context 'when action is destroy' do
      let(:entry) do
        {
          content: {
            properties: {},
            changes: {},
            associations: {
              checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
              checklistable: { id: 1, name: 'Test Item' }
            }
          },
          action: 'destroy',
          actor: { name: 'Test Actor' }
        }
      end

      it 'calls handle_unlink' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to be_an(Array)
        expect(result.first).to include('Test Checklist')
        expect(result.first).to include('Test Item')
      end
    end

    context 'when action is update' do
      let(:entry) do
        {
          content: {
            properties: {},
            changes: {},
            associations: {}
          },
          action: 'update',
          actor: { name: 'Test Actor' }
        }
      end

      it 'returns empty array' do
        transformer = described_class.new(entry)
        result = transformer.transform_description
        expect(result).to eq([])
      end
    end
  end

  describe '#extract_properties' do
    it 'returns properties from entry' do
      entry = {
        content: {
          properties: { id: 'CLTM-1' },
          changes: {},
          associations: {}
        }
      }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_properties)).to eq({ id: 'CLTM-1' })
    end

    it 'returns empty hash when properties are missing' do
      entry = { content: { changes: {}, associations: {} } }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_properties)).to eq({})
    end
  end

  describe '#extract_changes' do
    it 'returns changes from entry' do
      entry = {
        content: {
          properties: {},
          changes: { position: [1, 2] },
          associations: {}
        }
      }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_changes)).to eq({ position: [1, 2] })
    end

    it 'returns empty hash when changes are missing' do
      entry = { content: { properties: {}, associations: {} } }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_changes)).to eq({})
    end
  end

  describe '#extract_associations' do
    it 'returns associations from entry' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { name: 'Test Checklist' }
          }
        }
      }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_associations)).to eq({
        checklist_template: { name: 'Test Checklist' }
      })
    end

    it 'returns empty hash when associations are missing' do
      entry = { content: { properties: {}, changes: {} } }
      transformer = described_class.new(entry)
      expect(transformer.send(:extract_associations)).to eq({})
    end
  end

  describe '#handle_link' do
    let(:changes) { {} }
    let(:properties) { {} }

    it 'returns link message when both names are present' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
            checklistable: { id: 1, name: 'Test Item' }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_link, changes, properties)
      expect(result).not_to be_empty
      expect(result.first).to include('Test Checklist')
      expect(result.first).to include('Test Item')
    end

    it 'returns empty array when checklist_name is blank' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: nil },
            checklistable: { id: 1, name: 'Test Item' }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_link, changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when item_name is blank' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
            checklistable: { id: 1, name: nil }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_link, changes, properties)
      expect(result).to eq([])
    end
  end

  describe '#handle_unlink' do
    let(:changes) { {} }
    let(:properties) { {} }

    it 'returns unlink message when both names are present' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
            checklistable: { id: 1, name: 'Test Item' }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_unlink, changes, properties)
      expect(result).not_to be_empty
      expect(result.first).to include('Test Checklist')
      expect(result.first).to include('Test Item')
    end

    it 'returns empty array when checklist_name is blank' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: nil },
            checklistable: { id: 1, name: 'Test Item' }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_unlink, changes, properties)
      expect(result).to eq([])
    end

    it 'returns empty array when item_name is blank' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: 'Test Checklist' },
            checklistable: { id: 1, name: nil }
          }
        }
      }
      transformer = described_class.new(entry)
      result = transformer.send(:handle_unlink, changes, properties)
      expect(result).to eq([])
    end
  end

  describe '#extract_checklist_name' do
    it 'extracts name from associations' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1', name: 'Test Checklist' }
          }
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_checklist_name, changes, properties)
      expect(result).to eq('Test Checklist')
    end

    it 'returns nil when checklist_template is missing' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {}
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_checklist_name, changes, properties)
      expect(result).to be_nil
    end

    it 'returns nil when name is missing' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklist_template: { id: 'CLT-1' }
          }
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_checklist_name, changes, properties)
      expect(result).to be_nil
    end
  end

  describe '#extract_item_name' do
    it 'extracts name from associations' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklistable: { id: 1, name: 'Test Item' }
          }
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_item_name, changes, properties)
      expect(result).to eq('Test Item')
    end

    it 'returns nil when checklistable is missing' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {}
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_item_name, changes, properties)
      expect(result).to be_nil
    end

    it 'returns nil when name is missing' do
      entry = {
        content: {
          properties: {},
          changes: {},
          associations: {
            checklistable: { id: 1 }
          }
        }
      }
      transformer = described_class.new(entry)
      changes = {}
      properties = {}
      result = transformer.send(:extract_item_name, changes, properties)
      expect(result).to be_nil
    end
  end
end
