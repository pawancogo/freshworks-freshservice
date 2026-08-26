# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Itil::ApiControllerMethods, type: :module do
  describe '#sanitize_planning_description' do
    let(:dummy_class) do
      Class.new do
        include Itil::ApiControllerMethods

        attr_accessor :params

        def cname
          'change'
        end

        def action
          :create
        end

        def create?
          true
        end

        def scoper
          OpenStruct.new(new: nil)
        end
      end
    end

    def planning_field(name)
      double('PlanningField', name: name)
    end

    def sanitize_planning(field_name, description)
      instance = dummy_class.new
      instance.params = ActionController::Parameters.new(
        type: 'CHANGE',
        change: { field_name => { description: description } }
      )
      instance.instance_variable_set(:@planning_fields, [planning_field(field_name)])
      instance.send(:sanitize_planning_description)
      instance.params[:change][field_name]
    end

    context 'HTML entity decoding in planning field descriptions' do
      context 'when creating change with planning fields containing HTML entities' do
        it 'decodes &nbsp; to space in description field' do
          result = sanitize_planning(:reason_for_change, '<div dir="ltr">Checking.&nbsp;</div>')

          expect(result[:description]).to eq('Checking. ')
          expect(result[:description_html]).to include('Checking.')
        end

        it 'decodes multiple &nbsp; entities in change_reason' do
          result = sanitize_planning(:reason_for_change, '<p>Test&nbsp;&nbsp;&nbsp;multiple&nbsp;spaces</p>')

          expect(result[:description]).to eq('Test   multiple spaces')
        end

        it 'decodes &nbsp; in change_plan (rollout_plan)' do
          result = sanitize_planning(:rollout_plan, '<div>Step 1.&nbsp;Deploy</div>')

          expect(result[:description]).to eq('Step 1. Deploy')
        end

        it 'decodes &nbsp; in backout_plan' do
          result = sanitize_planning(:backout_plan, '<div>Rollback.&nbsp;Restore</div>')

          expect(result[:description]).to eq('Rollback. Restore')
        end

        it 'decodes &nbsp; in change_impact' do
          result = sanitize_planning(:change_impact, '<p>High&nbsp;impact&nbsp;change</p>')

          expect(result[:description]).to eq('High impact change')
        end

        it 'handles mixed content with HTML tags and &nbsp;' do
          result = sanitize_planning(
            :reason_for_change,
            '<div><strong>Important:</strong>&nbsp;System upgrade</div>'
          )

          expect(result[:description]).to eq('Important: System upgrade')
        end

        it 'handles empty string without errors' do
          result = sanitize_planning(:reason_for_change, '')

          expect(result[:description]).to be_empty
        end

        it 'handles nil description when plain(planning) is nil (skips &.strip)' do
          result = sanitize_planning(:reason_for_change, nil)

          expect(result[:description]).to be_nil
          expect(result[:description_html]).to be_nil
        end

        it 'handles plain text without HTML entities' do
          result = sanitize_planning(:reason_for_change, '<div>Simple text without entities</div>')

          expect(result[:description]).to eq('Simple text without entities')
        end
      end

      context 'when updating change with planning fields containing HTML entities' do
        it 'decodes &nbsp; to space when updating planning fields' do
          result = sanitize_planning(:reason_for_change, '<div>Updated.&nbsp;Content</div>')

          expect(result[:description]).to eq('Updated. Content')
        end
      end

      context 'when planning field params are not present' do
        it 'skips fields that are blank' do
          instance = dummy_class.new
          instance.params = ActionController::Parameters.new(
            type: 'CHANGE',
            change: {
              reason_for_change: { description: '<div>Present.&nbsp;</div>' },
              rollout_plan: {}
            }
          )
          instance.instance_variable_set(
            :@planning_fields,
            [planning_field(:reason_for_change), planning_field(:rollout_plan)]
          )

          instance.send(:sanitize_planning_description)

          expect(instance.params[:change][:reason_for_change][:description]).to eq('Present. ')
          expect(instance.params[:change][:rollout_plan]).to eq({})
        end
      end
    end
  end
end
