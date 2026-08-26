# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ListView::Configs::Journeys::JourneyRequestActivityConfig, type: :unit do
  let(:config) { described_class.new('journeys.journey_request_activity') }

  describe '#entity_name' do
    it 'returns the entity name with module prefix' do
      expect(config.entity_name).to eq('journeys.journey_request_activity')
    end
  end

  describe '#model_class_name' do
    it 'returns the model class name' do
      expect(config.model_class_name).to eq('Journeys::JourneyRequestActivity')
    end
  end

  describe '#base_route_path' do
    it 'returns the base route path' do
      expect(config.base_route_path).to eq('employee_journeys/requests/activities')
    end
  end

  describe '#response_root_key' do
    it 'returns the response root key' do
      expect(config.response_root_key).to eq('journey_request_activity_filter')
    end
  end

  describe '#default_filters' do
    it 'returns all default filters' do
      filters = config.default_filters
      expect(filters).to be_a(Hash)
      expect(filters).to have_key(:in_progress_activities)
      expect(filters).to have_key(:overdue_activities)
      expect(filters).to have_key(:near_due_date_activities)
      expect(filters).to have_key(:all_activities)
    end

    it 'returns filters with correct structure' do
      in_progress = config.default_filters[:in_progress_activities]
      expect(in_progress).to be_an(Array)
      expect(in_progress.first).to have_key(:condition)
      expect(in_progress.first).to have_key(:operator)
      expect(in_progress.first).to have_key(:value)
    end
  end

  describe '#visible_default_filters' do
    it 'returns list of visible default filter keys' do
      visible = config.visible_default_filters
      expect(visible).to be_an(Array)
      expect(visible).to include('in_progress_activities', 'overdue_activities', 'near_due_date_activities')
    end
  end

  describe '#default_columns' do
    it 'returns array of column definitions' do
      columns = config.default_columns
      expect(columns).to be_an(Array)
      expect(columns.size).to be > 0
    end

    it 'includes required columns' do
      column_names = config.default_columns.map { |c| c[:name] }
      expect(column_names).to include('activity_name', 'activity_type', 'journey_request_name', 'status')
    end

    it 'has activity_name column as fixed' do
      activity_name_column = config.default_columns.find { |c| c[:name] == 'activity_name' }
      expect(activity_name_column[:fixed]).to be(true)
    end
  end

  describe '#filterable_fields' do
    it 'returns list of filterable field names' do
      fields = config.filterable_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('journey_request_id', 'journey_config_id', 'assignee_id', 'status', 'state')
    end
  end

  describe '#autocomplete_fields' do
    it 'returns list of autocomplete field names' do
      fields = config.autocomplete_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('activity_config_id', 'assignee_id', 'journey_request_id')
    end
  end

  describe '#date_fields' do
    it 'returns list of date field names' do
      fields = config.date_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('start_date', 'due_date', 'closed_at', 'inprogress_at', 'updated_at')
    end
  end

  describe '#operators_for_field' do
    it 'returns correct operators for status field' do
      operators = config.operators_for_field('status')
      expect(operators).to include('is', 'is_in')
    end

    it 'returns correct operators for date fields' do
      operators = config.operators_for_field('due_date')
      expect(operators).to include('with_in', 'is_between')
    end

    it 'returns correct operators for assignee_id field' do
      operators = config.operators_for_field('assignee_id')
      expect(operators).to include('is', 'is_in')
    end

    it 'returns with_in and is_between for inprogress_at (supports scalar, array, hash values)' do
      operators = config.operators_for_field('inprogress_at')
      expect(operators).to include('with_in', 'is_between')
    end

    it 'returns is_in for journey_request_type (supports array values)' do
      operators = config.operators_for_field('journey_request_type')
      expect(operators).to include('is_in')
    end

    it 'returns is_in for journey_request_status (supports array values)' do
      operators = config.operators_for_field('journey_request_status')
      expect(operators).to include('is_in')
    end
  end

  describe '#sort_fields' do
    it 'returns array of sort field options' do
      sort_fields = config.sort_fields
      expect(sort_fields).to be_an(Array)
      expect(sort_fields.size).to be > 0
    end

    it 'includes expected sort fields' do
      sort_keys = config.sort_fields.map { |f| f[:key] }
      expect(sort_keys).to include('due_date', 'inprogress_at', 'closed_date')
    end
  end

  describe '#default_sort_field' do
    it 'returns the default sort field' do
      expect(config.default_sort_field).to eq(:inprogress_at)
    end
  end

  describe '#default_sort_order' do
    it 'returns the default sort order' do
      expect(config.default_sort_order).to eq('desc')
    end
  end

  describe '#label_for_filter' do
    it 'returns label for known filter' do
      label = config.label_for_filter(:in_progress_activities)
      expect(label).to be_present
      expect(label).to match(/in.?progress/i)
    end

    it 'returns humanized label for unknown filter' do
      label = config.label_for_filter(:unknown_filter)
      expect(label).to be_present
      expect(label.downcase).to include('unknown')
    end
  end

  describe '#required_privilege' do
    it 'returns the required privilege' do
      expect(config.required_privilege).to eq(:view_journey_requests)
    end
  end

  describe '#required_feature' do
    it 'returns the required feature' do
      expect(config.required_feature).to eq(:journeys)
    end
  end

  describe '#default_per_page' do
    it 'returns the default per page value' do
      expect(config.default_per_page).to eq(30)
    end
  end

  describe '#per_page_options' do
    it 'returns array of per page options' do
      options = config.per_page_options
      expect(options).to be_an(Array)
      expect(options).to include(10, 20, 30, 50, 100)
    end
  end
end
