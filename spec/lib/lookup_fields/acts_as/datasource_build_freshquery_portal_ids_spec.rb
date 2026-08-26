# frozen_string_literal: true

require 'spec_helper'
# Extracted from lookup_fields_controller_spec.rb — pure Datasource#build_freshquery
# behaviour (no controller / no log_in) to keep the heavy controller spec smaller.
RSpec.describe 'LookupFields::ActsAs::Datasource#build_freshquery (portal_ids)', type: :unit do
  describe '#build_freshquery' do
    context 'when using includes_any operator' do
      context 'when field is portal_ids' do
        it 'builds single-id freshquery with IN clause' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [638]}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN (638)')
        end

        it 'builds multi-id freshquery with IN clause' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [10, 20]}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN (10,20)')
        end

        it 'still emits IN fragment when value list is empty' do
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => []}]
          res = Class.new.include(LookupFields::ActsAs::Datasource).safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('portal_ids IN ()')
        end

        it 'applies freshquery mapping for portal_ids when present' do
          mapped_class = Class.new do
            include LookupFields::ActsAs::Datasource

            def self.condition_name_mappings(query_type = nil)
              return { 'portal_ids' => 'mapped_portal_ids' } if query_type == :freshquery
              {}
            end

            def self.supported_filters(persona)
              [:portal_ids]
            end

            def self.lookup_search_scoper(persona)
              []
            end
          end
          conditions = [{'name' => 'portal_ids', 'operator' => 'includes_any', 'value' => [99]}]
          res = mapped_class.safe_send(:build_freshquery, conditions, :agents)
          expect(res).to eq('mapped_portal_ids IN (99)')
        end
      end
    end
  end
end
