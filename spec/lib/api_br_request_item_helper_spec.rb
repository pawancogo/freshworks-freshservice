# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ApiBrRequestItemHelper do
  include ApiBrRequestItemHelper

  it 'should return the excluded fields in hash' do
    payload = {"33" => {"optional" => "[\"cf_sr_test_loc_lookup_1\", \"cf_sr_test_dept_lookup_1\"]" }}
    token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
    response_field, _response_items = merge_sr_br_exc_from_form(token)
    expect(response_field).to eq({'33' => %w(cf_sr_test_loc_lookup_1 cf_sr_test_dept_lookup_1)})
  end

  describe '#field_exclusions_for_custom_validation' do
    it 'returns only hidden and disabled fields when using VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT, excluding optional' do
      payload = {
        '29001118939' => {
          'optional' => '["cf_custom_text_682002", "bundleitem_29001110520"]',
          'disabled' => '[]',
          'hidden' => '["cf_custom_text_682002"]'
        },
        'bundle_items' => { '29001118939' => '["29001110520"]' }
      }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
      expect(result).to eq('29001118939' => %w(cf_custom_text_682002))
      expect(result['29001118939']).not_to include('bundleitem_29001110520')
    end

    it 'returns empty hash when token is blank' do
      expect(field_exclusions_for_custom_validation('')).to eq({})
      expect(field_exclusions_for_custom_validation(nil)).to eq({})
    end

    it 'filters by exclusion_key_list dynamically (e.g. only hidden, excluding optional and disabled)' do
      payload = {
        '1' => {
          'hidden' => '["cf_hidden"]',
          'disabled' => '["cf_disabled"]',
          'optional' => '["cf_optional"]'
        }
      }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, %w[hidden])
      expect(result).to eq('1' => %w(cf_hidden))
    end

    it 'combines hidden and disabled field lists and deduplicates' do
      payload = {
        '1' => {
          'hidden' => '["cf_a", "cf_b"]',
          'disabled' => '["cf_b", "cf_c"]'
        }
      }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, %w[hidden disabled])
      expect(result['1']).to match_array(%w(cf_a cf_b cf_c))
      expect(result['1'].size).to eq(3)
    end

    it 'skips bundle_items key in payload' do
      payload = {
        '1' => { 'hidden' => '["cf_one"]', 'disabled' => '[]' },
        'bundle_items' => ['item_1']
      }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
      expect(result).to eq('1' => %w(cf_one))
      expect(result).not_to have_key('bundle_items')
    end

    it 'skips non-Hash values in payload' do
      payload = { '1' => { 'hidden' => '["cf_one"]' }, '2' => 'not_a_hash' }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
      expect(result).to eq('1' => %w(cf_one))
      expect(result).not_to have_key('2')
    end

    it 'skips item when hidden and disabled are empty (field_list blank)' do
      payload = { '1' => { 'hidden' => '[]', 'disabled' => '[]', 'optional' => '["cf_opt"]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
      expect(result).to eq({})
      expect(result).not_to have_key('1')
    end

    it 'returns empty hash when exclusion_key_list is empty' do
      payload = { '1' => { 'hidden' => '["cf_one"]', 'disabled' => '[]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })
      result = field_exclusions_for_custom_validation(token, [])
      expect(result).to eq({})
    end
  end
end
