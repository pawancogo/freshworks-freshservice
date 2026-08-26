# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ViewHelper do
  describe '#self.random_description' do
    it 'selects a random description from translations' do
      expected_output = [
        I18n.t('integrations.slack_template.sr_review.d1', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d2', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d3', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d4', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d5', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d6', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d7', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d8', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d9', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d10', item_name: 'Sample item'),
        I18n.t('integrations.slack_template.sr_review.d11', item_name: 'Sample item')
      ]
      output = ServiceBot::ViewHelper.random_description('integrations.slack_template.sr_review', item_name: 'Sample item')
      expect(output.in?(expected_output)).to eq(true)
    end
  end
end
