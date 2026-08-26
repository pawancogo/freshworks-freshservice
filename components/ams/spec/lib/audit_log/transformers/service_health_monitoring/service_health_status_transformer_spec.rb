# frozen_string_literal: true

require_relative '../../../../spec_helper'

describe AuditLog::Transformers::ServiceHealthMonitoring::ServiceHealthStatusTransformer, type: :unit do
  include Ams::AuditLogsHelper

  describe '#transform_description (add_title)' do
    it 'prefixes singular_prefix when there is exactly one change' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        enabled: [true, false]
      )

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes.length).to eq(1)
      expect(changes[0]).to eq(
        "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
        "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
      )
    end

    it 'prepends update title when there are multiple changes' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        label: ['Healthy', 'At risk'],
        enabled: [false, true]
      )

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes[0]).to eq(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.update',
          agent: 'System',
          name: 'At risk'
        )
      )
      expect(changes.length).to be > 1
    end
  end

  describe '#transform_description (rules/operator formatting)' do
    it 'adds operator + rule messages and uses label for hash identifiers/values' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        enabled: [true, false]
      )

      hypertrail_response[:data][:content][:properties][:operator_changes] = [[nil, { 'operator' => 'and' }]]
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        {
          module: { label: 'Service' },
          property: { name: 'impact', label: 'Impact' },
          operator: 'is',
          value: { name: 'high', label: 'High' }
        }
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes[0]).to eq(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.update',
          agent: 'System',
          name: 'Healthy'
        )
      )
      expect(changes).to include(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.operator_update',
          operation: 'ALL'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Service.Impact is High'
        )
      )
    end

    it 'returns [] when there are no supported changes or rules' do
      hypertrail_response = mock_service_health_status_hypertail_response_update({})
      changes = described_class.new(hypertrail_response[:data], {}).transform_description
      expect(changes).to eq([])
    end

    it 'does not emit label_update when label is unchanged' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        label: ['At risk', 'At risk']
      )
      changes = described_class.new(hypertrail_response[:data], {}).transform_description
      expect(changes).to eq([])
    end

    it 'handles rules_modified array/hash shapes and ignores invalid ones' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [false, true])
      hypertrail_response[:data][:content][:properties][:rules_modified] = [
        [
          { module: 'service', property: 'status', operator: 'is', value: 'up' },
          { module: 'service', property: 'status', operator: 'is', value: 'down' }
        ],
        {
          old_rule: { module: 'alert', property: 'severity', operator: 'is', value: 'warning' },
          new_rule: { module: 'alert', property: 'severity', operator: 'is', value: 'critical' }
        },
        'bad'
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to include(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Service.Status is Down'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_removed_title',
          removed: 'Service.Status is Up'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Alert.Severity is Critical'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_removed_title',
          removed: 'Alert.Severity is Warning'
        )
      )
    end

    it 'formats array values including hashes by label' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        {
          module: 'service',
          property: 'impact',
          operator: 'is',
          values: [{ label: 'High' }, { label: 'Low' }]
        }
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to include(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Service.Impact is High, Low'
        )
      )
    end

    it 'clears internal run-state even when called multiple times' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      transformer = described_class.new(hypertrail_response[:data], {})

      transformer.transform_description

      expect(transformer.instance_variable_get(:@rules_added)).to be_nil
      expect(transformer.instance_variable_get(:@rules_removed)).to be_nil
      expect(transformer.instance_variable_get(:@operator_changed)).to be_nil
    end

    it 'ignores rules with nil value (format_value nil branch coverage)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: 'service', property: 'impact', operator: 'is', value: nil }
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end
  end

  describe '#transform_description (enabled truthy coercion)' do
    it 'treats numeric 0/1 as false/true (numeric branch coverage)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [0, 1])
      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Enabled')}"
        ]
      )
    end

    it 'treats string \"true\"/\"false\" as booleans (string branch coverage)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: %w[true false])
      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end

    it 'treats string true/false with whitespace and mixed case (strip.downcase before literal match)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, '  FaLsE  '])
      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end

    it 'uses !!val when string is neither true nor false (string fallthrough)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: ['maybe', false])
      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end

    it 'falls back to truthiness for unknown values (fallback branch coverage)' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [nil, 'true'])
      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Enabled')}"
        ]
      )
    end
  end

  describe '#transform_description (coverage for uncovered branches)' do
    it 'returns ANY for non-and operator via string key dig' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:operator_changes] = [[nil, { 'operator' => 'or' }]]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to include(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.operator_update',
          operation: 'ANY'
        )
      )
    end

    it 'returns ANY for non-and operator via symbol key dig' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:operator_changes] = [[nil, { operator: 'or' }]]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to include(
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.operator_update',
          operation: 'ANY'
        )
      )
    end

    it 'uses service_health_status_name fallback when no label change present' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [false, true])
      hypertrail_response[:data][:content][:properties][:label] = 'CustomStatus'

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'CustomStatus', status: 'Enabled')}"
        ]
      )
    end

    it 'does not emit operator_update when operator is blank after dig' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:operator_changes] = [[nil, {}]]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end

    it 'treats string "false" as falsy in truthy? method' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: ['false', true])

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Enabled')}"
        ]
      )
    end

    it 'uses model_properties actor name when entry actor name is blank' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:actor][:name] = nil
      hypertrail_response[:data][:content][:properties][:actor] = { name: 'ModelAgent' }

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes[0]).to include('ModelAgent')
    end

    it 'falls back to System literal when both actor names are blank' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:actor][:name] = nil
      hypertrail_response[:data][:content][:properties][:actor] = { name: nil }

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes[0]).to include('System')
    end

    it 'returns early from label_update when old_label is blank' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(label: [nil, 'Healthy'])

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq([])
    end

    it 'returns early from enabled_update when old and new are the same' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, true])

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq([])
    end

    it 'ignores rules with Hash module having blank label' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: { label: nil }, property: 'status', operator: 'is', value: 'open' }
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end

    it 'ignores rules with Hash value having blank label' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: 'service', property: 'status', operator: 'is', value: { label: nil } }
      ]

      changes = described_class.new(hypertrail_response[:data], {}).transform_description

      expect(changes).to eq(
        [
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')} " \
          "#{I18n.t('audit_log.service_health_monitoring.description.service_health_status.enabled_update', name: 'Healthy', status: 'Disabled')}"
        ]
      )
    end
  end
end
