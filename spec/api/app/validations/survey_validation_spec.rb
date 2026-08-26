require 'rails_helper'

RSpec.describe SurveyValidation do
    describe '#config_options' do
      subject(:survey_validation) { described_class.new(request_params) }
  
      let(:request_params) do
        {
          'name' => 'Survey Name',
          'survey_trigger_event' => 'some_trigger_event',
          'order_of_options' => 'some_order',
          'question' => 'What is your favorite color?',
          'thank_you_message' => 'Thank you for taking the survey!',
          'options' => {
            'option_1' => { 'text' => 'Option 1 Text' },
            'option_2' => { 'text' => 'Option 2 Text' }
          },
          'survey_questions' => {
            'quest1' => 'Any Feedback?'
          }
        }
      end
  
      context 'when options size is valid' do
        let(:options) { { 'option_1' => { text: 'Option 1 Text' }, 'option_2' => { text: 'Option 2 Text' } } }
  
        it 'does not add errors' do
          survey_validation.instance_variable_set(:@options, options)
          survey_validation.config_options
          expect(survey_validation.errors[:surveys]).to_not be_empty
        end
      end

      context 'when option key number is greater than total options' do
        let(:options) { 
          { 'option_3' => { "text" => "Option 1 Text" , "follow_up_question" => 'question 1' }, 'option_4' => { "text" => "Option 2 Text" , "follow_up_question" => 'question 2' } } 
        }
  
        it 'adds an error for invalid_count' do
          survey_validation.instance_variable_set(:@options, options)
          survey_validation.config_options
          expect(survey_validation.errors).to be_of_kind(:surveys, :invalid_count)
          error = survey_validation.errors.where(:surveys, :invalid_count).first
          expect(error.options).to eq({ iv_option: 'option_3', valid_option: 'option_2' })
        end
      end

      context 'when option key number is greater than total options' do
        let(:options) { 
            {'option_1' => { "text" => '' },
            'option_2' => { text: 'Option 2 Text' }}
        }
  
        it 'adds an error for blank_text' do
            survey_validation.instance_variable_set(:@options, options)
            survey_validation.config_options
            expect(survey_validation.errors).to be_of_kind(:surveys, :blank_text)
        end
      end
  
      context 'when option is invalid' do
        let(:options) { { 'invalid_option1' => { text: 'Invalid Option Text1' }, 'invalid_option2' => { text: 'Invalid Option Text2' } } }
  
        it 'adds an error for invalid_option' do
          survey_validation.instance_variable_set(:@options, options)
          survey_validation.config_options
          expect(survey_validation.errors).to be_of_kind(:surveys, :invalid_option)
        end
      end
    end
  end
  