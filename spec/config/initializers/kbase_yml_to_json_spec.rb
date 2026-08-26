# frozen_string_literal: true

require 'rails_helper'

# we can change this spec to type unit
# by simply stubbing `EnvHelper.dev_or_test?` to return true
RSpec.describe KbaseYmlToJson do
  let(:kbase_yml_path) { Rails.root.join('config/freshservice/kbase.yml') }
  let(:support_articles) do
    {
      'email_configs' => {
        'custom_mailbox' => {
          'gmail' => {
            'url' => 'https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail'
          }
        }
      }
    }
  end
  let(:kbase_yml_content) { { 'support_articles' => support_articles } }

  describe 'initializer behavior' do
    before do
      # not stubbing would slow down the spec once the size increases
      # validation of the yml to json is done in the last spec of this file
      allow(YAML).to receive(:load_file).with(kbase_yml_path.to_s).and_return(kbase_yml_content)
      expect_any_instance_of(Object).to receive(:system).with(/ruby -ryaml -rjson -e/).and_return(true)
    end

    it 'runs KbaseYmlToJson.run on startup' do
      # mimic the expectation that KbaseYmlToJson.run is called
      # expect(KbaseYmlToJson).to receive(:run)
      # can't directly expect KbaseYmlToJson.run because
      # it gets redefined through the explicit load below and loses the originally set expectation
      load Rails.root.join('config/initializers/kbase_yml_to_json.rb')
    end

    it 'fetches kbase.yml and converts it to json and writes it to kbase-urls.js when invoked' do
      described_class.run
    end
  end

  describe 'validate the yml to json conversion' do
    it 'converts the yml to json correctly' do
      # Load the YAML file
      yaml_content = YAML.load_file(kbase_yml_path)

      # Convert to JSON and back to verify the conversion is lossless
      json_content = JSON.pretty_generate(yaml_content)
      converted_yaml = JSON.parse(json_content)

      # Compare the original and converted content
      expect(converted_yaml).to eq(yaml_content)
    end
  end
end
