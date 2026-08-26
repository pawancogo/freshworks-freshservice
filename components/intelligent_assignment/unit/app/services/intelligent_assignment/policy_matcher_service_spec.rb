# frozen_string_literal: true
# class Hash
#   def deep_symbolize_keys
#     transform_keys(&:to_sym).transform_values do |value|
#       case value
#       when Hash
#         value.deep_symbolize_keys
#       when Array
#         value.map { |v| v.is_a?(Hash) ? v.deep_symbolize_keys : v }
#       else
#         value
#       end
#     end
#   end
# end

# class String
#   def to_date
#     Date.parse(self)
#   end
# end

# Object.const_set('Helpdesk', Module.new)
# Object.const_set('Ticket', Module.new)
# Object.const_set('RuleEngine', Module.new)
# Object.const_set('IntelligentAssignment', Module.new)

# Helpdesk.const_set('Ticket', Class.new)
# Ticket.const_set('TicketBlueprint', Class.new)

# IntelligentAssignment.const_set('EntityWorkspaceValidator', Class.new do
#   def initialize(workspace:, entity:); end
#   def validate!; end
# end)

# IntelligentAssignment.const_set('NestedCondition', Class.new do
#   def initialize(entity, match_type); end
#   def process_block(conditions); end
# end)

# Object.const_set('Workspace', Class.new do
#   def assignment_policies
#     double('ActiveRecord::Relation')
#   end
# end)

# RuleEngine.const_set('NestedCondition', Class.new do
#   def initialize(entity, match_type)
#     @entity = entity
#     @match_type = match_type
#   end

#   def process_block(conditions)
#     true
#   end
# end)

# require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policy_matcher_service.rb"

# RSpec.describe IntelligentAssignment::PolicyMatcherService, type: :unit do
#   let(:entity) { instance_double('Helpdesk::Ticket') }
#   let(:workspace) { instance_double('Workspace') }
#   let(:validator) { instance_double('IntelligentAssignment::EntityWorkspaceValidator') }
#   let(:nested_condition) { instance_double('IntelligentAssignment::NestedCondition') }
#   let(:policy1) { instance_double('IntelligentAssignment::Policy') }
#   let(:policy2) { instance_double('IntelligentAssignment::Policy') }
#   let(:policy3) { instance_double('IntelligentAssignment::Policy') }

#   before do
#     allow(IntelligentAssignment::EntityWorkspaceValidator).to receive(:new).and_return(validator)
#     allow(validator).to receive(:validate!)
#     allow(IntelligentAssignment::NestedCondition).to receive(:new).and_return(nested_condition)
#   end

#   describe '#initialize' do
#     it 'validates entity and workspace' do
#       expect(IntelligentAssignment::EntityWorkspaceValidator).to receive(:new).with(workspace: workspace, entity: entity)
#       expect(validator).to receive(:validate!)

#       described_class.new(entity, workspace)
#     end

#     it 'sets entity and workspace attributes' do
#       service = described_class.new(entity, workspace)
#       expect(service.entity).to eq(entity)
#       expect(service.workspace).to eq(workspace)
#     end
#   end

#   describe '#find_matching_policy' do
#     let(:policies) { [policy1, policy2, policy3] }
#     let(:service) { described_class.new(entity, workspace) }

#     before do
#       assignment_policies_relation = double('ActiveRecord::Relation')
#       active_relation = double('ActiveRecord::Relation')

#       allow(workspace).to receive(:assignment_policies).and_return(assignment_policies_relation)
#       allow(assignment_policies_relation).to receive(:active).and_return(active_relation)
#       allow(active_relation).to receive(:each).and_yield(policy1).and_yield(policy2).and_yield(policy3)
#     end

#     context 'when no policies match' do
#       before do
#         allow(service).to receive(:matches?).with(policy1).and_return(false)
#         allow(service).to receive(:matches?).with(policy2).and_return(false)
#         allow(service).to receive(:matches?).with(policy3).and_return(false)
#       end

#       it 'returns nil' do
#         expect(service.find_matching_policy).to be_nil
#       end
#     end

#     context 'when first policy matches' do
#       before do
#         allow(service).to receive(:matches?).with(policy1).and_return(true)
#       end

#       it 'returns the first matching policy' do
#         expect(service.find_matching_policy).to eq(policy1)
#       end

#       it 'does not check remaining policies' do
#         expect(service).not_to receive(:matches?).with(policy2)
#         expect(service).not_to receive(:matches?).with(policy3)
#         service.find_matching_policy
#       end
#     end

