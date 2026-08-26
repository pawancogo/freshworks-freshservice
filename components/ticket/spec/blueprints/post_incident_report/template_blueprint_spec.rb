# frozen_string_literal: true

require_relative '../../spec_helper'

module PostIncidentReport
  RSpec.describe TemplateBlueprint, type: :blueprint do
    let(:template) do
      Helpdesk::PostIncidentReportTemplate.new(name: Faker::Name.name, template_data: Faker::Lorem.sentence)
    end
    context '#table_ui_private' do
      it 'should render table_ui_private fields' do
        expected_keys = %w(id title created_by updated_by state primary post_incident_reports created_at updated_at workspace_id is_related_incident_enabled)
        json = described_class.render_as_json(template, view: :table_ui_private)
        expect(json.keys).to match_array(expected_keys)
      end

      it 'should render post_incident_reports with count' do
        json = described_class.render_as_json(template, view: :table_ui_private)
        expect(json['post_incident_reports'].keys).to match_array(%w(count))
        expect(json['post_incident_reports']['count']).to eq(0)
      end
    end

    context '#list_view' do
      it 'should render list_view fields' do
        expected_keys = %w(id title primary workspace_id)
        json = described_class.render_as_json(template, view: :list_view)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context '#private_api' do
      it 'should render private_api fields' do
        expected_keys = %w(id title created_by updated_by state content_html primary post_incident_reports created_at updated_at workspace_id is_related_incident_enabled)
        json = described_class.render_as_json(template, view: :private_api)
        expect(json.keys).to match_array(expected_keys)
      end

      it 'should render post_incident_reports with count' do
        json = described_class.render_as_json(template, view: :private_api)
        expect(json['post_incident_reports'].keys).to match_array(%w(count))
        expect(json['post_incident_reports']['count']).to eq(0)
      end
    end

    context '#public_api' do
      it 'should render public_api fields' do
        expected_keys = %w(id title updated_by state content_html primary created_at updated_at workspace_id related_incident_enabled)
        json = described_class.render_as_json(template, view: :public_api)
        expect(json.keys).to match_array(expected_keys)
      end
    end

    context '#public_api_index' do
      it 'should render public_api_index fields' do
        expected_keys = %w(id title updated_by state primary created_at updated_at workspace_id related_incident_enabled)
        json = described_class.render_as_json(template, view: :public_api_index)
        expect(json.keys).to match_array(expected_keys)
      end
    end
  end
end
