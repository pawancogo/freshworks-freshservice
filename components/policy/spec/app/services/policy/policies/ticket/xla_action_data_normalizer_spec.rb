# frozen_string_literal: true

require_relative '../../../../../spec_helper'

RSpec.describe Policy::Policies::Ticket::XlaActionDataNormalizer, type: :unit do
  describe '.call' do
    context 'with rewards/deductions format' do
      it 'merges rewards and deductions into canonical theme-keyed hash' do
        input = {
          conditions: {
            all: [{
              reliability: {
                due_by: {
                  rewards: { any: [{ score: 10, operator: 'a' }] },
                  deductions: { any: [{ score: -50, operator: 'b' }] }
                }
              }
            }]
          }
        }
        result = described_class.call(input)
        rule = result.dig(:conditions, :reliability, :due_by)
        expect(rule).to have_key(:any)
        expect(rule).not_to have_key(:rewards)
        expect(rule).not_to have_key(:deductions)
        expect(rule[:any].map { |c| c[:score] }).to eq([-50, 10])
      end
    end

    context 'sorting' do
      it 'sorts deductions ascending then rewards descending' do
        input = {
          conditions: {
            all: [{
              reliability: {
                due_by: {
                  rewards: { any: [{ score: 10, operator: 'r1' }, { score: 100, operator: 'r2' }, { score: 50, operator: 'r3' }] },
                  deductions: { any: [{ score: -40, operator: 'd2' }, { score: -50, operator: 'd1' }] }
                }
              }
            }]
          }
        }
        result = described_class.call(input)
        scores = result.dig(:conditions, :reliability, :due_by, :any).map { |c| c[:score] }
        expect(scores).to eq([-50, -40, 100, 50, 10])
      end
    end

    it 'converts conditions[:all] array to theme-keyed hash' do
      input = {
        conditions: {
          all: [
            { reliability: { due_by: { rewards: { any: [{ score: 10 }] }, deductions: { any: [{ score: -5 }] } } } },
            { quality: { fr_due_by: { rewards: { any: [] }, deductions: { any: [{ score: -20 }] } } } }
          ]
        }
      }
      result = described_class.call(input)
      expect(result[:conditions]).to have_key(:reliability)
      expect(result[:conditions]).to have_key(:quality)
      expect(result[:conditions]).not_to have_key(:all)
    end

    it 'handles empty rewards and deductions' do
      input = {
        conditions: {
          all: [{
            reliability: {
              due_by: { rewards: { any: [] }, deductions: { any: [] } }
            }
          }]
        }
      }
      result = described_class.call(input)
      expect(result.dig(:conditions, :reliability, :due_by, :any)).to eq([])
    end
  end

  describe '.expand_to_response_format' do
    it 'splits canonical theme-keyed hash into rewards and deductions by score sign' do
      input = {
        conditions: {
          reliability: {
            due_by: {
              any: [
                { score: -50, operator: 'b' },
                { score: -30, operator: 'c' },
                { score: 10, operator: 'a' }
              ]
            }
          }
        }
      }
      result = described_class.expand_to_response_format(input)
      rule = result.dig(:conditions, :all, 0, :reliability, :due_by)
      expect(rule[:rewards][:any].map { |c| c[:score] }).to eq([10])
      expect(rule[:deductions][:any].map { |c| c[:score] }).to eq([-50, -30])
    end

    it 'returns empty rewards and deductions for empty any' do
      input = {
        conditions: {
          reliability: { due_by: { any: [] } }
        }
      }
      result = described_class.expand_to_response_format(input)
      rule = result.dig(:conditions, :all, 0, :reliability, :due_by)
      expect(rule[:rewards][:any]).to eq([])
      expect(rule[:deductions][:any]).to eq([])
    end

    it 'produces one conditions[:all] entry per theme' do
      input = {
        conditions: {
          reliability: { due_by: { any: [{ score: -10 }] } },
          quality: { fr_due_by: { any: [{ score: 5 }] } }
        }
      }
      result = described_class.expand_to_response_format(input)
      expect(result[:conditions][:all].size).to eq(2)
      expect(result[:conditions][:all][0]).to have_key(:reliability)
      expect(result[:conditions][:all][1]).to have_key(:quality)
    end
  end
end