#     context 'when second policy matches' do
#       before do
#         allow(service).to receive(:matches?).with(policy1).and_return(false)
#         allow(service).to receive(:matches?).with(policy2).and_return(true)
#       end

#       it 'returns the second matching policy' do
#         expect(service.find_matching_policy).to eq(policy2)
#       end

#       it 'does not check remaining policies' do
#         expect(service).not_to receive(:matches?).with(policy3)
#         service.find_matching_policy
#       end
#     end

#     context 'when last policy matches' do
#       before do
#         allow(service).to receive(:matches?).with(policy1).and_return(false)
#         allow(service).to receive(:matches?).with(policy2).and_return(false)
#         allow(service).to receive(:matches?).with(policy3).and_return(true)
#       end

#       it 'returns the last matching policy' do
#         expect(service.find_matching_policy).to eq(policy3)
#       end
#     end
#   end

#   describe '#matches?' do
#     let(:service) { described_class.new(entity, workspace) }
#     let(:policy) { double('Policy') }

#     context 'when conditions are empty' do
#       before do
#         allow(policy).to receive(:condition_data).and_return({})
#       end

#       it 'returns false' do
#         expect(service.send(:matches?, policy)).to be false
#       end
#     end

#     context 'when conditions are not empty' do
#       let(:condition_data) { { 'and' => [{ 'name' => 'subject', 'operator' => 'is', 'value' => 'test' }] } }
#       let(:evaluated_result) { true }

#       before do
#         allow(policy).to receive(:condition_data).and_return(condition_data)
#         allow(service).to receive(:evaluate_conditions).and_return(evaluated_result)
#       end

#       it 'evaluates conditions and returns the result' do
#         expect(service).to receive(:evaluate_conditions).with(condition_data)
#         expect(service.send(:matches?, policy)).to eq(evaluated_result)
#       end
#     end
#   end

#   describe '#empty_conditions?' do
#     let(:service) { described_class.new(entity, workspace) }

#     it 'returns true for empty hash' do
#       expect(service.send(:empty_conditions?, {})).to be true
#     end

#     it 'returns false for non-empty hash' do
#       expect(service.send(:empty_conditions?, { 'key' => 'value' })).to be false
#     end

#     it 'raises error for nil' do
#       expect { service.send(:empty_conditions?, nil) }.to raise_error(NoMethodError)
#     end
#   end

#   describe '#evaluate_conditions' do
#     let(:service) { described_class.new(entity, workspace) }
#     let(:raw_conditions) { { 'and' => [{ 'name' => 'subject', 'operator' => 'is', 'value' => 'test' }] } }
#     let(:symbolized_conditions) { { and: [{ name: 'subject', operator: 'is', value: 'test' }] } }
#     let(:parsed_conditions) { [{ name: 'subject', operator: 'is', value: 'test' }] }
#     let(:evaluation_result) { true }

#     before do
#       allow(service).to receive(:parse_date_conditions).and_return(parsed_conditions)
#       allow(nested_condition).to receive(:process_block).and_return(evaluation_result)
#     end

#     it 'symbolizes keys' do
#       expect(raw_conditions).to receive(:deep_symbolize_keys).and_return(symbolized_conditions)
#       service.send(:evaluate_conditions, raw_conditions)
#     end

#     it 'parses date conditions' do
#       expect(service).to receive(:parse_date_conditions).with(symbolized_conditions[:and])
#       service.send(:evaluate_conditions, raw_conditions)
#     end

#     it 'creates NestedCondition with entity and match_type' do
#       expect(IntelligentAssignment::NestedCondition).to receive(:new).with(entity, :and)
#       service.send(:evaluate_conditions, raw_conditions)
#     end

#     it 'processes the block with parsed conditions' do
#       expect(nested_condition).to receive(:process_block).with(parsed_conditions)
#       service.send(:evaluate_conditions, raw_conditions)
#     end

#     it 'returns the evaluation result' do
#       expect(service.send(:evaluate_conditions, raw_conditions)).to eq(evaluation_result)
#     end
#   end

#   describe '#parse_date_conditions' do
#     let(:service) { described_class.new(entity, workspace) }

#     context 'when no conditions have date operators' do
#       let(:conditions) do
#         [
#           { name: 'subject', operator: 'is', value: 'test' },
#           { name: 'priority', operator: 'equals', value: 'high' }
#         ]
#       end

