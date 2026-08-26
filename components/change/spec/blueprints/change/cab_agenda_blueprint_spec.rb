# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Change::CabAgendaBlueprint, type: :blueprint do
  include Change::ChangeWindowsTestHelper
  include Itil::ItilModuleHelper

  describe 'JSON render' do
    let(:cab_agenda) { create_cab_agenda }

    context 'private_api view' do
      it 'renders expected top-level fields' do
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expected_keys = %w[id position comments itil_change]
        expect(json.keys).to match_array(expected_keys)
      end

      it 'includes id and position with correct values' do
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expect(json['id']).to eq(cab_agenda.id)
        expect(json['position']).to eq(cab_agenda.position)
      end

      it 'unescapes HTML entities in comments' do
        cab_agenda.update!(comments: '&amp; &lt;div&gt; &quot;test&quot;')
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expect(json['comments']).to eq('& <div> "test"')
      end

      it 'includes itil_change association with summary view structure' do
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expect(json).to have_key('itil_change')
        expect(json['itil_change']).to be_a(Hash)
        expect(json['itil_change'].keys).to include('id', 'display_id', 'human_display_id', 'subject', 'created_at')
      end

      it 'renders comments as empty string when comments is blank (nil or empty)' do
        # obj.comments.present? ? ... : '' — blank must return ""
        cab_agenda.update_column(:comments, nil)
        cab_agenda.reload
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expect(json['comments']).to eq('')

        cab_agenda.update!(comments: '')
        json = Change::CabAgendaBlueprint.render_as_json(cab_agenda, view: :private_api)
        expect(json['comments']).to eq('')
      end
    end
  end
end
