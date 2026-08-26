# frozen_string_literal: true

require_relative '../../../spec_helper'

describe AuditLog::Transformers::ServiceHealthMonitoring::BusinessService, type: :unit do
  include Ams::AuditLogsHelper
  let(:singular_prefix) do
    I18n.t('audit_log.service_health_monitoring.description.service_health_status.singular_prefix', agent: 'System')
  end

  describe '#transform (update)' do
    it 'uses the ServiceHealthStatusTransformer for services payload model' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        enabled: [true, false]
      )
      hypertrail_response[:data][:content][:properties][:model] = 'ServiceHealthStatus'

      expect(AuditLog::Transformers::ServiceHealthMonitoring::ServiceHealthStatusTransformer)
        .to receive(:new)
        .with(hypertrail_response[:data])
        .and_call_original

      described_class.new(hypertrail_response[:data], {}).transform
    end

    it 'normalizes action service_health_status_update to update' do
      hypertrail_response = mock_service_health_status_hypertail_response_update({enabled: [true, false]})

      transformed = described_class.new(hypertrail_response[:data], {}).transform

      expect(transformed[:action]).to eq(I18n.t('audit_log.transformer.action_type.update'))
    end

    it 'humanizes label rename' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        {label: ['At risk', 'At Risk']}
      )

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.label_update',
          old_name: 'At risk',
          new_name: 'At Risk'
        )}"
      ])
    end

    it 'humanizes enabled toggle' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        enabled: [true, false]
      )

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.enabled_update',
          name: 'Healthy',
          status: 'Disabled'
        )}"
      ])
    end

    it 'humanizes enabled toggle for string values' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        enabled: %w[true false]
      )

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.enabled_update',
          name: 'Healthy',
          status: 'Disabled'
        )}"
      ])
    end

    it 'does not emit changes for irrelevant/no-op updates' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        updated_at: ['2026-02-19T01:46:36Z', '2026-02-19T01:46:37Z']
      )

      transformed = described_class.new(hypertrail_response[:data], {}).transform
      expect(transformed).to be_nil
    end

    it 'humanizes conditions change via rules_modified' do
      hypertrail_response = mock_service_health_status_hypertail_response_update
      hypertrail_response[:data][:content][:properties][:rules_modified] = [
        {
          old_rule: { module: 'service', property: 'status', operator: 'is', value: 'up' },
          new_rule: { module: 'service', property: 'status', operator: 'is', value: 'down' }
        }
      ]

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.update',
          agent: 'System',
          name: 'Healthy'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Service.Status is Down'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_removed_title',
          removed: 'Service.Status is Up'
        )
      ])
    end

    it 'humanizes conditions change with only added rules' do
      hypertrail_response = mock_service_health_status_hypertail_response_update
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: 'alert', property: 'severity', operator: 'is not', value: 'critical' }
      ]

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Alert.Severity is not Critical'
        )}"
      ])
    end

    it 'humanizes conditions change with only removed rules' do
      hypertrail_response = mock_service_health_status_hypertail_response_update
      hypertrail_response[:data][:content][:properties][:rules_removed] = [
        { module: 'alert', property: 'status', operator: 'is', value: 'open' }
      ]

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_removed_title',
          removed: 'Alert.Status is Open'
        )}"
      ])
    end

    it 'formats values arrays in conditions' do
      hypertrail_response = mock_service_health_status_hypertail_response_update
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: 'alert', property: 'severity', operator: 'is', values: %w[warning critical] }
      ]

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expect(transformed).to eq([
        "#{singular_prefix} #{I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Alert.Severity is Warning, Critical'
        )}"
      ])
    end

    it 'ignores invalid rules payloads when building conditions message' do
      hypertrail_response = mock_service_health_status_hypertail_response_update
      hypertrail_response[:data][:content][:properties][:rules_added] = [{ module: nil, property: 'status', operator: 'is', value: 'open' }]
      hypertrail_response[:data][:content][:properties][:rules_removed] = ['not_a_hash']
      hypertrail_response[:data][:content][:properties][:rules_modified] = [{ old_rule: nil, new_rule: nil }]

      transformed = described_class.new(hypertrail_response[:data], {}).transform
      expect(transformed).to be_nil
    end

    it 'humanizes label + enabled + conditions changes together' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(
        label: ['Healthy', 'At risk'],
        enabled: [false, true]
      )
      hypertrail_response[:data][:content][:properties][:rules_added] = [
        { module: 'alert', property: 'severity', operator: 'is', value: 'warning' }
      ]
      hypertrail_response[:data][:content][:properties][:rules_removed] = [
        { module: 'alert', property: 'status', operator: 'is', value: 'open' }
      ]

      transformed = described_class.new(hypertrail_response[:data], {}).transform[:changes]

      expected = [
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.update',
          agent: 'System',
          name: 'At risk'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.label_update',
          old_name: 'Healthy',
          new_name: 'At risk'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.enabled_update',
          name: 'At risk',
          status: 'Enabled'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_added_title',
          added: 'Alert.Severity is Warning'
        ),
        I18n.t(
          'audit_log.service_health_monitoring.description.service_health_status.conditions_update_removed_title',
          removed: 'Alert.Status is Open'
        )
      ]

      expect(transformed.size).to eq(expected.size)
      idx = 0
      while idx < expected.size
        expected_change = expected[idx]
        actual_change = transformed[idx]
        expect(actual_change).to eq(expected_change), -> do
          <<~MSG
            Mismatch at index #{idx}
            expected: #{expected_change.inspect}
            actual:   #{actual_change.inspect}
            expected.bytes: #{expected_change&.bytes}
            actual.bytes:   #{actual_change&.bytes}
          MSG
        end
        idx += 1
      end
    end

    it 'returns nil description when no transformer is selected' do
      hypertrail_response = mock_service_health_status_hypertail_response_update(enabled: [true, false])

      allow_any_instance_of(described_class).to receive(:transformer_class_for_model).and_return(nil)

      transformer = described_class.new(hypertrail_response[:data], {})
      expect(transformer.transform_description).to be_nil
    end
  end
end

RSpec.describe AuditLogsController, type: :controller, v2_controller: true do
  include AuditLogsTestHelper
  include WorkspaceTestHelper
  include GroupHelper
  include TestCaseMethods
  include Ams::AuditLogsHelper

  before { setup }

  it 'fetch returns transformed service health changes in response JSON' do
    hypertrail_response = mock_service_health_status_hypertail_response_update(
      enabled: [true, false]
    )

    transformed_entry = AuditLog::Transformers::ServiceHealthMonitoring::BusinessService
      .new(hypertrail_response[:data], {})
      .transform

    allow_any_instance_of(AuditLogsController).to receive(:make_fetch_request).and_return(
      { data: [transformed_entry], next_page_token: 'npt' }
    )

    get(:fetch, params: controller_params[:params])

    assert_response(200)
    body = JSON.parse(response.body)
    expect(body['next_page_token']).to eq('npt')
    expect(body['data'].length).to eq(1)
    expect(body['data'][0]['changes']).to eq(transformed_entry[:changes])
  end
end