#       it 'returns conditions unchanged' do
#         result = service.send(:parse_date_conditions, conditions)
#         expect(result).to eq(conditions)
#       end
#     end

#     context 'when conditions have is_in_the_range operator' do
#       let(:conditions) do
#         [
#           { name: 'subject', operator: 'is', value: 'test' },
#           {
#             name: 'planned_start_date',
#             operator: 'is_in_the_range',
#             value: ['03 Sep, 2025', '05 Oct, 2025']
#           }
#         ]
#       end

#       it 'converts date strings to Date objects' do
#         result = service.send(:parse_date_conditions, conditions)

#         expect(result[0]).to eq(conditions[0]) # unchanged
#         expect(result[1][:name]).to eq('planned_start_date')
#         expect(result[1][:operator]).to eq('is_in_the_range')
#         expect(result[1][:value]).to all(be_a(Date))
#         expect(result[1][:value][0]).to eq(Date.parse('03 Sep, 2025'))
#         expect(result[1][:value][1]).to eq(Date.parse('05 Oct, 2025'))
#       end
#     end

#     context 'when multiple conditions have is_in_the_range operator' do
#       let(:conditions) do
#         [
#           {
#             name: 'planned_start_date',
#             operator: 'is_in_the_range',
#             value: ['01 Jan, 2025', '31 Jan, 2025']
#           },
#           { name: 'subject', operator: 'is', value: 'test' },
#           {
#             name: 'planned_end_date',
#             operator: 'is_in_the_range',
#             value: ['01 Dec, 2025', '31 Dec, 2025']
#           }
#         ]
#       end

#       it 'converts all date strings to Date objects' do
#         result = service.send(:parse_date_conditions, conditions)

#         expect(result[0][:value]).to all(be_a(Date))
#         expect(result[0][:value][0]).to eq(Date.parse('01 Jan, 2025'))
#         expect(result[0][:value][1]).to eq(Date.parse('31 Jan, 2025'))

#         expect(result[1]).to eq(conditions[1]) # unchanged

#         expect(result[2][:value]).to all(be_a(Date))
#         expect(result[2][:value][0]).to eq(Date.parse('01 Dec, 2025'))
#         expect(result[2][:value][1]).to eq(Date.parse('31 Dec, 2025'))
#       end
#     end

#     context 'when condition has is_in_the_range but value is not an array' do
#       let(:conditions) do
#         [
#           {
#             name: 'planned_start_date',
#             operator: 'is_in_the_range',
#             value: 'single_date'
#           }
#         ]
#       end

#       it 'handles the error gracefully' do
#         expect { service.send(:parse_date_conditions, conditions) }.to raise_error(NoMethodError)
#       end
#     end

#     context 'when condition has is_in_the_range but value is empty array' do
#       let(:conditions) do
#         [
#           {
#             name: 'planned_start_date',
#             operator: 'is_in_the_range',
#             value: []
#           }
#         ]
#       end

#       it 'returns empty array' do
#         result = service.send(:parse_date_conditions, conditions)
#         expect(result[0][:value]).to eq([])
#       end
#     end
#   end

#   describe 'DATE_FIELD_OPERATORS constant' do
#     it 'contains is_in_the_range operator' do
#       expect(IntelligentAssignment::PolicyMatcherService::DATE_FIELD_OPERATORS).to include('is_in_the_range')
#     end

#     it 'is frozen' do
#       expect(IntelligentAssignment::PolicyMatcherService::DATE_FIELD_OPERATORS).to be_frozen
#     end
#   end

#   describe 'integration test with real date parsing' do
#     let(:service) { described_class.new(entity, workspace) }
#     let(:conditions) do
#       [
#         { name: 'subject', operator: 'is', value: 'dharani' },
#         {
#           name: 'planned_start_date',
#           operator: 'is_in_the_range',
#           value: ['03 Sep, 2025', '05 Oct, 2025']
#         }
#       ]
#     end

#     it 'successfully parses the example from the user query' do
#       result = service.send(:parse_date_conditions, conditions)

#       expect(result[0]).to eq(conditions[0]) # unchanged
#       expect(result[1][:name]).to eq('planned_start_date')
#       expect(result[1][:operator]).to eq('is_in_the_range')
#       expect(result[1][:value]).to all(be_a(Date))
#       expect(result[1][:value][0].strftime('%d %b, %Y')).to eq('03 Sep, 2025')
#       expect(result[1][:value][1].strftime('%d %b, %Y')).to eq('05 Oct, 2025')
#     end
#   end
# end
