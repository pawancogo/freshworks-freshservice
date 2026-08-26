# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ListView::Configs::Journeys::JourneyRequestConfig, type: :unit do
  let(:config) { described_class.new('journeys.journey_request') }

  describe '#entity_name' do
    it 'returns the entity name with module prefix' do
      expect(config.entity_name).to eq('journeys.journey_request')
    end
  end

  describe '#model_class_name' do
    it 'returns the model class name' do
      expect(config.model_class_name).to eq('Journeys::Filter')
    end
  end

  describe '#base_route_path' do
    it 'returns the base route path' do
      expect(config.base_route_path).to eq('employee_journeys/requests/v2')
    end
  end

  describe '#response_root_key' do
    it 'returns the response root key' do
      expect(config.response_root_key).to eq('journey_request_filter')
    end
  end

  describe '#default_filters' do
    it 'returns all default filters' do
      filters = config.default_filters
      expect(filters).to be_a(Hash)
      expect(filters).to have_key(:in_progress)
      expect(filters).to have_key(:my_in_progress)
      expect(filters).to have_key(:all)
      expect(filters).to have_key(:completed)
      expect(filters).to have_key(:my_completed)
    end

    it 'returns filters with correct structure' do
      in_progress = config.default_filters[:in_progress]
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
      expect(visible).to include('in_progress', 'my_in_progress', 'all', 'completed', 'my_completed')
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
      expect(column_names).to include('title', 'type', 'status', 'requester')
    end

    it 'has title column as fixed' do
      title_column = config.default_columns.find { |c| c[:name] == 'title' }
      expect(title_column[:fixed]).to be(true)
    end
  end

  describe '#filterable_fields' do
    it 'returns list of filterable field names' do
      fields = config.filterable_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('status', 'type', 'requester_id', 'owner_id', 'created_at', 'end_date')
    end
  end

  describe '#autocomplete_fields' do
    it 'returns list of autocomplete field names' do
      fields = config.autocomplete_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('requester_id', 'owner_id', 'requested_for_id')
    end
  end

  describe '#date_fields' do
    it 'returns list of date field names' do
      fields = config.date_fields
      expect(fields).to be_an(Array)
      expect(fields).to include('created_at', 'end_date')
    end
  end

  describe '#operators_for_field' do
    it 'returns correct operators for status field' do
      operators = config.operators_for_field('status')
      expect(operators).to include('is_in', 'is_not_in')
    end

    it 'returns correct operators for date fields' do
      operators = config.operators_for_field('created_at')
      expect(operators).to include('with_in', 'is_between', 'is_greater_than', 'is_less_than')
    end

    it 'returns correct operators for user fields' do
      operators = config.operators_for_field('requester_id')
      expect(operators).to include('is_in', 'is_not_in', 'is_not_provided')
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
      expect(sort_keys).to include('created_at', 'status', 'title', 'end_date')
    end
  end

  describe '#default_sort_field' do
    it 'returns the default sort field' do
      expect(config.default_sort_field).to eq(:created_at)
    end
  end

  describe '#default_sort_order' do
    it 'returns the default sort order' do
      expect(config.default_sort_order).to eq('desc')
    end
  end

  describe '#label_for_filter' do
    it 'returns translated label for known filter' do
      label = config.label_for_filter(:in_progress)
      expect(label).to be_a(String)
      expect(label).not_to be_empty
    end

    it 'returns humanized label for unknown filter' do
      label = config.label_for_filter(:unknown_filter)
      expect(label).to eq('Unknown filter')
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
      expect(options).to include(10, 25, 30, 50, 100)
    end
  end
end
