require 'spec_helper'

RSpec.describe Workers::PcrDelete do
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it { is_expected.to be_processed_in :purge_data }
  @itil_elements = ["problem", "change", "release"]

  @itil_elements.each do |item|
    describe '#{item} delete:' do

      before(:each) do
        @test_items_id = Array.new
        5.times{
          test_item = send("create_#{item}")
          test_item.deleted = 1
          test_item.save

          @test_items_id.push(test_item.display_id)
        }
      end

      it 'should delete the selected items forever' do
        Workers::PcrDelete.perform_async({ids: @test_items_id, cname: item, current_user_id: @account.id})
        Workers::PcrDelete.drain
        expect(Itil.const_get(item.camelize).where(display_id: @test_items_id).count).to be_eql(0)
      end

      it 'should empty trash' do
        Workers::PcrDelete.perform_async({cname: item, current_user_id: @account.id})
        Workers::PcrDelete.drain
        expect(Itil.const_get(item.camelize).where(deleted: 1).count).to be_eql(0)
      end

    end
  end

end
